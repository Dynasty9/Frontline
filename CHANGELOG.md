# Changelog

Every release of Frontline, newest first. The game updates itself; downloads, and this changelog with pictures,
are on [the website](https://web-production-5a4c1.up.railway.app/changelog/). Each change is written up in [`changelog/`](changelog/) as part of
the pull request that makes it.

## v2.11.0: Fight the Battle of 73 Easting

*31 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.11.0)

### New

#### Fight the Battle of 73 Easting

Lead a cavalry troop of Abrams tanks and Bradleys through a sandstorm into the front of a Republican Guard brigade. It's the first of a new campaign of famous battles, on the Missions panel in the order they were fought.

[Watch: Over the rise: a dug-in T-72 blows up as shells land around it, with oil wells burning along the horizon](https://web-production-5a4c1.up.railway.app/changelog/#v2.11.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.11.0/fight-the-battle-of-73-easting/crest.webm))

<details>
<summary>Explore this change</summary>

- Follow the real battle of 26 February 1991: the outpost that gives up, the village that opens fire, the tanks hidden behind a rise, and the reserve waiting beyond it.
- It opens like a film, then puts you at the controls of the lead tank with the whole troop following you. Climb out whenever you want to command from above.
- Mortars, rockets and exploding ammunition lorries all the way in, and the sun goes down as you fight: the last stand is lit by burning tanks and star shells.
- Burning oil wells tower over the battlefield all round the horizon. Drive up to the nearest and you'll find the blown wellhead in a lake of crude.
- The desert has been fought over for weeks: a bombed convoy on the road, a cut pipeline, burst storage tanks, fallen power towers and tank tracks running back from every position.
- Every minute counts. Reach the reserve quickly and its tanks are caught parked; stop to tidy up and they come at you in a line.
- Command nine M1A1 Abrams and twelve M3A2 Bradleys against T-72M1 tanks, BMP-1 carriers and 23 mm guns, all newly modelled for the campaign.
- Pick the new Sandstorm weather in any battle.
- Tracks across a desert are sandy, no longer dark grey gravel.
- Rocks, posts and wire no longer show as thin bright outlines through thick smoke and dust.

</details>

#### Turn the fog of war off from the console

Type fog off in the console to see the whole map and every enemy on it, and fog on to bring the fog of war back. It changes only what you see: your men still spot and shoot at what they did before. In multiplayer the other players are told.

### Improved

#### Real rifles in your hands

On foot, the M4 and the Rebels' AKM are now modelled part by part, with sights you can see the fight past. Bolts snap back with every shot, and an empty magazine changes how you reload.

[Watch: Hip fire, aimed bursts to an empty magazine, a fresh one in, and back to the sight.](https://web-production-5a4c1.up.railway.app/changelog/#v2.11.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.11.0/a-real-m4-in-your-hands/firefight.webm))

<details>
<summary>Explore this change</summary>

- **Every part is there.** The M4 has a railed fore-end in brown, open port with the bolt behind it, torch, folded iron sights,
  selector and markings. The AKM has a riveted receiver, varnished birch and a ribbed steel magazine. Both are rubbed
  bright where hands and slings wear them.
- **A cleaner view when you aim.** Your eye sits closer to the sights, so the back of the rifle no longer fills the bottom of
  the screen, and the AKM's front post stands clear in its notch.
- **They work as you fire.** The bolt runs back and home with each round and the trigger moves under your finger. Run the
  M4 dry and its bolt stays open until the next magazine is in. Run the AKM dry and you rack it by hand.
- **Fixed on the way.** Reloading with rounds left no longer gives you more than a full magazine, and hidden men no longer
  shine blue through the rifle in your own hands.

</details>

#### No hitch when a truck with a new canvas cover rolls in

The first supply or troop truck to wear each way of lying its canvas cover could hold up a frame by 10 to 20 ms while the cover was shaped. The cover is now shaped a little a frame, like the rest of the truck.

#### Smoother camera at Ultra and Cinematic

Moving the camera over fields and woods at Ultra or Cinematic showed a slow frame every second or two, as the bounced light caught up with every blade of grass. The light now leaves the grass out, looks the same, and most of those slow frames are gone.

## v2.10.1: Burning wrecks and armour hits look filmed too

*29 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.10.1)

### Improved

#### Burning wrecks and armour hits look filmed too

Rounds flash white against armour and fling out burning metal, a tank's ammunition roars out of its hatch as a tower of flame, shells burst overhead in ragged black stars, walls come down in a rolling bank of dust, and wrecks and spilt fuel burn with real flames.

[Watch: A tank and a pickup blow up at sunset, the tank's ammunition roars out of its hatch, and the truck beside it goes up too](https://web-production-5a4c1.up.railway.app/changelog/#v2.10.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.10.1/armour-hits-and-fires-from-real-footage/clip.webm))

<details>
<summary>Explore this change</summary>

- Fires spread as wide as what is burning, and die down as it burns out.
- Falling walls raise dust as tall and as wide as the masonry that came down, with a cast of its brick or plaster.
- A knocked-out vehicle stays burnt black as it burns, where it used to turn back to its clean paint a moment after the blast.
- The rubble of a fallen wall no longer flashes up for a moment in the wrong place.
- Low effects and the browser version keep the earlier effects.

</details>

#### Soldiers wear their own equipment

Every soldier near the camera has a face and is dressed for his side and his job: helmets, headsets and plate carriers for the Coalition, and chest rigs, old flak vests, scarves and whatever hat they own for the Rebels.

| Before | After |
| --- | --- |
| ![Before: A Coalition rifleman, gunner, medic, assistant gunner and sniper.](changelog/v2.10.1/soldiers-equipment/coalition-before.jpg) | ![After: A Coalition rifleman, gunner, medic, assistant gunner and sniper.](changelog/v2.10.1/soldiers-equipment/coalition-after.jpg) |

*A Coalition rifleman, gunner, medic, assistant gunner and sniper.*

| Before | After |
| --- | --- |
| ![Before: A Coalition rifleman and two Rebel fighters.](changelog/v2.10.1/soldiers-equipment/faces-before.jpg) | ![After: A Coalition rifleman and two Rebel fighters.](changelog/v2.10.1/soldiers-equipment/faces-after.jpg) |

*A Coalition rifleman and two Rebel fighters.*

<details>
<summary>Explore this change</summary>

- Machine gunners' assistants carry packs, snipers wear bush hats and commanders a cap or a beret.
- The robotic frame soldiers wore on their backs, arms and legs is gone.
- What a man wears changes only how he looks, not how he fights.
- Rebels hold their AKs, and gunners and snipers their own weapons, properly: the front hand no longer floats above them.
- Vehicle crews, stretcher bearers and drone operators have the same new bodies, in place of the old mannequins.

</details>

#### Trenches that look right up close

On foot in a trench, the metal sheets and your rifle's wood are no longer bright orange, puddles are dark muddy water, and the dug earth lies in low, blunt mounds.

| Before | After |
| --- | --- |
| ![Before: The sheets are dull zinc and brown, the rifle's wood is dark, and the heap where the trenches meet is a low mound.](changelog/v2.10.1/trench-close-up/on-foot-before.jpg) | ![After: The sheets are dull zinc and brown, the rifle's wood is dark, and the heap where the trenches meet is a low mound.](changelog/v2.10.1/trench-close-up/on-foot-after.jpg) |

*The sheets are dull zinc and brown, the rifle's wood is dark, and the heap where the trenches meet is a low mound.*

| Before | After |
| --- | --- |
| ![Before: Rain standing in the shell holes is dark, muddy water instead of pale grey patches.](changelog/v2.10.1/trench-close-up/puddles-before.jpg) | ![After: Rain standing in the shell holes is dark, muddy water instead of pale grey patches.](changelog/v2.10.1/trench-close-up/puddles-after.jpg) |

*Rain standing in the shell holes is dark, muddy water instead of pale grey patches.*

<details>
<summary>Explore this change</summary>

- **Metal sheets** along trench walls are dull zinc or rusty brown.
- **The AKM's wood** is a dark, worn brown.
- **Puddles** in Trench Assault's shell holes and mud are darker and have smoother edges.
- **Earth beside every trench** lies lower and rounder.

</details>

#### Deer, dogs and other animals have more distinct coats

Look closely as a deer grazes or a dog runs through a village and you can see the markings on its coat. Fish and dolphins have more detailed shapes as they swim.

| Before | After |
| --- | --- |
| ![Before: A stag, and a doe grazing.](changelog/v2.10.1/wildlife-coats/deer-before.jpg) | ![After: A stag, and a doe grazing.](changelog/v2.10.1/wildlife-coats/deer-after.jpg) |

*A stag, and a doe grazing.*

| Before | After |
| --- | --- |
| ![Before: A coyote.](changelog/v2.10.1/wildlife-coats/coyote-before.jpg) | ![After: A coyote.](changelog/v2.10.1/wildlife-coats/coyote-after.jpg) |

*A coyote.*

<details>
<summary>Explore this change</summary>

- Bears, hares, rats and village cats have real bodies and coats too.
- They still walk, gallop, graze, wag, swim and stand up on their hind legs.
- Each has lighter versions for the distance.

</details>

#### Chipped concrete and bolted steel up close

Concrete bunkers have chipped, rain-marked edges and bolted steel doors, and brick houses have worn sills, lintels and doorsteps.

| Before | After |
| --- | --- |
| ![Before: The back of a Coalition bunker: a chipped, rain-marked roof slab and bolted steel doors](changelog/v2.10.1/worn-edges-on-buildings/bunker-door-before.jpg) | ![After: The back of a Coalition bunker: a chipped, rain-marked roof slab and bolted steel doors](changelog/v2.10.1/worn-edges-on-buildings/bunker-door-after.jpg) |

*The back of a Coalition bunker: a chipped, rain-marked roof slab and bolted steel doors*

| Before | After |
| --- | --- |
| ![Before: A brick house's window: a cracked, chipped lintel over it and a stained sill under it](changelog/v2.10.1/worn-edges-on-buildings/house-window-before.jpg) | ![After: A brick house's window: a cracked, chipped lintel over it and a stained sill under it](changelog/v2.10.1/worn-edges-on-buildings/house-window-after.jpg) |

*A brick house's window: a cracked, chipped lintel over it and a stained sill under it*

<details>
<summary>Explore this change</summary>

- **Bunkers:** the Coalition's concrete bunker has knocked-off corners along its roof slab, weathered frames round
  its firing slits, and steel doors with bolted straps, a weld and a screwed-on frame.
- **Brick houses:** window sills, concrete lintels and doorsteps are pitted, cracked and chipped along their edges.
- You'll notice it most on foot, standing next to a building.

</details>

### Fixed

#### Smoke over burning vehicles no longer flashes blue

Black smoke in front of the flames of a vehicle blowing up could turn bright blue. It now stays black.

| Before | After |
| --- | --- |
| ![Before: A tank blowing up: the smoke in front of its flames turned bright blue; now it stays black.](changelog/v2.10.1/blue-smoke-in-fires/before.jpg) | ![After: A tank blowing up: the smoke in front of its flames turned bright blue; now it stays black.](changelog/v2.10.1/blue-smoke-in-fires/after.jpg) |

*A tank blowing up: the smoke in front of its flames turned bright blue; now it stays black.*

#### The sky no longer turns grey after the window was minimized

Coming back to a minimized game could show a flat grey sky, or a dark band along the horizon, until the clouds were drawn again. The clouds are now there at once.

#### Columns that meet head-on pass each other

Drivers now draw aside early for vehicles coming the other way, so two columns meeting head-on drive past instead of stopping nose to nose.

| Before | After |
| --- | --- |
| ![Before: Two columns meeting head-on jammed nose to nose; now they drive past each other.](changelog/v2.10.1/columns-pass-head-on/before.jpg) | ![After: Two columns meeting head-on jammed nose to nose; now they drive past each other.](changelog/v2.10.1/columns-pass-head-on/after.jpg) |

*Two columns meeting head-on jammed nose to nose; now they drive past each other.*

#### Soldiers next to the camera no longer stand in plain grey

Soldiers close to the camera could stand in plain grey for several seconds in a big battle. The nearest now get their full uniform first.

#### Dark smoke beside a bright hit no longer turns navy blue

A bright hit near the middle of the view tinted the dark smoke and soot beside it navy blue, and what lay on its other side red. The lens glow there now keeps the colour of the flash.

| Before | After |
| --- | --- |
| ![Before: A tank hit near the middle of the view: the soot above the flash turned navy blue; now it stays black.](changelog/v2.10.1/no-blue-beside-hits/before.jpg) | ![After: A tank hit near the middle of the view: the soot above the flash turned navy blue; now it stays black.](changelog/v2.10.1/no-blue-beside-hits/after.jpg) |

*A tank hit near the middle of the view: the soot above the flash turned navy blue; now it stays black.*

#### No hitch on the host when a base building goes up

When you host a battle, a barracks, factory or other base building put down by either side no longer stalls your game for a moment: it is built over a few frames and fades in, as it already did for everyone who joined.

<details>
<summary>Explore this change</summary>

- The same goes for sandbags, barricades, Hesco walls, wire, tank traps and concrete walls.
- In an AI battle the commanders' first buildings were the worst moments of the opening seconds (a 20 to 40 ms stall each).

</details>

#### Lens glow is smooth, without stripes or square spots

Lens glow from a fire or flash at night no longer shows stripes, and a bright hit no longer prints four square spots round itself.

| Before | After |
| --- | --- |
| ![Before: Lens glow from a gun firing at night, both pictures brightened alike: it fell in upright stripes; now it is smooth.](changelog/v2.10.1/smooth-lens-glow/before.jpg) | ![After: Lens glow from a gun firing at night, both pictures brightened alike: it fell in upright stripes; now it is smooth.](changelog/v2.10.1/smooth-lens-glow/after.jpg) |

*Lens glow from a gun firing at night, both pictures brightened alike: it fell in upright stripes; now it is smooth.*

#### A nuclear strike leaves scattered rubble

Flattened houses now leave rubble strewn about. The neat rings of identical heaps where the walls stood are gone.

| Before | After |
| --- | --- |
| ![Before: Each flattened house was a neat ring of heaps; now its rubble lies scattered.](changelog/v2.10.1/strewn-nuclear-rubble/before.jpg) | ![After: Each flattened house was a neat ring of heaps; now its rubble lies scattered.](changelog/v2.10.1/strewn-nuclear-rubble/after.jpg) |

*Each flattened house was a neat ring of heaps; now its rubble lies scattered.*

#### Fewer hitches as towns come into view

Panning over a town no longer jerks for a moment as its houses and walls are gathered up to draw together. The work is spread over the next few frames, and the town looks just as it did.

<details>
<summary>Explore this change</summary>

- **What it was.** Each block of a town is drawn as one piece once all of it is built. Readying, hanging and showing that
  piece could all fall in one frame, 14 to 16 ms on our test machine, and showed as a small hitch.
- **Now** each of those steps waits for a frame with time to spare, and the block is shown in a frame of its own.

</details>

#### Trench banks that run into the ground

The earth thrown up along the trenches in Trench Assault now thins out into the mud around it, instead of ending in torn edges with holes in them.

| Before | After |
| --- | --- |
| ![Before: The banks slope down into the mud, where their edges used to end in torn flaps and holes.](changelog/v2.10.1/trench-bank-edges/banks-before.jpg) | ![After: The banks slope down into the mud, where their edges used to end in torn flaps and holes.](changelog/v2.10.1/trench-bank-edges/banks-after.jpg) |

*The banks slope down into the mud, where their edges used to end in torn flaps and holes.*

<details>
<summary>Explore this change</summary>

- Banks beside every trench have a flatter foot, with a few loose crumbs at the very edge.

</details>

#### Rivers catch the warm light of dawn

At sunrise, ripples sparkle in the colour of the sun. The extra patch of blue-white glitter on the opposite side of the river is gone.

| Before | After |
| --- | --- |
| ![Before: The cold blue-white patch on the river is gone.](changelog/v2.10.1/warm-river-glints/before.jpg) | ![After: The cold blue-white patch on the river is gone.](changelog/v2.10.1/warm-river-glints/after.jpg) |

*The cold blue-white patch on the river is gone.*

## v2.10.0: Trench Assault: drop into the battle for the line

*28 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.10.0)

### New

#### Trench Assault: drop into the battle for the line

A new battle for five dug-in trench positions on shelled steppe, one at a time. One side attacks, the other defends. Drop in on foot whenever you like, and spend the supply that comes in on special units.

[Watch: Attackers fight their way into the first trench as shells land along the shattered windbreak.](https://web-production-5a4c1.up.railway.app/changelog/#v2.10.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.10.0/trench-assault/trench-assault.webm))

<details>
<summary>Explore this change</summary>

- **Already going when you get there:** zigzag trenches, dugouts, gun nests, wire and both sides' soldiers are in place
  from the first second, among a shattered windbreak, a ruined farm and hundreds of old shell holes.
- **One position at a time:** Windbreak, First Trench, Ruined Farm, Main Line, Command Post. Have more men on the
  position than the enemy to take it. The attackers win at the command post; the defenders win by wearing them down.
- **Drop in:** the button on the map puts you on foot in your side's trench nearest the fight. Fall, and you can be back
  in eight seconds.
- **Supply over time:** spend it on machine guns, snipers, anti-tank and mortar teams, smoke, attack drones, armoured
  cars, carriers and a tank. On foot, press X and a number.
- Play the attackers or the defenders, alone or with friends in co-op, from the Missions panel. About twelve minutes.
- Trenches dug in any battle always show now. A lone new trench could stay undrawn until another was dug.

</details>

### Improved

#### The rifle in your hands looks real up close

Aim down the sight and the back of the M4 has a proper charging handle, while real brass cases spin out of its port and catch the light.

[Watch: The sight comes up and four short bursts throw brass past the charging handle](https://web-production-5a4c1.up.railway.app/changelog/#v2.10.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.10.0/brass-and-charging-handle/brass.webm))

<details>
<summary>Explore this change</summary>

- **Brass that looks like brass.** Each empty case has its rim, shoulder and open, heat-browned neck, and shines with the
  sky as it tumbles. The AKM throws out its own shorter, fatter cases.
- **Out of the right place.** The M4's cases now leave by the port on its side; they used to appear by the trigger.
- **A proper charging handle.** The plain grey bar under the red dot is now a grooved handle with its latch.

</details>

#### Online battles need far less of your connection

The host now sends each player only what changed since a moment ago. In a battle of 480 men that is about a seventh of the data it was, so big battles hold up better on slow or crowded lines.

<details>
<summary>Explore this change</summary>

- **The host's computer** spends about a fifth of the time it did telling each side what's going on.
- **Your own computer** spends about half as long reading it.
- If some of it gets lost on the way, it is sent again within moments.
- Everyone in a battle needs this version to play together.

</details>

#### Big battles draw their soldiers with far less work

Showing hundreds of soldiers at once now takes your computer's processor a fraction of the work it did, so large battles run better on computers held back by their processor. The soldiers look and move just as before.

<details>
<summary>Explore this change</summary>

- Helps most when the camera is pulled back over a large battle.

</details>

#### Rebuilt BMP-3, Nyx, swimmer vehicle and water scooter

The last vehicles put together from plain boxes now have whole modelled bodies with worn paint: the BMP-3, the Nyx uncrewed ground vehicle, the swimmer delivery vehicle and the water scooter.

| Before | After |
| --- | --- |
| ![Before: The BMP-3.](changelog/v2.10.0/rebuilt-bmp-3-nyx-and-swimmer-craft/bmp3-before.jpg) | ![After: The BMP-3.](changelog/v2.10.0/rebuilt-bmp-3-nyx-and-swimmer-craft/bmp3-after.jpg) |

*The BMP-3.*

| Before | After |
| --- | --- |
| ![Before: The Nyx uncrewed ground vehicle.](changelog/v2.10.0/rebuilt-bmp-3-nyx-and-swimmer-craft/nyx-before.jpg) | ![After: The Nyx uncrewed ground vehicle.](changelog/v2.10.0/rebuilt-bmp-3-nyx-and-swimmer-craft/nyx-after.jpg) |

*The Nyx uncrewed ground vehicle.*

<details>
<summary>Explore this change</summary>

- All four kinds of Nyx share the new body.
- Each has lighter versions for the distance.

</details>

#### More detail in river stones, rubble and supplies

Stones vary in shape along riverbanks and at crossings. Up close, you can see individual sandbags sagging under the bags above them and twisted bars sticking out of broken concrete.

| Before | After |
| --- | --- |
| ![Before: An ammunition cache.](changelog/v2.10.0/riverside-stones-and-props/stores-before.jpg) | ![After: An ammunition cache.](changelog/v2.10.0/riverside-stones-and-props/stores-after.jpg) |

*An ammunition cache.*

| Before | After |
| --- | --- |
| ![Before: What is left of a building.](changelog/v2.10.0/riverside-stones-and-props/rubble-before.jpg) | ![After: What is left of a building.](changelog/v2.10.0/riverside-stones-and-props/rubble-after.jpg) |

*What is left of a building.*

<details>
<summary>Explore this change</summary>

- Fuel drums, ammunition crates, tyres, tank traps and barricades are modelled on the real things too.
- Each has lighter versions for the distance.

</details>

#### Smoother key selection in Controls

Clicking a key, cancelling with Escape or keeping the same key now updates just that action. The full list still updates when you change a binding.

#### Soldiers near the camera move more smoothly in a crowd

Animating a soldier close up now takes a fraction of the processor time it did, so when dozens are in view your computer can move more of them every frame instead of taking turns.

<details>
<summary>Explore this change</summary>

- With only a few soldiers close by, it is simply less work for the processor.

</details>

#### Less waiting for the opening map

On systems that pause to prepare the opening map, the title can appear sooner and the clouds can roll in with less of a hitch.

#### Trench Assault no longer catches as a position falls

When a position is taken, the squads of both sides are now sent on over a couple of seconds rather than all in one moment, so the battle doesn't hitch just as the front moves.

### Fixed

#### See who you're shooting at through a long burst

Firing bursts on foot no longer fills your sight with a red haze: the man you're aiming at stays in clear view.

| Before | After |
| --- | --- |
| ![Before: The same moment of the same burst: the red fog between you and the target is gone](changelog/v2.10.0/clear-sight/before.jpg) | ![After: The same moment of the same burst: the red fog between you and the target is gone](changelog/v2.10.0/clear-sight/after.jpg) |

*The same moment of the same burst: the red fog between you and the target is gone*

<details>
<summary>Explore this change</summary>

- **No more red haze.** The glow of your own tracers piled up in the air right along your line of sight, and hung there
  for half a second after you let go. Everyone else's tracers still light up mist and smoke.
- **Read both messages.** The reload prompt no longer covers the word that you've put a man down.

</details>

#### Bright lights cast smooth streaks at night

The streak across the lens from a bright flash now forms a continuous line. The little squares along it are gone.

| Before | After |
| --- | --- |
| ![Before: The streak beside a bright flash was a row of squares; now it is one smooth line.](changelog/v2.10.0/smooth-night-streaks/before.jpg) | ![After: The streak beside a bright flash was a row of squares; now it is one smooth line.](changelog/v2.10.0/smooth-night-streaks/after.jpg) |

*The streak beside a bright flash was a row of squares; now it is one smooth line.*

#### Tanks and trucks no longer drive through each other

Vehicles keep their distance, stop against another hull or slide along its side.

| Before | After |
| --- | --- |
| ![Before: A carrier drove through the car and the carrier behind it; now each keeps clear of the next.](changelog/v2.10.0/vehicles-keep-apart/before.jpg) | ![After: A carrier drove through the car and the carrier behind it; now each keeps clear of the next.](changelog/v2.10.0/vehicles-keep-apart/after.jpg) |

*A carrier drove through the car and the carrier behind it; now each keeps clear of the next.*

## v2.9.4: Sit inside the vehicle you drive

*26 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.9.4)

### New

#### A picture for every mission and loading screen

Each mission now has its own scene across the top of the Missions panel and behind its loading screen. Other battles load over a view of the country you're about to fight in.

| Before | After |
| --- | --- |
| ![Before: The Missions panel: the chosen mission's scene and name now sit across the top.](changelog/v2.9.4/mission-pictures/missions-before.jpg) | ![After: The Missions panel: the chosen mission's scene and name now sit across the top.](changelog/v2.9.4/mission-pictures/missions-after.jpg) |

*The Missions panel: the chosen mission's scene and name now sit across the top.*

| Before | After |
| --- | --- |
| ![Before: Kingpin's loading screen: the raid it's about, beside its briefing.](changelog/v2.9.4/mission-pictures/loading-before.jpg) | ![After: Kingpin's loading screen: the raid it's about, beside its briefing.](changelog/v2.9.4/mission-pictures/loading-after.jpg) |

*Kingpin's loading screen: the raid it's about, beside its briefing.*

<details>
<summary>Explore this change</summary>

- **Missions:** all eight missions, and both sides of Holdout, have a scene of their own: the raid on Kingpin's street
  at night, the boats running in to Beachhead, the Mohawk with the Nyx on its sling.
- **Loading screens:** the mission's scene fills the screen beside its briefing. Any other battle shows its country:
  mountain valley, marshland, steppe, pine forest or desert.
- The browser version keeps its plain loading screen, so there's nothing extra to download.

</details>

#### A new orchestral soundtrack

The menu has a new theme for piano, horn and strings, battles have quiet and combat music that follows the fighting, and victory and defeat each have a piece of their own.

<details>
<summary>Explore this change</summary>

- **In the menu:** a slow theme that builds from piano and a solo horn to the full strings.
- **In battle:** quiet, watchful music while little is happening, and drums, low strings and brass once the shooting
  starts in earnest. It settles again when the fighting dies down.
- **Room to breathe:** a long fight isn't scored at full strength from end to end, and in a lull the music rests and
  leaves the battlefield to the wind.
- **At the end:** a longer piece for victory and another for defeat.
- Settings > Audio still has the music's volume and the switch for music in battle.

</details>

### Improved

#### Sit inside the vehicle you drive

The seat view now puts you in a real cab, with working dials, your own hands on the controls and a view that rocks with the vehicle. On foot, your hands change the magazine and the rifle kicks harder.

[Watch: Driving an army truck through a village from the seat: the dials follow the engine, your hands turn the wheel, and you can look round the cab.](https://web-production-5a4c1.up.railway.app/changelog/#v2.9.4) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.9.4/sit-inside-the-vehicle/drive.webm))

| Before | After |
| --- | --- |
| ![Before: In a tank's driver's seat. Before, there was no tank round you; now you sit in a modelled compartment with working dials.](changelog/v2.9.4/sit-inside-the-vehicle/tank-before.jpg) | ![After: In a tank's driver's seat. Before, there was no tank round you; now you sit in a modelled compartment with working dials.](changelog/v2.9.4/sit-inside-the-vehicle/tank-after.jpg) |

*In a tank's driver's seat. Before, there was no tank round you; now you sit in a modelled compartment with working dials.*

| Before | After |
| --- | --- |
| ![Before: In an attack helicopter's cockpit. Before, there was no cockpit round you; now its screens show your heading, speed, height and radar.](changelog/v2.9.4/sit-inside-the-vehicle/helicopter-before.jpg) | ![After: In an attack helicopter's cockpit. Before, there was no cockpit round you; now its screens show your heading, speed, height and radar.](changelog/v2.9.4/sit-inside-the-vehicle/helicopter-after.jpg) |

*In an attack helicopter's cockpit. Before, there was no cockpit round you; now its screens show your heading, speed, height and radar.*

<details>
<summary>Explore this change</summary>

- **Six interiors:** army trucks and armoured cars, civilian pickups, the tank driver's compartment, attack and
  transport helicopters, and small boats. Look round and there are doors, pipes and side walls.
- **Dials that work:** speed, revs, gear, fuel and warning lamps are on the dashboard. Helicopters have a flight screen,
  and a radar or engine screen beside it.
- **Hands on the controls:** they turn the wheel, pull the tiller or move the stick as you steer.
- **You feel the vehicle:** the cab squats, leans and dives, the engine shakes it, your own gun knocks you back and shells
  landing close slam into you. Turn off camera shake in Settings if you'd rather not.
- **On foot:** you see your hand take the old magazine out and push the new one home, the rifle jumps in your shoulder
  with each round, and it moves with your breath.
- **Sharper up close:** in the seat and on foot, the sun's shadows near you are much finer, and depth of field no longer
  blurs your hands and dials.

</details>

#### Your rifle snaps up, kicks and hits where you aim

On foot, your rounds go exactly where the red dot is, head shots drop a man, and every shot answers at once: a layered bang, a kick that settles back, flying brass and a hit marker you can hear.

[Watch: A burst from the hip, then the sight comes up and four short bursts put men down through the red dot](https://web-production-5a4c1.up.railway.app/changelog/#v2.9.4) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.9.4/your-rifle-goes-where-you-aim/firefight.webm))

<details>
<summary>Explore this change</summary>

- **Aimed rounds hit what they're pointed at.** Before, each of your shots was a roll of the dice even with the dot on
  a man's chest. Now only the hip has a spread, and the crosshair shows exactly how wide it is.
- **Head shots.** One in the head puts down an unhurt soldier at close range; the body takes about four.
- **Recoil you can learn.** A burst climbs the same way each time. Pull down against it, or let go and the sight
  settles back where it was.
- **A quicker rifle.** The M4 fires 800 rounds a minute and the AKM 600. The sight is at your eye in a fifth of a
  second, and a quick click always fires.
- **New gun sounds.** Your own rifle has its own close, heavy sound with the action working and an echo when you stop,
  and it no longer waits for the server.
- **Hits you can feel.** A tick for a hit, a sharper one for the head, and a red cross for a kill.
- **Real-looking fire and smoke.** Each round leaves a different burst of burning gas at the muzzle, and a thread of smoke
  curls off it after a burst.

</details>

#### Battles take another 130 MB less memory

On a 2 km map, the part of the game that runs a battle needs about 130 MB less memory to work out where men and vehicles can go.

<details>
<summary>Explore this change</summary>

- Everybody goes the way they went before: the same maps are kept once, instead of twice.

</details>

#### Big battles take less memory

The part of the game that runs a battle needs about 240 MB less memory on a 2 km map, and 320 MB less on a 3 km one.

<details>
<summary>Explore this change</summary>

- Walls, houses, trees and wrecks stop rounds and block sight exactly as before; the computer just keeps track of
  them more cheaply.
- It no longer loads pictures of brick, bark and asphalt that only the part drawing the battle needs.

</details>

#### Bins, hydrants, prams and wheelbarrows look like the real things

The things left about streets and farmyards are properly modelled now: wheelie bins with hinged lids, fire hydrants, litter bins, prams with a folding hood, wheelbarrows with a pressed steel tray, suitcases and duffel bags.

| Before | After |
| --- | --- |
| ![Before: Wheelie bins, a fire hydrant and a litter bin.](changelog/v2.9.4/bins-hydrants-and-wheelbarrows-like-the-real-things/street-before.jpg) | ![After: Wheelie bins, a fire hydrant and a litter bin.](changelog/v2.9.4/bins-hydrants-and-wheelbarrows-like-the-real-things/street-after.jpg) |

*Wheelie bins, a fire hydrant and a litter bin.*

| Before | After |
| --- | --- |
| ![Before: A pram, a wheelbarrow and luggage left in the street.](changelog/v2.9.4/bins-hydrants-and-wheelbarrows-like-the-real-things/yard-before.jpg) | ![After: A pram, a wheelbarrow and luggage left in the street.](changelog/v2.9.4/bins-hydrants-and-wheelbarrows-like-the-real-things/yard-after.jpg) |

*A pram, a wheelbarrow and luggage left in the street.*

<details>
<summary>Explore this change</summary>

- Colours still vary from street to street as before.
- Together they take about as many triangles as before: hydrants and litter bins fewer, prams and wheelbarrows more.

</details>

#### The browser game loads sooner with the new music

In a browser, each piece of the new soundtrack downloads when it first plays, instead of adding 13 MB to the wait before the game starts.

<details>
<summary>Explore this change</summary>

- The menu's theme starts a moment after the menu appears, and a battle's pieces arrive as they're wanted.
- If a piece doesn't arrive, the game carries on without it and asks for it again later.
- Nothing changes in the downloaded game, which has the whole soundtrack already.

</details>

#### Ducks, garden birds and the perched eagle have real plumage

Seen up close, birds now look like the real thing: mallard drakes and hens, sparrows, starlings, pigeons and sanderlings with every feather painted, and the bald eagle at its nest with a proper hooked bill and talons.

| Before | After |
| --- | --- |
| ![Before: A mallard drake and hen.](changelog/v2.9.4/ducks-and-garden-birds-with-real-plumage/mallards-before.jpg) | ![After: A mallard drake and hen.](changelog/v2.9.4/ducks-and-garden-birds-with-real-plumage/mallards-after.jpg) |

*A mallard drake and hen.*

| Before | After |
| --- | --- |
| ![Before: A sparrow, a starling, a pigeon and a sanderling.](changelog/v2.9.4/ducks-and-garden-birds-with-real-plumage/garden-before.jpg) | ![After: A sparrow, a starling, a pigeon and a sanderling.](changelog/v2.9.4/ducks-and-garden-birds-with-real-plumage/garden-after.jpg) |

*A sparrow, a starling, a pigeon and a sanderling.*

<details>
<summary>Explore this change</summary>

- In the air they level out, tuck up their legs and beat their wings as before.
- Far-off birds are drawn as before, so big flocks cost no more; a duck close by has about 600 more triangles, a perched
  eagle about 270 fewer.

</details>

#### Explosions look like filmed ones

Shells burst in a ball of fire that is swallowed by the column of earth they tear up, fuel goes up in a rolling fireball that chokes on its own black smoke, and rounds in the river throw up tall white water.

[Watch: A barrage at sunset: fire breaks through the earth each shell tears up, and older bursts hang and rain back down](https://web-production-5a4c1.up.railway.app/changelog/#v2.9.4) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.9.4/explosions-from-real-footage/clip.webm))

<details>
<summary>Explore this change</summary>

- Heavy shells, mortar bombs and grenades each throw up their own shape of burst, and no two land quite alike.
- The earth takes the colour of the ground: dark in mud, brown in fields, pale sand in the desert, white in snow.
- Bursts are lit by the sun, moon and fires around them, stop at walls, and hold up from overhead as well as on foot.
- Low effects and the browser version keep the earlier explosions.

</details>

#### Men set off sooner when you order a whole army

Send hundreds of men off at once and the last of them is on his way in about a third of a second, down from two thirds, and working out their routes no longer makes the battle stumble.

<details>
<summary>Explore this change</summary>

- Routes are worked out in between, on parts of the processor that had nothing to do.
- Nobody goes a different way for it: the routes are the ones they were.

</details>

#### Mortars and missile launchers look like the real weapons

The mortar in its pit, the Javelin and the recoilless gun at anti-tank posts are properly modelled now, with their sights, handwheels, grips and tripods.

| Before | After |
| --- | --- |
| ![Before: The mortar, the Javelin and the SPG-9 recoilless gun, before and after.](changelog/v2.9.4/modelled-mortar-and-missile-launchers/weapons-before.jpg) | ![After: The mortar, the Javelin and the SPG-9 recoilless gun, before and after.](changelog/v2.9.4/modelled-mortar-and-missile-launchers/weapons-after.jpg) |

*The mortar, the Javelin and the SPG-9 recoilless gun, before and after.*

<details>
<summary>Explore this change</summary>

- **Mortar:** a finned tube on a ribbed baseplate, with its bipod, elevating screw and sight. The crew's hands still meet it where they did.
- **Javelin:** the launch tube with foam end caps and the sight unit clamped to its side, standing on a tripod behind the bags.
- **SPG-9:** the long barrel, the flared nozzle and the optical sight on three legs.
- They get lighter with distance by themselves and cost no draw call of their own.

</details>

#### No more freezes late in battles on big maps with water

Late in a battle on a big map, the game froze for up to a sixteenth of a second every half minute or so while the AI picked squads for its landing boat to take on a raid. Now it rules out squads nowhere near the boat's water at once, and the freeze is gone.

<details>
<summary>Explore this change</summary>

- The AI picks the same squads for its raids, and the battle plays out exactly as before.
- On a 4 km battle the worst moment from twenty minutes on went from 62 to 66 ms down to 22 ms, with none over 33 ms.

</details>

#### No stall when a player joins your battle

When someone joined a battle you were hosting, your game stopped for a tenth of a second while it wrote up the battlefield to send them. Now the buildings, trees and walls are written up a few at a time over the frames before, so the hitch is less than half as long.

<details>
<summary>Explore this change</summary>

- The joining player gets the battlefield as it stands when it's sent, exactly as before: anything changed meanwhile is written up again.
- On a 1 km battle the host's worst frame as a player joined went from 107 to 129 ms down to 40 to 50 ms.
- Battles you play on your own load just as before.

</details>

#### Real-looking rooms behind house and shop windows

The rooms you see through windows look like real rooms now: worn wallpaper, scuffed floorboards, upholstered chairs, cluttered shop shelves and rubble in bombed-out rooms, lamp-lit at night, in place of plain blocky furniture.

| Before | After |
| --- | --- |
| ![Before: A cottage's windows by day. Before, each room was built of flat blocks; now each looks like a photograph of a lived-in room, with the same walls and furniture in the same places.](changelog/v2.9.4/photographed-rooms-behind-windows/close-day-before.jpg) | ![After: A cottage's windows by day. Before, each room was built of flat blocks; now each looks like a photograph of a lived-in room, with the same walls and furniture in the same places.](changelog/v2.9.4/photographed-rooms-behind-windows/close-day-after.jpg) |

*A cottage's windows by day. Before, each room was built of flat blocks; now each looks like a photograph of a lived-in room, with the same walls and furniture in the same places.*

| Before | After |
| --- | --- |
| ![Before: At night: rooms lit only by their own lamps, warm pools of light and dark corners, instead of evenly lit boxes.](changelog/v2.9.4/photographed-rooms-behind-windows/close-night-before.jpg) | ![After: At night: rooms lit only by their own lamps, warm pools of light and dark corners, instead of evenly lit boxes.](changelog/v2.9.4/photographed-rooms-behind-windows/close-night-after.jpg) |

*At night: rooms lit only by their own lamps, warm pools of light and dark corners, instead of evenly lit boxes.*

<details>
<summary>Explore this change</summary>

- **Every room was repainted:** sitting rooms, kitchens, bedrooms, dining rooms, a study, a nursery, two rooms the
  war has been through, a grocer's and a general store, each by day and at night.
- **Sharper up close:** the rooms are drawn at twice the detail, so they hold up when you look in from the street on
  foot.
- Windows still pick their room, mirror it and tint it as before, so neighbouring windows differ, and the rooms keep
  their depth as you walk past.

</details>

#### Armoured cars look like the real thing

The Humvee, JLTV, Hunter, Ifrit, Strider and Tigr have new bodies: thick doors on heavy hinges, bolted window frames, real grilles, lamps and tow hooks, and cargo beds, all in their army's camouflage.

| Before | After |
| --- | --- |
| ![Before: The six armoured cars side by side, before and after.](changelog/v2.9.4/rebuilt-armoured-cars/front-before.jpg) | ![After: The six armoured cars side by side, before and after.](changelog/v2.9.4/rebuilt-armoured-cars/front-after.jpg) |

*The six armoured cars side by side, before and after.*

<details>
<summary>Explore this change</summary>

- **New bodies** for the Humvee, JLTV, Hunter, Ifrit, Strider and Tigr, with every gun and sensor mast they carry.
- **Seats behind the glass** in the Humvee, JLTV and Tigr, and small thick armoured panes on the others.
- **Lighter at a distance:** each body has four simpler versions the game steps down through as it gets smaller on
  screen.

</details>

#### Army trucks have real cabs

The supply trucks of every army have new cabs: pressed doors and bonnets, proper grilles and lamps, bumpers with tow hooks, and seats and a dash behind clear windows, all in their army's camouflage.

| Before | After |
| --- | --- |
| ![Before: The HEMTT, the Tempest and the Zamak side by side. Before, boxes with flat fronts; now cabs with shaped panels, lamps, grilles and seats behind the glass.](changelog/v2.9.4/rebuilt-army-trucks/front-before.jpg) | ![After: The HEMTT, the Tempest and the Zamak side by side. Before, boxes with flat fronts; now cabs with shaped panels, lamps, grilles and seats behind the glass.](changelog/v2.9.4/rebuilt-army-trucks/front-after.jpg) |

*The HEMTT, the Tempest and the Zamak side by side. Before, boxes with flat fronts; now cabs with shaped panels, lamps, grilles and seats behind the glass.*

<details>
<summary>Explore this change</summary>

- **New cabs** for the supply truck, the FIA lorry, the HEMTT, the Tempest and the Zamak, on every version that
  carries troops, cargo, ammunition, fuel, a workshop or a launcher.
- **Camouflage that follows the shape:** the cabs wear the same pattern as the bed behind them.
- **Lighter at a distance:** each cab has four simpler versions the game steps down through as it gets smaller on
  screen.

</details>

#### Cars, vans and pickups look like real ones

The cars, vans and small trucks in towns and in the field have new bodies: pressed panels, proper lamps and grilles, seats and a dash behind clear windows, and dust along the sills. Streets now mix hatchbacks, saloons and estates.

| Before | After |
| --- | --- |
| ![Before: A hatchback, an SUV and a pickup in the same places. Before, flat sides and grey windows; now rounded panels, real lamps and seats behind clear glass.](changelog/v2.9.4/rebuilt-cars-and-vans/street-before.jpg) | ![After: A hatchback, an SUV and a pickup in the same places. Before, flat sides and grey windows; now rounded panels, real lamps and seats behind clear glass.](changelog/v2.9.4/rebuilt-cars-and-vans/street-after.jpg) |

*A hatchback, an SUV and a pickup in the same places. Before, flat sides and grey windows; now rounded panels, real lamps and seats behind clear glass.*

| Before | After |
| --- | --- |
| ![Before: The ambulance, the off-roader and the pickup with a heavy machine gun, before and after.](changelog/v2.9.4/rebuilt-cars-and-vans/field-before.jpg) | ![After: The ambulance, the off-roader and the pickup with a heavy machine gun, before and after.](changelog/v2.9.4/rebuilt-cars-and-vans/field-after.jpg) |

*The ambulance, the off-roader and the pickup with a heavy machine gun, before and after.*

<details>
<summary>Explore this change</summary>

- **New bodies** for the hatchback and its rally version, the SUV, the pickup with its gun, recoilless and repair
  versions, the off-roader with its hard top or an open gun mount, and the minibus, ambulance and works van.
- **Parked cars vary more:** a small family car is now a hatchback, a saloon or an estate.
- **Lighter at a distance:** each body has four simpler versions the game steps down through as it gets smaller on
  screen, so close-ups gain detail without crowded towns costing more.
- They still come in every colour, get wet in rain, gather snow, and burn out when they're wrecked.

</details>

#### The Rebels' gun pickups look like real trucks

The gun pickup and the anti-aircraft pickup have a new body: rounded panels, a cab with seats and a dash behind clear windows, a ribbed bed, and paint that chips and rusts where a worn truck's would. It has as many triangles as the old one.

| Before | After |
| --- | --- |
| ![Before: The gun pickup from the front. Before, flat sides and grey windows; now rounded, dusty panels, a proper grille and lamps, and seats behind clear glass.](changelog/v2.9.4/rebuilt-gun-pickups/front-before.jpg) | ![After: The gun pickup from the front. Before, flat sides and grey windows; now rounded, dusty panels, a proper grille and lamps, and seats behind clear glass.](changelog/v2.9.4/rebuilt-gun-pickups/front-after.jpg) |

*The gun pickup from the front. Before, flat sides and grey windows; now rounded, dusty panels, a proper grille and lamps, and seats behind clear glass.*

| Before | After |
| --- | --- |
| ![Before: From behind: the bed has a ribbed floor and wheel tubs, and its tailgate, tail lights and step bumper look like the real thing.](changelog/v2.9.4/rebuilt-gun-pickups/rear-before.jpg) | ![After: From behind: the bed has a ribbed floor and wheel tubs, and its tailgate, tail lights and step bumper look like the real thing.](changelog/v2.9.4/rebuilt-gun-pickups/rear-after.jpg) |

*From behind: the bed has a ribbed floor and wheel tubs, and its tailgate, tail lights and step bumper look like the real thing.*

<details>
<summary>Explore this change</summary>

- Trucks still come in different colours. Some have a rear door in grey primer and some have sand brushed over their
  paint.
- Dust climbs the sills and arches. Rain soaks the bodywork and snow settles on the roof and bonnet, as on other
  vehicles.
- The wrecks keep the new body too, burnt out over its own paint.

</details>

#### Helicopters look like the real thing

Eight helicopters, the BTR-80, the tractor and the quad bike have new bodies: riveted panels, engine intakes and exhausts, framed windscreens with the crew behind them, and paint that follows the shape.

| Before | After |
| --- | --- |
| ![Before: The Huron, with the Hummingbird behind it, before and after.](changelog/v2.9.4/rebuilt-helicopters/front-before.jpg) | ![After: The Huron, with the Hummingbird behind it, before and after.](changelog/v2.9.4/rebuilt-helicopters/front-after.jpg) |

*The Huron, with the Hummingbird behind it, before and after.*

| Before | After |
| --- | --- |
| ![Before: The BTR-80, the tractor and the quad bike, before and after.](changelog/v2.9.4/rebuilt-helicopters/ground-before.jpg) | ![After: The BTR-80, the tractor and the quad bike, before and after.](changelog/v2.9.4/rebuilt-helicopters/ground-after.jpg) |

*The BTR-80, the tractor and the quad bike, before and after.*

<details>
<summary>Explore this change</summary>

- **New bodies** for the Black Hawk, the attack helicopter, the Ghost Hawk, the Huron, the Mohawk, the Hellcat, the
  Orca and the Hummingbird with its armed and civilian versions.
- **On the ground:** the BTR-80 on its eight wheels, the farm tractor with its glazed cab, and the quad bike.
- **Lighter at a distance:** each body has three or four simpler versions the game steps down through as it gets
  smaller on screen, and thin parts such as tail booms and fins keep their shape in all of them.

</details>

#### Stone, concrete and tin look like the real thing

Stone walls, concrete, tin roofs, painted boards and tent canvas have new surfaces, with real stones, ridges and wear in place of drawn patterns.

| Before | After |
| --- | --- |
| ![Before: A field wall, a security wall and the church, before and after.](changelog/v2.9.4/repainted-walls-and-roofs/walls-before.jpg) | ![After: A field wall, a security wall and the church, before and after.](changelog/v2.9.4/repainted-walls-and-roofs/walls-after.jpg) |

*A field wall, a security wall and the church, before and after.*

| Before | After |
| --- | --- |
| ![Before: The watchtower, the barracks and the dock shed, before and after.](changelog/v2.9.4/repainted-walls-and-roofs/roofs-before.jpg) | ![After: The watchtower, the barracks and the dock shed, before and after.](changelog/v2.9.4/repainted-walls-and-roofs/roofs-after.jpg) |

*The watchtower, the barracks and the dock shed, before and after.*

<details>
<summary>Explore this change</summary>

- **Stone:** field walls are built of rounded fieldstones, and churches and stone houses of coursed blocks.
- **Concrete:** walls and barriers show the marks of the boards they were cast against instead of a speckle.
- **Tin:** roofs have ridges that run down the slope, with rust bleeding from the laps.
- **Timber and canvas:** painted boards and tents have grain and weave you can see up close.

</details>

#### Rifles, machine guns and launchers modelled on the real weapons

Soldiers carry properly modelled weapons now: carbines with their optics and curved magazines, AK rifles with wooden furniture, belt-fed machine guns, sniper rifles, and rocket launchers with a warhead at the front.

| Before | After |
| --- | --- |
| ![Before: A Rebel machine gunner with the PKM: belt box, bipod, carrying handle and skeleton stock.](changelog/v2.9.4/rifles-and-machine-guns-modelled-on-the-real-weapons/pkm-before.jpg) | ![After: A Rebel machine gunner with the PKM: belt box, bipod, carrying handle and skeleton stock.](changelog/v2.9.4/rifles-and-machine-guns-modelled-on-the-real-weapons/pkm-after.jpg) |

*A Rebel machine gunner with the PKM: belt box, bipod, carrying handle and skeleton stock.*

| Before | After |
| --- | --- |
| ![Before: An RPG-7 slung on a Rebel soldier, with its flared breech, sight and warhead, and an AKM in his hands.](changelog/v2.9.4/rifles-and-machine-guns-modelled-on-the-real-weapons/rpg-before.jpg) | ![After: An RPG-7 slung on a Rebel soldier, with its flared breech, sight and warhead, and an AKM in his hands.](changelog/v2.9.4/rifles-and-machine-guns-modelled-on-the-real-weapons/rpg-after.jpg) |

*An RPG-7 slung on a Rebel soldier, with its flared breech, sight and warhead, and an AKM in his hands.*

<details>
<summary>Explore this change</summary>

- **Coalition:** the M4 carbine and its short version, the M249 and M240 machine guns, the M2010 sniper rifle and the AT4.
- **Rebels:** the AKM, the PKM machine gun, the SVD sniper rifle and the RPG-7.
- Your own rifle in first person is the new model too.
- A soldier up close has 1 to 11% more triangles than before; further away the guns get lighter by themselves, and they
  still cost no draw call of their own.

</details>

#### Shells throw up lumps of soil, and their smoke rises out of the dust

Earth thrown up by a shell used to look like combed hair, and its dark smoke like a sticker on bright sand. Now lumps of soil fly up and break apart, and the smoke climbs out of dust the colour of the ground.

| Before | After |
| --- | --- |
| ![Before: The same barrage: hanging strands and smoke stuck on pale discs before, flying soil and smoke rising from brown dust now.](changelog/v2.9.4/shell-bursts-throw-soil/before.jpg) | ![After: The same barrage: hanging strands and smoke stuck on pale discs before, flying soil and smoke rising from brown dust now.](changelog/v2.9.4/shell-bursts-throw-soil/after.jpg) |

*The same barrage: hanging strands and smoke stuck on pale discs before, flying soil and smoke rising from brown dust now.*

<details>
<summary>Explore this change</summary>

- The lumps are lit from above and thin out as the earth falls back.
- Dust from grass and dry ground is browner and less bright. Mud, rubble, roads and snow keep their own colours.
- When the dust settles before a big shell's smoke has gone, the smoke still reaches down to the crater.

</details>

#### Battles load faster when the graphics card is busy

Where frames are slow to draw behind the loading screen, more of the battle is now built in each one, so the load takes fewer of them.

<details>
<summary>Explore this change</summary>

- The last part of the load, preparing the grass and the terrain lighting, no longer goes a sliver at a time.
- The loading screen still waits for the whole battle.
- On a computer that draws quickly, loading takes about as long as before.
- If some of the game's files are missing or out of date, starting a battle takes you back to the menu and says so,
  where the loading screen used to stay up for good.

</details>

#### A smoother title screen

The opening map draws once instead of twice while it covers the menu, leaving more time for each frame on slower graphics hardware.

### Fixed

#### Base masts, flags and beach weed look real

The white blocks that hung in the air beside a base's radio mast are gone, flags are folded cloth instead of flat boards, and the weed along a beach lies in clumps instead of a pattern of dots.

| Before | After |
| --- | --- |
| ![Before: The mast's wires ended at white blocks floating beside the base; now they run to pickets in the ground, and the flag is cloth.](changelog/v2.9.4/base-masts-stand-on-the-ground/base-before.jpg) | ![After: The mast's wires ended at white blocks floating beside the base; now they run to pickets in the ground, and the flag is cloth.](changelog/v2.9.4/base-masts-stand-on-the-ground/base-after.jpg) |

*The mast's wires ended at white blocks floating beside the base; now they run to pickets in the ground, and the flag is cloth.*

| Before | After |
| --- | --- |
| ![Before: The weed left by the tide was a band of hard dots; now it lies in uneven clumps.](changelog/v2.9.4/base-masts-stand-on-the-ground/beach-before.jpg) | ![After: The weed left by the tide was a band of hard dots; now it lies in uneven clumps.](changelog/v2.9.4/base-masts-stand-on-the-ground/beach-after.jpg) |

*The weed left by the tide was a band of hard dots; now it lies in uneven clumps.*

<details>
<summary>Explore this change</summary>

- The square black shadows those blocks threw on the ground are gone too.
- Flags on bases, towns, barracks, factories and depots now all fly downwind.
- The grass down the middle of dirt tracks grows in patches instead of a pattern of dots.

</details>

#### Camouflage nets hang in one piece

Scraps of a base's camouflage net no longer hang in the air beside it. The net's edge is torn and uneven all the way round, and so is the shadow under it.

| Before | After |
| --- | --- |
| ![Before: Pieces of the net hung loose below its edge on bare cords; now the whole edge is ragged and joined up.](changelog/v2.9.4/camouflage-nets-hold-together/net-before.jpg) | ![After: Pieces of the net hung loose below its edge on bare cords; now the whole edge is ragged and joined up.](changelog/v2.9.4/camouflage-nets-hold-together/net-after.jpg) |

*Pieces of the net hung loose below its edge on bare cords; now the whole edge is ragged and joined up.*

<details>
<summary>Explore this change</summary>

- Camouflage nets over dug-in positions get the same edge.

</details>

#### Convoy dust, landed parachutes and burning houses look right

Convoys trail one long bank of dust, a landed parachute lies crumpled clear of the jumper, and the walls of a burning house no longer wobble like jelly.

| Before | After |
| --- | --- |
| ![Before: A convoy's dust broke up into glowing balls, with pale discs on the road; now it hangs as one bank.](changelog/v2.9.4/even-convoy-dust-and-landed-parachutes/convoy-before.jpg) | ![After: A convoy's dust broke up into glowing balls, with pale discs on the road; now it hangs as one bank.](changelog/v2.9.4/even-convoy-dust-and-landed-parachutes/convoy-after.jpg) |

*A convoy's dust broke up into glowing balls, with pale discs on the road; now it hangs as one bank.*

| Before | After |
| --- | --- |
| ![Before: A landed parachute lay across the street like a lid; now it lies in a smaller crumpled heap.](changelog/v2.9.4/even-convoy-dust-and-landed-parachutes/canopy-before.jpg) | ![After: A landed parachute lay across the street like a lid; now it lies in a smaller crumpled heap.](changelog/v2.9.4/even-convoy-dust-and-landed-parachutes/canopy-after.jpg) |

*A landed parachute lay across the street like a lid; now it lies in a smaller crumpled heap.*

<details>
<summary>Explore this change</summary>

- While you hang under a parachute, its lines no longer cross your view as thick white bars.
- Spent cases are smaller and brass coloured instead of bright orange, and bullet marks on walls differ from one another.
- Soldiers in blue no longer glow in evening light, and a man standing behind a squadmate no longer shows bright patches through him.
- Trucks and tanks in plain view no longer show blue marks through their own bodywork.

</details>

#### Bridges, farm roads and the screen's edge are tidied up

Grass and reeds no longer come up through bridge decks, farm fences and power poles stay off the road, and burnt-out vehicles no longer sit among glowing balls of smoke.

| Before | After |
| --- | --- |
| ![Before: The last planks of the bridge were under the bank's grass, with reeds growing through the deck; now it's clear from bank to bank.](changelog/v2.9.4/no-grass-through-bridges/bridge-before.jpg) | ![After: The last planks of the bridge were under the bank's grass, with reeds growing through the deck; now it's clear from bank to bank.](changelog/v2.9.4/no-grass-through-bridges/bridge-after.jpg) |

*The last planks of the bridge were under the bank's grass, with reeds growing through the deck; now it's clear from bank to bank.*

| Before | After |
| --- | --- |
| ![Before: The farm's fence and one of its poles stood on the road; now both stand beside it.](changelog/v2.9.4/no-grass-through-bridges/farm-before.jpg) | ![After: The farm's fence and one of its poles stood on the road; now both stand beside it.](changelog/v2.9.4/no-grass-through-bridges/farm-after.jpg) |

*The farm's fence and one of its poles stood on the road; now both stand beside it.*

<details>
<summary>Explore this change</summary>

- When fuel spilt round a burnt-out vehicle stops burning, its smoke thins away. It used to turn at once into thick pale balls lit orange by a fire that was out.
- At the best graphics settings, the dark specks in the grass down the side of the screen are gone as the camera moves.

</details>

#### Snowy crossroads and clouds lose their straight edges

In snow, town crossroads were a flat pale square dropped on the road. They are now ploughed like the streets that meet there, with wheel tracks running across and snow banks curving round the corners. Clouds no longer stop at a tall straight wall where one kind of cloud meets another.

| Before | After |
| --- | --- |
| ![Before: The pale square in the middle of the crossroads is gone, and the wheel tracks run on across it.](changelog/v2.9.4/no-straight-edges-in-snow-and-sky/crossroads-before.jpg) | ![After: The pale square in the middle of the crossroads is gone, and the wheel tracks run on across it.](changelog/v2.9.4/no-straight-edges-in-snow-and-sky/crossroads-after.jpg) |

*The pale square in the middle of the crossroads is gone, and the wheel tracks run on across it.*

| Before | After |
| --- | --- |
| ![Before: The big cloud left of centre ended in a straight wall and now ends in a rounded, lumpy edge.](changelog/v2.9.4/no-straight-edges-in-snow-and-sky/clouds-before.jpg) | ![After: The big cloud left of centre ended in a straight wall and now ends in a rounded, lumpy edge.](changelog/v2.9.4/no-straight-edges-in-snow-and-sky/clouds-after.jpg) |

*The big cloud left of centre ended in a straight wall and now ends in a rounded, lumpy edge.*

<details>
<summary>Explore this change</summary>

- Zebra crossings and parking bay lines on snowy streets are worn by the same wheel tracks as the road under them.
- There is more open blue sky between flat cloud and heaped cloud than before. Rain skies stay closed.
- A few clouds can still show a steep side.

</details>

#### Nuclear strikes, torpedoes and stone fords look right

A nuclear strike burns the ground black in the middle and fades out into the grass, a torpedo leaves a streak of white water instead of a row of dots, and stone fords stand clear of the water, laid with broken rock like the river banks.

| Before | After |
| --- | --- |
| ![Before: The burnt ground ended at a hard black edge and the thin dust was striped with lines; now both fade out softly.](changelog/v2.9.4/nuke-torpedo-wakes-and-fords/nuke-before.jpg) | ![After: The burnt ground ended at a hard black edge and the thin dust was striped with lines; now both fade out softly.](changelog/v2.9.4/nuke-torpedo-wakes-and-fords/nuke-after.jpg) |

*The burnt ground ended at a hard black edge and the thin dust was striped with lines; now both fade out softly.*

| Before | After |
| --- | --- |
| ![Before: Torpedoes left evenly spaced white dots and a boat's bow wave; now they leave a streak of bubbles.](changelog/v2.9.4/nuke-torpedo-wakes-and-fords/wake-before.jpg) | ![After: Torpedoes left evenly spaced white dots and a boat's bow wave; now they leave a streak of bubbles.](changelog/v2.9.4/nuke-torpedo-wakes-and-fords/wake-after.jpg) |

*Torpedoes left evenly spaced white dots and a boat's bow wave; now they leave a streak of bubbles.*

<details>
<summary>Explore this change</summary>

- The ground right under a nuclear burst burns too, instead of staying green.
- The stem of the mushroom cloud no longer ends in a flat disc on the ground.
- A finished stone ford stands clear of the river instead of lying under it, and vehicles and men cross on top of it. No loose white shards lie on the grass beside it.
- Rockets and missiles light up their own smoke again.

</details>

#### Frontline plays in the browser again

The browser game and the website's 3D models had stopped loading. Both are back, and battles in a browser now run on the same fast simulation as the desktop game.

<details>
<summary>Explore this change</summary>

- **The browser game starts again.** It had been stuck on an empty screen before the menu appeared.
- **The Field Manual's 3D models are back** on the website.
- **Battles use the desktop game's simulation code**, built for browsers, so a browser has less work to do each moment.

</details>

#### Distant tracers and parachute lines are whole, not dotted

Seen from the battle camera, tracers, sparks and the lines of a parachute or a flare no longer break up into rows of dots.

| Before | After |
| --- | --- |
| ![Before: A far tracer was a row of dots; now it is one thin line.](changelog/v2.9.4/thin-lines-stay-whole/tracers-before.jpg) | ![After: A far tracer was a row of dots; now it is one thin line.](changelog/v2.9.4/thin-lines-stay-whole/tracers-after.jpg) |

*A far tracer was a row of dots; now it is one thin line.*

| Before | After |
| --- | --- |
| ![Before: Parachute lines were dashed with gaps; now they run whole down to the man.](changelog/v2.9.4/thin-lines-stay-whole/lines-before.jpg) | ![After: Parachute lines were dashed with gaps; now they run whole down to the man.](changelog/v2.9.4/thin-lines-stay-whole/lines-after.jpg) |

*Parachute lines were dashed with gaps; now they run whole down to the man.*

<details>
<summary>Explore this change</summary>

- Rain and snow far off keep their width too, so they no longer flicker between pixels.

</details>

## v2.9.3: New sound effects across the battlefield

*25 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.9.3)

### Improved

#### New sound effects across the battlefield

Gunfire, shells, bullet strikes, aircraft, weather, footsteps and wildlife all sound new and far less like a synthesiser: 95 sounds replaced.

<details>
<summary>Explore this change</summary>

- Each weapon has its own report with an echo behind it, from pistols and rifles to tank guns and the A-10's cannon.
- Shells rush in and are loudest just before they land.
- The battle beyond the horizon is heard as distant guns rolling off the hills.
- Wind, rain, fire, helicopters and drones have longer loops, so they repeat far less often.

</details>

### Fixed

#### No more black screen when a battle starts zoomed in

On Cinematic, a battle that began with the camera zoomed in close could show nothing but black behind the interface for as long as it lasted. It now shows the battlefield from the first frame.

| Before | After |
| --- | --- |
| ![Before: The same battle started zoomed in: black before, the battlefield now.](changelog/v2.9.3/no-black-picture-close-up/before.jpg) | ![After: The same battle started zoomed in: black before, the battlefield now.](changelog/v2.9.3/no-black-picture-close-up/after.jpg) |

*The same battle started zoomed in: black before, the battlefield now.*

<details>
<summary>Explore this change</summary>

- It happened with **Mountain reflections** turned on, which only Cinematic does by itself. Whether it struck depended
  on the map and on where the camera started.

</details>

#### No more rare crash while a battle's rivers are laid out

Now and then the game could crash while a battle was loading, as it cut the rivers, ponds and coast into the ground. That can no longer happen.

<details>
<summary>Explore this change</summary>

- The crash came while the banks were being shaped, most often when joining a battle with water on the map, and only
  once in a long while.
- The ground comes out exactly as before.

</details>

## v2.9.2: Deer, coyotes, bears and hares stand on real jointed legs

*24 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.9.2)

### Improved

#### Deer, coyotes, bears and hares stand on real jointed legs

The animals' legs bend where the real ones do instead of being three straight sticks: a deer's knee and high hock, a coyote up on its toes, a bear on broad flat paws. Necks run smoothly into the head, and ears are cupped.

| Before | After |
| --- | --- |
| ![Before: A buck standing and a doe grazing: jointed legs with a knee in front and a high hock behind, and a smooth neck down to the grass.](changelog/v2.9.2/jointed-legs-for-deer-coyotes-and-bears/deer-before.jpg) | ![After: A buck standing and a doe grazing: jointed legs with a knee in front and a high hock behind, and a smooth neck down to the grass.](changelog/v2.9.2/jointed-legs-for-deer-coyotes-and-bears/deer-after.jpg) |

*A buck standing and a doe grazing: jointed legs with a knee in front and a high hock behind, and a smooth neck down to the grass.*

| Before | After |
| --- | --- |
| ![Before: A coyote up on its toes, wrist and hock off the ground, instead of on straight posts.](changelog/v2.9.2/jointed-legs-for-deer-coyotes-and-bears/beast-before.jpg) | ![After: A coyote up on its toes, wrist and hock off the ground, instead of on straight posts.](changelog/v2.9.2/jointed-legs-for-deer-coyotes-and-bears/beast-after.jpg) |

*A coyote up on its toes, wrist and hock off the ground, instead of on straight posts.*

<details>
<summary>Explore this change</summary>

- **Deer:** the foreleg tucks its elbow under the chest and bends at a low knee; the hind leg has its ham, stifle and a
  hock standing high and back, over slim cannons and pasterns down to the hooves. The neck is deep at the chest and slim
  at the throat.
- **Coyotes** (and village dogs and cats, which share its frame) stand on their toes, with the wrist and hock off the
  ground and a thick ruffed neck.
- **Black bears** walk on broad flat paws, on thick jointed legs, with a broader head.
- **Hares** fold their big hind legs under the haunch onto long feet flat along the ground.
- Every one has cupped ears that read as hollows from the front.
- About the same triangles as before: a deer about 10% more, the others within a few percent.

</details>

#### Lighter shadows for the ground

The ground near the camera was drawn in full detail again for every shadow it casts, up to four times a frame. Smooth ground now takes a small part of those triangles, and looks the same.

<details>
<summary>Explore this change</summary>

- Shell holes, trenches and crags still cast their shadows in full detail. Only the smooth ground between them casts
  from larger triangles, never more than two centimetres off.
- In a large battle on open ground that takes away 5 to 38 percent of all the triangles drawn for shadows, and about a
  tenth on a hilly map.

</details>

#### Lighter shadows in woods

The roots at the foot of every tree were drawn in full detail again for their shadows, up to four times over. Those shadows now take under a third of the triangles, and look the same.

<details>
<summary>Explore this change</summary>

- With a wood or a leafy town close in view, that is about a twelfth less to draw for shadows. The roots and stumps
  themselves are drawn as before.

</details>

#### Shorter freeze when a side opens a new supply route

Each time a side took a town and a new supply road appeared on the map, the picture could stop for up to a fifth of a second. The road is now laid out eight times faster.

<details>
<summary>Explore this change</summary>

- The longer a side's roads already were, the longer the stop: it grew with every town taken.
- Roads look exactly as before.
- The town's streets are laid out faster while a battle loads too.

</details>

#### No more hitch every half minute on maps with water

When a side had a landing boat waiting for a raid and its squads were far from the water, the battle stalled for a moment every half minute while the AI looked for men to take. Now it sees at once that there's no water near them.

<details>
<summary>Explore this change</summary>

- The more squads a side kept inland, the longer the stall: two to four of them made 12 to 24 ms.
- The AI picks the same squads and lands them in the same places as before.

</details>

#### Fewer stalls when men are caught inside a new building

When a side put up a building where some of its own men were standing, those men asked for their route across the map again several times a second, all battle long, and each search could hold up the game for 5 to 15 ms. Now they ask again only when something has changed that could give them another way out.

<details>
<summary>Explore this change</summary>

- In an AI battle on a 2 km map where this happened, the worst moments came down from 17 to 25 ms to 10 to 12 ms, and the game spent a fortieth as long finding routes.
- The men caught inside still behave as before: they set off as soon as the building comes down or the ground round them changes.

</details>

#### Concrete T-walls and tank traps cast and rolled like the real thing

Concrete T-walls are cast in one piece now, haunched into a stem that tapers to a chamfered top, with forklift slots in the foot. Tank traps are made of proper steel angles, or old rails with a head, web and foot for the Rebels.

| Before | After |
| --- | --- |
| ![Before: A run of precast T-walls: one casting each, haunched into a tapering stem, with forklift slots in the foot.](changelog/v2.9.2/precast-walls-and-steel-hedgehogs/twall-before.jpg) | ![After: A run of precast T-walls: one casting each, haunched into a tapering stem, with forklift slots in the foot.](changelog/v2.9.2/precast-walls-and-steel-hedgehogs/twall-after.jpg) |

*A run of precast T-walls: one casting each, haunched into a tapering stem, with forklift slots in the foot.*

| Before | After |
| --- | --- |
| ![Before: A tank trap: real steel sections (an angle for the Coalition, an old rail for the Rebels) instead of flat strips.](changelog/v2.9.2/precast-walls-and-steel-hedgehogs/trap-before.jpg) | ![After: A tank trap: real steel sections (an angle for the Coalition, an old rail for the Rebels) instead of flat strips.](changelog/v2.9.2/precast-walls-and-steel-hedgehogs/trap-after.jpg) |

*A tank trap: real steel sections (an angle for the Coalition, an old rail for the Rebels) instead of flat strips.*

<details>
<summary>Explore this change</summary>

- **T-walls:** the stem tapers as it rises, the haunches slope up into it from the wide foot, and every edge is eased
  the way a precast mould leaves it. Each slab has a forklift slot through its foot either side of the stem.
- **Tank traps:** the Coalition's hedgehogs are welded from 120 mm steel angles, the Rebels' from lengths of old
  railway line, each with its real section instead of flat strips.
- The tank traps cost about 10% fewer triangles than before; a T-wall about 4% more.

</details>

#### Machine guns on their tripods look like the real weapons

The M240B, PKM, M2 and DShK in machine-gun nests and trench bays are cut to their real shapes instead of built from blocks: stepped receivers, swept stocks, raked grips, sights, rivets, vented barrel jackets and proper tripod feet.

| Before | After |
| --- | --- |
| ![Before: A Coalition M240B nest: the gun's stepped receiver, swept stock, raked grip, optic and tripod feet.](changelog/v2.9.2/sharper-machine-guns/mg-before.jpg) | ![After: A Coalition M240B nest: the gun's stepped receiver, swept stock, raked grip, optic and tripod feet.](changelog/v2.9.2/sharper-machine-guns/mg-after.jpg) |

*A Coalition M240B nest: the gun's stepped receiver, swept stock, raked grip, optic and tripod feet.*

| Before | After |
| --- | --- |
| ![Before: A Rebel DShK nest: the shield's sighting notch and bolted wings, the gun's receiver, sights and gas block.](changelog/v2.9.2/sharper-machine-guns/hmg-before.jpg) | ![After: A Rebel DShK nest: the shield's sighting notch and bolted wings, the gun's receiver, sights and gas block.](changelog/v2.9.2/sharper-machine-guns/hmg-after.jpg) |

*A Rebel DShK nest: the shield's sighting notch and bolted wings, the gun's receiver, sights and gas block.*

<details>
<summary>Explore this change</summary>

- **M240B:** the feed cover stands proud of the receiver, the polymer stock sweeps down to a rubber butt pad, the grip
  rakes back with its trigger in the guard, and the heat shield is vented. The optic has its bell and turrets.
- **PKM:** the laminated skeleton stock, the riveted receiver, the tall front sight with its ears and the slotted
  flash hider.
- **M2 .50 cal:** the flat riveted receiver with its trunnion block and top cover, the leaf sight, the perforated
  barrel support and a proper ammunition can with its lid and handle.
- **DShK:** the gun shield has its sighting notch and bolted wings, and the gun its ladder sight and gas block.
- Every tripod stands on flat feet, and the M240B's and M2's have the traversing handwheel.
- The guns cost a nest about 2% more triangles.

</details>

#### Shell bursts flash white-hot and throw up darker earth

A shell now goes off with a short white-hot flash before its fire turns orange, the earth it throws up is darker and thicker in the middle, and its dust cloud keeps more shade inside it. Smoke screens and cloud banks lose the faint banding they had up close.

[Watch: The same barrage from the same camera: before on the left, after on the right.](https://web-production-5a4c1.up.railway.app/changelog/#v2.9.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.9.2/shell-bursts-flash-and-throw-earth/before-and-after.webm))

<details>
<summary>Explore this change</summary>

- The flash of a shell burst is drawn a little nearer the eye, so rising ground in front of it no longer cuts its lower
  half off along a hard line.
- Earth thrown up by a burst is streaked along the way it flew, thick and dark where the clods are and thin at the
  edges, instead of a flat sheet stippled with dots.
- The billowing dust of a burst is shaded more deeply between its lobes, as thick dust is.
- Smoke screens and cloud banks on the mountains no longer show faint rings when seen up close.
- The ground and walls spend a little less of each frame on a lighting step only vehicles need.

</details>

#### Smaller hitches as men fall and as soldiers come close to the camera

Each man who falls near the camera now costs the frame about 40% less to set up as a body. A soldier who comes into close view is made over several frames instead of all in one, so firefights and squads walking up to the camera stutter less.

<details>
<summary>Explore this change</summary>

- A falling man's joints are now made once instead of being rebuilt several times over. A death costs 0.9 ms instead of 1.6 ms on our test machine, and its worst case drops from 4.5 ms to 1.6 ms. Bodies fall exactly as before.
- A soldier brought into close view is now made in six small steps, as many each frame as fit in a millisecond, and he stays as the distant figure until his own model is whole. In a 480-man battle on our test machine, the time a frame spends on this went from 4 ms (7.5 ms in one frame in ten) to 1.4 ms (2.2 ms in one frame in ten).
- The model no longer builds kit and materials that were thrown away straight after. The hidden character his animation is read from no longer carries its own meshes, which were also moved, unseen, every time he was posed. He looks exactly as before.

</details>

#### Shorter stall when a town changes hands

When a side took a town from the other, the game on the host stopped for 15 to 30 ms while both sides' supply roads were laid out again. Now only the captured town's road is laid at once, and the two sides' networks follow over the next two ticks, so the worst capture costs about a third as much.

<details>
<summary>Explore this change</summary>

- The town's lorry still waits its six seconds before it sets out, so its road is always ready before it leaves.
- A stretch of road that was already cleared of trees and walls isn't searched again unless something has fallen onto it since.
- Roads look and run exactly as before.

</details>

### Fixed

#### Smoke and dust no longer show burnt ground through them

A grass fire's burn, the char on a burning building, tank tracks and road markings sometimes drew on top of the smoke and dust in front of them. They now always sit under it. Shadows from fires and flares also cost far less on High and Cinematic.

<details>
<summary>Explore this change</summary>

- A shell landing in grass threw up its dust and smoke, and the black, glowing burn of the grass fire it started was
  drawn over the cloud instead of behind it.
- Road paint, oil stains, the char on burning walls and roofs and tank tracks in the mud could do the same to any
  smoke drifting over them.
- The soft shadows that fires, flares and explosions throw are now filtered more lightly where the picture is
  smoothed over several frames (High and Cinematic), which looks the same. In a burning village at night that took
  about 3 ms off each frame on a MacBook Pro.

</details>

## v2.9.1: Lighter shadows for distant soldiers

*22 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.9.1)

### Improved

#### Lighter shadows for distant soldiers

The shadows of soldiers far from the camera were drawn in as much detail as the soldiers themselves. They now take about a third fewer triangles in a big firefight, and look the same.

<details>
<summary>Explore this change</summary>

- Distant soldiers are drawn in groups, and the sun draws each group again for its shadow, up to four times. Those
  shadows now come from a plainer shape of each man. The men themselves are drawn as before.
- In three test battles that took away between a quarter and a half of the triangles drawn for those shadows.

</details>

#### Lighter shadows for nearby soldiers

Soldiers near the camera cast their shadows in as much detail as they were drawn themselves. Those shadows now take about a third fewer triangles in a big firefight, and look the same.

<details>
<summary>Explore this change</summary>

- The sun draws each soldier again for his shadow, up to four times. The shadow now comes from a plainer shape of him
  that moves with him. The soldier himself is drawn as before.

</details>

#### Fewer triangles in tank tracks

The tracks of an Abrams or a Bradley, seen from 20 to 50 metres away at High, now take under a third of the triangles they did, and look the same.

<details>
<summary>Explore this change</summary>

- Each track is some eighty separate shoes, and at the usual camera distances every one was drawn with its rounded
  edges and pin heads. A tank's two tracks took three times the triangles of its hull.
- Past the distance where those edges are smaller than a pixel or two, the shoes are now drawn with square ones, in the
  picture and in their shadows.

</details>

#### No more shadows drawn where you can't see them

Woods, houses and river banks beside and behind the view were drawn into the sun's shadows every frame, though their shadows fell off the screen. They are now left out, and the picture is the same.

<details>
<summary>Explore this change</summary>

- That takes away 11 to 27 percent of all the triangles drawn for shadows in a battle, most when the camera is high up.
- Anything out of view whose shadow does reach into it still casts one: a tall pine just off the edge of the screen, or
  a hillside wood when the sun is low.

</details>

#### Shorter freeze when a nuclear strike lands

The picture still froze for a moment as a nuclear strike brought a street down. That freeze is now shorter.

<details>
<summary>Explore this change</summary>

- The burst, the rubble and the debris left lying about look the same.
- When a house loses its lights, its walls and roof go dark one after another over a few frames instead of all in one.

</details>

#### Less CPU work in crowded firefights

Soldiers spend less time finding nearby enemies, checking their weapons and tracking rounds that pass close enough to make them duck. The game also updates what each side can see and where its troops expect danger more quickly, at the same intervals.

#### No freeze when an aircraft is called in

Calling in a strike jet, gunship, drone or transport stopped the picture for up to half a second, every time, whichever side called it. The aircraft is now made ready before it can be called.

<details>
<summary>Explore this change</summary>

- The A-10 was the worst, at about half a second.
- Aircraft arrive as quickly as before, and look the same.

</details>

#### Smaller hitch from tanks with their turret blown off

The picture could catch for a moment as a wreck with its turret lying beside it first appeared. That catch is now about half as long.

<details>
<summary>Explore this change</summary>

- It happened when a tank's ammunition went up, and when the camera first reached an old hulk that had lost its turret.
- The wrecks look the same, and the turret lies where it did.

</details>

#### No hitch at the first tank wreck of a battle

The picture could freeze for a moment when the first burnt-out tank of a battle came into view. What it needs is now read while the battle loads.

<details>
<summary>Explore this change</summary>

- It happened once a battle, when the camera first reached a burnt-out tank.
- Vehicles and wrecks look the same.

</details>

#### No freeze when a vehicle you ordered arrives

The picture could stop for up to a third of a second as the first tank, helicopter or other vehicle of its kind was delivered. It is now made ready while it's on order.

<details>
<summary>Explore this change</summary>

- It happened with the first of each kind you ordered from a factory, helipad or dock.
- Vehicles take as long to arrive as before, and look the same.

</details>

#### Squads pick out nearby threats faster

In a crowded firefight, soldiers can usually decide where to watch by checking just the four nearest reports. If several of those enemies have fallen, the squad looks farther down the list.

#### Less work to find nearby enemies

In crowded firefights, soldiers reuse space for tracking nearby units and picking out the seven closest threats.

<details>
<summary>Explore this change</summary>

Soldiers still check the same enemies in the same order, even when several are equally close.

</details>

### Fixed

#### Scaffolding comes down when construction finishes

In multiplayer, buildings could stay partly underground and surrounded by timber framing on a joining player’s screen. They now rise fully into place when the crew finishes work.

#### Scaffolding stays with the building

Moving the camera away from a construction site could leave timber framing visible on its own. The framing now disappears and returns with the unfinished building.

#### Mission autopilot in Skyhook and Kingpin

In Skyhook, the Nyx looks for another shot after backing away from armour. In Kingpin, the autopilot holds one Hunter back to cover the return trip.

#### No hitch at the first steps seen up close

The first soldiers you saw up close could make the picture catch as they began to walk, run or sidestep. Their moves are now made ready while the battle loads.

<details>
<summary>Explore this change</summary>

- It happened early in the first battle after starting the game, once for each way of moving.
- Soldiers look and move the same.

</details>

## v2.9.0: Machine-gun sections and sniper teams

*20 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.9.0)

### New

#### Machine-gun sections and sniper teams

Two new infantry squads at the Barracks: a machine-gun section that sets its gun up on cover and pins whoever it fires on, and a sniper and spotter in ghillie suits who drop the enemy's gunners and leaders from 150 m without being seen.

<details>
<summary>Explore this change</summary>

- **Machine-gun section** (Coalition M240, Rebel PKM crew): a gunner, an assistant gunner with the spare belts and
  a rifleman. Wherever they halt, the gunner carries the gun onto the nearest wall, sandbags or trench parapet and
  takes a few seconds to set it up, then opens fire by himself. He keeps sweeping the spot where men went to ground,
  and the assistant keeps the gun fed.
- **Suppression depends on cover**: machine-gun rounds crack past wide enough to rattle a whole squad. Men caught
  in the open are pinned flat, men behind a hedge a little less, and men behind
  sandbags or a stone wall are only kept down. A wall doesn't help once the gun is round behind it, and a trench
  doesn't help when the gun fires straight down it.
- **Sniper team** (Coalition M2010, Rebel Dragunov): a sniper and his spotter, both seeing further than anyone else
  on foot. One round kills out to 150 m. The sniper takes a moment on each new target, less with his spotter
  calling it, and goes for snipers, machine gunners, rocket men, leaders and medics first.
- **Hard to find**: lying still in their ghillies they're spotted at under half the usual range, and only men close
  by can tell where a shot came from.
- The AI builds both: its machine-gun sections set up as the base of fire in an attack, and its snipers take a hide
  on high, covered ground short of the objective.

</details>

#### Fight in marshes, steppe, pine forest or desert

Four new countries to fight over besides the mountain valley. Marsh bogs slow tanks to a crawl and hide men in the reeds. Herons, cranes and eagles have come too.

[Watch: The fen from above, a grey heron in its reed beds, the open steppe, the mixed spruce and Scots pine forest from above and along a road through it, and the desert coast.](https://web-production-5a4c1.up.railway.app/changelog/#v2.9.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.9.0/new-countries/new-countries.webm))

<details>
<summary>Explore this change</summary>

- **Pick a country** under Country when you set up a battle, host a game or wait in the lobby: Mountain valley (as
  before), Marsh, Steppe, Pine forest, Desert, or Random.
- **Marsh:** a flat fen of open pools, reed beds and tawny sedge. Bog is soft going: tanks crawl at a third of their speed, trucks and
  cars at a fifth, and men wade slowly, but the reeds and sedge hide them and give a little cover.
- **Steppe:** rolling, almost treeless grassland of tall, sun-bleached grass. Nowhere to hide but the folds of the ground.
- **Pine forest:** hills under dense spruce and Scots pine woods, with forest lakes. Close-range fighting, and hard going for armour.
- **Desert:** sand, gravel and bare ridges, no river and no mud, with an oasis or two.
- **Birds:** grey herons fish in the shallows and on the bogs, now and then a rare great blue heron. Flocks of
  cranes walk the bogs and fields and fly over in a V, calling. Golden eagles and white-tailed sea eagles circle high
  overhead. They're wary, and are up and away long before anyone gets close.
- **Gentler depth of field** on Ultra and Cinematic: the middle distance stays sharp and only the horizon softens. Ducks
  come round slowly instead of spinning on the spot, and a heron's stab at the water no longer snaps.

</details>

#### Bald eagles nest on the power poles out in the country

Out along the country roads, far from the town and villages, a few power poles carry a big stick nest on the crossarm, often with a bald eagle sitting on it. Bald eagles also soar over rivers, lakes and marshes.

[Watch: A country road with its line of power poles, a bald eagle sitting on its stick nest on top of one, and the eagle taking off from it.](https://web-production-5a4c1.up.railway.app/changelog/#v2.9.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.9.0/bald-eagles-and-nests/bald-eagles-and-nests.webm))

<details>
<summary>Explore this change</summary>

- **Nests:** a bulky heap of sticks on a pole's crossarm, with the wires running through it, sticks trailing
  underneath and droppings streaked down the pole. Only on country poles well away from the town and every village,
  never two close together, and a few at most on a map.
- **Bald eagles:** dark brown with the white head and tail, a yellow bill and a two-metre wingspan. One often sits
  on its nest, looking about and now and then turning round. Men coming up the road, a vehicle,
  gunfire or a shell nearby put it up: it drops off the edge, gathers way with slow, heavy beats, climbs away and soars. Later, when nobody's
  looking, it's back.
- Bald eagles also turn up among the soaring birds, mostly near water: over rivers, lakes, marshes and the coast.
- Like the rest of the wildlife they cost next to nothing: a far-off nest is one distance check a frame, and the
  nest's loose sticks fade out with the other fine scenery a little way off.

</details>

### Improved

#### Less to draw when soldiers are in view

Each soldier's rifle was drawn in full detail however small it was on screen, and again in his shadow. From a distance it is now drawn with far fewer triangles, and looks the same.

<details>
<summary>Explore this change</summary>

- The rifle in a soldier's hands is the same as ever up close. Further off, the game picks a lighter version of it, as
  it already did for the soldier himself.
- At 40 m on High, a rifle takes about an eighth of the triangles it did.

</details>

#### Less to draw in big battles

Groups of soldiers far away or out of view were drawn in more detail than anyone could see, or drawn when nobody was looking at them. Now they aren't, and the battle looks the same.

<details>
<summary>Explore this change</summary>

- Soldiers far from the camera are drawn in groups. The game judged each group by the patch of ground it might cover,
  70 m across, and not by where its men were. So men at the far side got the detail of men much nearer, and groups
  just out of view were drawn all the same.
- Each group is now judged by where its men stand. In two test battles that took away more than half of the triangles
  drawn for them, shadows included.

</details>

#### Less to draw for soldiers further up the field

From the middle distance, each soldier is now drawn with about half the triangles, in the picture and in his shadow, and looks the same.

<details>
<summary>Explore this change</summary>

- Up close nothing has changed. On High at 1440p the lighter soldier takes over about 47 m from the camera, where what
  differs is under a pixel or two.
- The finest mesh detail setting keeps the fuller soldier for longer.

</details>

#### Lighter shadows for tracks and sandbags

The shadows of tank tracks and sandbag walls were worked out from every pad, pin and fold, far finer than a shadow can show. They now take less to draw, and look the same.

<details>
<summary>Explore this change</summary>

- Further from the camera, a track's shadow now comes from a plainer shape of each of its pads, as the rest of the
  tank's shadow already did. A sandbag wall's shadow does the same. Up close nothing changes.
- In three test battles that took away more than half of the triangles drawn for those shadows.

</details>

#### Fewer catches when a squad fills the view

When a whole squad came into close view at once, the game ran slowly for a moment while it made each man's detailed model. Each one is quicker to make again, and the men look and move just the same.

<details>
<summary>Explore this change</summary>

- Every man was made ready for each of the 139 recorded movements he might ever use. Now he is given each one the
  first time he needs it.

</details>

#### No stutter as barracks and other base buildings go up

Breaking ground on a barracks, factory, research post, field hospital, helipad, tunnel or forward base no longer costs a stutter, on your side or the enemy's.

<details>
<summary>Explore this change</summary>

- A new base building used to be put together in a single frame, the moment it came into view. It's now put together over a few frames, and looks exactly the same.
- A building captured while it's still being put together flies its new owner's flag.

</details>

#### Shorter hitches as soldiers come into close view

Moving the camera in on a squad could make the game catch as each man's detailed model was made. Each one now takes about half as long to make, and looks just the same.

<details>
<summary>Explore this change</summary>

- A soldier seen from afar is a simple figure. His detailed model is made when the camera comes close, one man at a
  time.
- The game was making a second body for each man that was never shown, and working out again how he holds his rifle,
  which is the same for everyone.

</details>

#### Smoother frames with many soldiers close by

Big fights run a little smoother. Every soldier who had come close to the camera cost a bit of every frame from then on, even standing still or far away again. Now he only costs something when he moves.

<details>
<summary>Explore this change</summary>

- The gain grows with the number of men you have seen up close, so it shows most in a long, crowded battle.
- Nothing looks or plays differently.

</details>

#### Tall grass fades into the meadow instead of stopping at a line

On foot, the field of tall grass no longer ends at a hard line where the green suddenly changes. Out towards the end of its reach the grass thins away tuft by tuft and takes on the far meadow's colour.

| Before | After |
| --- | --- |
| ![Before: Looking across open grassland on foot. Before, a band of pale tall grass stopped at a line in front of the duller meadow beyond; now it thins out and its colour runs on into the meadow.](changelog/v2.9.0/tall-grass-blends-into-the-meadow/before.jpg) | ![After: Looking across open grassland on foot. Before, a band of pale tall grass stopped at a line in front of the duller meadow beyond; now it thins out and its colour runs on into the meadow.](changelog/v2.9.0/tall-grass-blends-into-the-meadow/after.jpg) |

*Looking across open grassland on foot. Before, a band of pale tall grass stopped at a line in front of the duller meadow beyond; now it thins out and its colour runs on into the meadow.*

<details>
<summary>Explore this change</summary>

- Tall grass is drawn out to 75 m (105 m on the top grass setting). It used to switch off in square patches
  32 m across, and far off you see only the tufts' pale, sunlit tips, so the field ended in a ragged pale line.
- Now each tuft sinks into the ground at its own distance over the last 30 m, and the farthest blades darken
  to the tone of the meadow beyond them, so there's no line to see. Reeds do the same at their own range.
- Seen most on foot and from vehicles. Almost no extra cost to the graphics card.

</details>

#### Settings, sign-in and replays get a Frontline folder of their own

The game now keeps your settings, sign-in, key bindings, replays and screenshots in a folder named Frontline, instead of a shared Godot folder. Everything you had comes over by itself the first time you start this version.

<details>
<summary>Explore this change</summary>

- Where it lives: `%APPDATA%\Frontline` on Windows, `~/Library/Application Support/Frontline` on a Mac and
  `~/.local/share/Frontline` on Linux. The browser version keeps its storage as before.
- The first launch copies your settings, sign-in and key bindings across and moves your replays and screenshots, so
  you stay signed in and nothing needs setting up again. Logs and graphics caches start fresh.
- Before, copies of the game run by developers and test tools on the same computer shared that Godot folder, and
  could read, refresh or wipe your sign-in. They no longer touch yours.

</details>

### Fixed

#### Burn marks in the browser no longer vanish at random

Playing in the browser with Scorch marks & craters on, every wreck now stands on its burnt ground, and where burn marks crowd together the newest always shows instead of random ones going missing.

| Before | After |
| --- | --- |
| ![Before: The truck in the middle now stands on scorched ground like the other wrecks, and the pickup's burnt patch is bigger.](changelog/v2.9.0/browser-scorch-marks-stay/wrecks-before.jpg) | ![After: The truck in the middle now stands on scorched ground like the other wrecks, and the pickup's burnt patch is bigger.](changelog/v2.9.0/browser-scorch-marks-stay/wrecks-after.jpg) |

*The truck in the middle now stands on scorched ground like the other wrecks, and the pickup's burnt patch is bigger.*

<details>
<summary>Explore this change</summary>

- The browser can draw only 8 marks on one patch of ground. Where a barrage, a grass fire or a burning wreck left
  more, some of them silently went missing, often the newest, and roads showed almost none. Now a crowded patch
  lets its oldest burn mark go to make room for the new one.
- In a long grass fire, the oldest burnt patches near the fire can fade out as new ones are laid.
- Roads in the browser take burn marks like the ground round them.
- In the browser a grass fire leaves one burnt patch rather than two marks laid one over the other. The glowing line
  of the fire itself is unchanged.
- The desktop game is unchanged.

</details>

#### Your settings survive the game being closed mid-save

Settings are now saved in a way that a crash, a forced quit or a power cut at the wrong moment can't wipe, and playing in a browser no longer sends a needless error report every time you sign in.

<details>
<summary>Explore this change</summary>

- The settings file is written whole beside the old one and then swapped in, so it's never left half-written. If a
  save was cut short, the next launch picks up the finished copy instead of starting over on defaults.
- In the browser, keeping your sign-in no longer trips an engine error (which the game reported home each time).

</details>

#### AI commanders' building work no longer catches the battle

In a long battle, the game could catch for a moment each time an AI commander put up a building. It no longer does, and choosing a spot for a building far from your base is lighter too.

<details>
<summary>Explore this change</summary>

- Finding out whether a spot was near enough to a FOB meant looking through every tree and wall on the map, twice for
  each building the AI put down.
- The outline of a building in your own hand did the same every frame while it was out of reach of a FOB, or when the
  building was a new FOB.
- Now only the bases and towns are looked at. Where you can build, and what the AI builds, is the same as before.

</details>

#### Smaller hitches as trenches are dug or shelled

Each time a trench was dug deeper, finished or caved in, the picture could catch for a moment, wherever on the map it was. Those catches are now much shorter.

<details>
<summary>Explore this change</summary>

- One section changing had every trench on the map drawn up again in a single frame. Now only the trenches it joins, or
  lies close beside, are.
- Trenches look the same, and the fighting in them isn't touched.

</details>

#### No hitch at the first shout of a battle

The first speech bubble of a battle, and the first figure to float up over a soldier, each made the game pause for a moment while it fetched the lettering. That is now done while the battle loads.

<details>
<summary>Explore this change</summary>

- It happened once or twice in every battle, often in the first few seconds, just as the shooting started.
- The lettering looks the same as before.

</details>

#### Less of a freeze when a nuclear strike lands

When a tactical nuclear strike burst over a town, the whole battle could stop for up to half a second. Now the blast rolls outwards, and that stop is about a tenth as long.

<details>
<summary>Explore this change</summary>

- Every tree, wall and roof in reach used to come down at the same instant. They now go nearest first, over about a
  second, while the flash and the fireball swell over them.
- What the strike destroys, and who it hurts, works as before.

</details>

#### Smaller hitches as fences and street furniture appear

Blocks with barbed wire or security fencing could catch the picture for a moment as they came into view. That catch is now much shorter, most of all in the browser.

<details>
<summary>Explore this change</summary>

- A block's fences, lamps and benches were all put together in one go at the end. Now they're put together a piece at
  a time.
- They look the same as before.

</details>

#### No more freeze when a bridge falls or is finished

Bringing down a bridge, mending one or throwing a new one across could stop the battle for a moment, longest on big maps with a coast. The battle now carries on without a catch.

<details>
<summary>Explore this change</summary>

- A bridge opens or closes the water under it to boats. The battle used to work out every boat's water on the whole map
  again each time; now it looks only at the water under that bridge.
- Boats go exactly where they could before, including through the gap once a bridge is down.

</details>

#### Less of a hitch when a town changes hands

The battle could catch for a moment when a town or village was captured or a new FOB was finished. That pause is now less than a third as long at its worst.

<details>
<summary>Explore this change</summary>

- Winning a town or finishing a FOB lays out that side's supply roads again, and the whole battle waited while it was
  done. The longer the roads, the longer the wait.
- Only stretches of new road are worked out now, and a new road goes down over about half a second instead of all in one
  go. The roads and the routes along them are the same as before.

</details>

#### No more stalls over a spot nobody can reach

When a soldier was told to go to a spot that walls had just closed off, a big battle could stutter for seconds at a time. It no longer does.

<details>
<summary>Explore this change</summary>

- The whole map was searched for a way to the spot, again and again, while the battle caught up with the new wall. Now
  the game looks round the spot itself first and sees at once that it's closed in.
- Soldiers and vehicles take the same routes as before.

</details>

#### Steadier battles with many vehicles

Vehicles that reached the battle together all looked for targets at the same instant, twice a second, and with a dozen or more of them the battle hitched each time. Now crews that arrive together each look in their own turn.

<details>
<summary>Explore this change</summary>

- Every crew still looks round twice a second, and at once when it arrives. Only the moment differs from one vehicle to
  the next.
- A soldier sent to a corner that new walls had cut off could also stall a big battle while a way was looked for all
  over the map. That is now seen at once.

</details>

## v2.8.0: Fire missions you aim like a real fire direction centre

*15 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.8.0)

### New

#### Fire missions you aim like a real fire direction centre

Mortars, howitzers, rocket trucks and the batteries behind the lines now fire by real firing tables: converge on a spot, open over an area or drag a line, set the rounds, see range, bearing, charge and time of flight as you aim, and hear the shot and the splash called.

<details>
<summary>Explore this change</summary>

- **Aim with the numbers in front of you:** aiming a fire mission shows each gun's reach, its line to the target,
  where every round is aimed and the ground most of them will fall in, with the range, bearing in mils, charge,
  elevation and time of flight beside the cursor. Out of range turns red before you click.
- **Choose the sheaf:** click to put every round on one spot, press F again to spread them over an area, or drag
  to lay them along a line: a trench, a treeline, a smoke screen. Shift+wheel sets how many rounds a mortar team,
  pit or howitzer fires. The 155s, mortars and rockets behind the lines take a dragged line too.
- **Realistic fall of shot:** shells fly high-angle on the charge a real crew would pick, so near targets take longer.
  Rounds scatter in an ellipse, longer in range than across, and the first mission on new ground can be off by
  a few metres; fire again on the same spot and the crew have corrected.
- **Volleys:** a battery's guns now fire together, so each volley lands at once instead of a steady patter.
- **Shot, over. Splash, over:** the radio calls the shot with its time of flight and the splash five seconds out,
  and every round in the air shows where it's coming down with a countdown.

</details>

#### Scorch marks in the browser

Playing in the browser, explosions and fires now leave burn marks on the ground when Scorch marks & craters is on in Settings.

<details>
<summary>Explore this change</summary>

- The browser version used to skip these marks. It now draws them, keeping fewer at once than the desktop game
  so that every one still shows.
- Scorch marks & craters is off on the browser's default graphics setting, so turn it on in Settings to see them.
- The ground keeps its bare earth and soil detail round every mark. Before, in the browser, the earth around a crater,
  a burning patch or a wreck's scorched ground lost them.

</details>

#### Torpedo boats, cruisers and battleships

Each side's navy now goes up to torpedo boats, guided-missile cruisers and battleships. Torpedoes run under the water and home on a ship's hull, cruisers shoot down aircraft and shells, and a battleship's nine-gun broadside flattens a beach. The AI builds and fights them too.

[Watch: Torpedo boats trade torpedoes off the beach while a battleship and a cruiser shell the shore.](https://web-production-5a4c1.up.railway.app/changelog/#v2.8.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.8.0/warships-and-torpedoes/warships-and-torpedoes.webm))

<details>
<summary>Explore this change</summary>

- **Torpedo Boat:** a fast attack craft with four torpedo tubes and a quick-firing gun. She fires a spread of two
  at a ship within about 360 m, aimed where the target is going, then heads home to the dock to reload.
- **Guided-Missile Cruiser:** a 5-inch gun fore and aft for ships and the shore, missiles against helicopters and
  jets, a Phalanx (Kashtan for CSAT) that shoots down incoming rockets and shells, and six torpedoes.
- **Battleship:** three turrets of three 16-inch guns. Her broadside lands nine heavy shells at once on the shore
  out to 380 m, and the turrets turn and lift their guns as they lay.
- **Torpedoes:** a torpedo drops from its tube, runs a couple of metres down with a trail of bubbles on the
  surface, and homes on the hull it hears. It hits anything in its way, a friend's ship too. One sinks a torpedo
  boat or a patrol ship, and three break a cruiser. Cruisers and battleships tow a noisemaker that can pull a
  torpedo off course.
- Warships rearm and repair alongside their own dock. Research them on the Sea branch: torpedo boats after the first
  gunboats, then cruisers, then battleships.
- **The AI navy** builds the biggest warship it can afford, gets a torpedo boat when it sees an enemy cruiser
  or battleship, and keeps its big ships off the coast to shell what its side can see ashore.

</details>

### Improved

#### XP has a daily limit

A player now earns at most 4,500 XP in any 24 hours, five hours of straight victories, so nobody can climb the ranks by leaving a script running. If you play less than that, every battle earns exactly what it did.

<details>
<summary>Explore this change</summary>

- **The end screen says so:** a battle that reaches the limit shows "(the day's limit)" beside its XP, and one past
  it says it earned nothing because of the limit, not because it was too short.
- **Room comes back as the day goes on:** the limit counts the last 24 hours, so XP from yesterday's battles stops
  counting against it one battle at a time.

</details>

#### Distant trees keep the shape of their leaves

Seen from far off, fir and broadleaf crowns, ferns, nettles and long grass no longer fill in into solid blobs: they stay as open as they look up close.

<details>
<summary>Explore this change</summary>

- Tree crowns, bushes and the woodland floor keep the gaps between their leaves as the camera pulls back, so a
  forest edge reads as trees rather than a green wall.
- Costs nothing while you play: the change is in how the leaf pictures are prepared, not in how they are drawn.

</details>

#### Real hands and rifles in first person

Dropped in as your commander, you now see your own camouflaged sleeves and gloved hands gripping a fully modelled, textured carbine (or a detailed AKM for the rebels) instead of blocks and a tan tube.

[Watch: Walking at the hip with the camouflaged sleeves and gloved hands on the M4, then aiming through the holographic sight's red ring and dot and firing a few rounds.](https://web-production-5a4c1.up.railway.app/changelog/#v2.8.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.8.0/first-person-rifle-and-arms/first-person.webm))

| Before | After |
| --- | --- |
| ![Before: The Coalition commander's blocky rifle and tan tube of an arm are now the textured M4 with its holographic sight, held in camouflaged sleeves and gloved hands.](changelog/v2.8.0/first-person-rifle-and-arms/coalition-before.jpg) | ![After: The Coalition commander's blocky rifle and tan tube of an arm are now the textured M4 with its holographic sight, held in camouflaged sleeves and gloved hands.](changelog/v2.8.0/first-person-rifle-and-arms/coalition-after.jpg) |

*The Coalition commander's blocky rifle and tan tube of an arm are now the textured M4 with its holographic sight, held in camouflaged sleeves and gloved hands.*

| Before | After |
| --- | --- |
| ![Before: The rebel commander now holds a modelled AKM with wooden furniture and a curved magazine in gloved hands instead of a blocky rifle and a plain green arm.](changelog/v2.8.0/first-person-rifle-and-arms/rebels-before.jpg) | ![After: The rebel commander now holds a modelled AKM with wooden furniture and a curved magazine in gloved hands instead of a blocky rifle and a plain green arm.](changelog/v2.8.0/first-person-rifle-and-arms/rebels-after.jpg) |

*The rebel commander now holds a modelled AKM with wooden furniture and a curved magazine in gloved hands instead of a blocky rifle and a plain green arm.*

<details>
<summary>Explore this change</summary>

- **Your own arms:** the sleeves, gloves and fingers are the same ones your soldiers wear, printed in your side's
  camouflage, wrapped round the pistol grip and the handguard.
- **The real carbine:** the Coalition commander carries the textured M4 the riflemen carry, with its holographic
  sight: aim and its red ring and dot light up in the window.
- **A proper AKM:** the rebels' commander holds a modelled AKM with its stamped receiver, laminated wood stock and
  handguards, gas tube, slant brake and curved magazine, and aims over its iron sights.
- **Held like a soldier holds it:** low at the hip with the receiver turned towards you, across the chest at a
  sprint, rolled to the side to change the magazine, and cheek to the stock when aimed.

</details>

#### Big battles run faster on the newer engine

The game now runs on Godot 4.8. In a 480-soldier battle the simulation takes about 7% less time each step in a firefight and 6% less when the armies wait, with every fight playing out exactly as before.

<details>
<summary>Explore this change</summary>

- **Firefights:** each simulation step took 35.3 ms and now takes 32.9 ms (480 soldiers and 20 vehicles fighting).
- **Waiting armies:** 17.1 ms a step before, 16.3 ms now.
- Battles and replays play out move for move as they did, and saved replays still play.

</details>

#### No stutter as grass fills in around you

Moving across open ground no longer costs a stutter each time a new stretch of grass, reeds and stones comes into view, most noticeably on Macs.

<details>
<summary>Explore this change</summary>

- Each patch of grass, reeds, bushes and stones is now handed to the graphics card in one go rather than a blade at a time, so a dozen patches appearing together no longer hold up a frame.

</details>

#### Grass and wires stop shimmering on High

High now smooths edges over several frames, as Ultra does, so grass, reeds, power lines and fences hold still while the camera moves instead of crawling. It costs about 1.3 ms a frame at 1080p on an RTX 3090.

[Watch: A slow pan along a country road on High: first with the old antialiasing, where the grass and the power lines crawl, then the new, where they hold still.](https://web-production-5a4c1.up.railway.app/changelog/#v2.8.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.8.0/high-temporal-aa/high-temporal-aa.webm))

<details>
<summary>Explore this change</summary>

- **High:** antialiasing now comes from FSR 2 at full resolution, as on Ultra and Cinematic. Thin grass blades,
  reeds, wires and fence rails no longer flicker and crawl as you pan.
- **Cost:** about 1.3 ms more of the graphics card's time a frame at 1080p on an RTX 3090 (around 105 frames a
  second became 90 in a full battle).
- **Saved settings:** a setup saved on High moves to the new antialiasing. A custom setup keeps whatever it chose,
  and SMAA and MSAA are still in the list. The browser version keeps its own.

</details>

#### Larger battle controls and a way back from deployment

Squad orders and objectives are easier to read, and you can cancel a solo deployment.

| Before | After |
| --- | --- |
| ![Before: At the same window size, the side, weather and opponent choices are larger, with more room between the map size and Deploy.](changelog/v2.8.0/readable-battle-controls/before.jpg) | ![After: At the same window size, the side, weather and opponent choices are larger, with more room between the map size and Deploy.](changelog/v2.8.0/readable-battle-controls/after.jpg) |

*At the same window size, the side, weather and opponent choices are larger, with more room between the map size and Deploy.*

<details>
<summary>Explore this change</summary>

- Command cards and objectives have darker backgrounds. Setup choices, buttons and tooltips are larger.
- The loading screen shows the current task and elapsed time. Choose Cancel or press Esc to go back to the menu.

</details>

#### Shaded corners keep their colour

The shade under ledges and awnings and along kerbs and walls is a little lighter and takes the colour of what is there, rather than going grey-black.

| Before | After |
| --- | --- |
| ![Before: The foot of a brick wall, its window recesses and the shade round the awning stay a little lighter and keep the brick's red.](changelog/v2.8.0/shade-keeps-its-colour/before.jpg) | ![After: The foot of a brick wall, its window recesses and the shade round the awning stay a little lighter and keep the brick's red.](changelog/v2.8.0/shade-keeps-its-colour/after.jpg) |

*The foot of a brick wall, its window recesses and the shade round the awning stay a little lighter and keep the brick's red.*

<details>
<summary>Explore this change</summary>

- On Medium graphics and up, where the game darkens creases and corners, it now allows for the light that would
  bounce around inside them, so brick stays red and paving keeps its tone in the shade. It's a subtle change,
  easiest to see on town streets close up.
- A small extra cost for the graphics card.

</details>

#### Shells that stun you, glow from inside and throw up what they land in

A shell bursting close to your commander on foot knocks his head, blurs and drains his sight and leaves his ears ringing. Bursts throw up the ground they land in, from black mud to white snow, and their dust glows from the fire inside it for a moment.

[Watch: Shells on snow, in rain and at night, before (left) and after (right): white and grey spray, dark wet earth, dust lit orange from inside. Then a close burst on foot blurs the commander's view until his head clears.](https://web-production-5a4c1.up.railway.app/changelog/#v2.8.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.8.0/shells-shake-you-up/shells-shake-you-up.webm))

<details>
<summary>Explore this change</summary>

- **Stunned by a near miss.** On foot, a shell or grenade going off close by knocks your view, blurs it and drains its
  colour (worst at the edges), muffles the battle as if through cotton and leaves a ringing in your ears that fades
  over a few seconds. The closer and heavier the burst, the worse. Turning off camera shake also turns off the blur.
- **What the ground is made of.** A burst in mud throws black, wet earth and leaves little dust hanging; dry ground
  throws pale dust and leaves much more of it; snow goes up white over a dark core of frozen earth; roads and rubble
  throw grey grit and masonry dust. Rain soaks the ground and makes it throw mud.
- **Lit from inside.** For the first moments a shell's dust glows orange from the fire inside it, most of all at night.
- **Earth that falls like earth.** Sheets of earth no longer twist into dark, turning stars at the top of their climb, and
  under a heavy barrage the columns no longer blink out while they still stand.
- **No more spinning dark stars.** Earth thrown up by a shell no longer folds at the top of its climb into dark
  shapes that turn in the air; a column ends in a ragged crown, and under a heavy barrage whole columns no longer
  vanish in mid-air.

</details>

### Fixed

#### No more dark band along the horizon on foot

Looking through your commander's eyes or from a vehicle's seat, the ground beyond what your men can see is no longer shaded, so the far fields and treeline sit in the light like the rest of the view. The map's view still shades it.

| Before | After |
| --- | --- |
| ![Before: Through the commander's eyes: the dark stripe across the far fields and treeline is gone.](changelog/v2.8.0/clear-horizon-on-foot/on-foot-before.jpg) | ![After: Through the commander's eyes: the dark stripe across the far fields and treeline is gone.](changelog/v2.8.0/clear-horizon-on-foot/on-foot-after.jpg) |

*Through the commander's eyes: the dark stripe across the far fields and treeline is gone.*

<details>
<summary>Explore this change</summary>

- **On foot and in a seat:** the fog of war's darker shading of ground out of sight fades away as you take over
  your commander or a vehicle, and comes back as you return to the map.
- **From above, nothing changes:** the map's view and the minimap still shade what your side can't see.

</details>

#### Smoother first orders and a supply road ready at deployment

The game prepares graphics for your selected anti-aliasing level before the first orders and checks the supply road to your starting base before you take command.

![The supply road outside the Coalition base on Black Crossing is already laid in the opening second.](changelog/v2.8.0/clearer-deployment/after.jpg)

<details>
<summary>Explore this change</summary>

Macs keep their lighting, fog and reflections.

</details>

#### Trees reflect whole in rivers and stay full far off

Trees along a river are mirrored as whole crowns instead of loose dark flakes, and fir trees on far hillsides keep their needles instead of breaking up into specks.

| Before | After |
| --- | --- |
| ![Before: Part of a wide view of the valley, enlarged: the firs on the far slopes have their crowns back, and the trees show whole in the river.](changelog/v2.8.0/far-trees-and-reflections/before.jpg) | ![After: Part of a wide view of the valley, enlarged: the firs on the far slopes have their crowns back, and the trees show whole in the river.](changelog/v2.8.0/far-trees-and-reflections/after.jpg) |

*Part of a wide view of the valley, enlarged: the firs on the far slopes have their crowns back, and the trees show whole in the river.*

<details>
<summary>Explore this change</summary>

- Reflections of trees hold together however far up the river you look.
- Firs fill in gently with distance. Close up they look just as they did, and broadleaf trees, ferns and grass
  haven't changed.

</details>

#### First Command can start from its welcome card

Begin works before opening Missions, and a rejected start leaves the welcome card available to retry.

<details>
<summary>Explore this change</summary>

Begin no longer depends on having opened the Missions panel first. The offer is remembered after its start request is accepted, or when you choose Skip. Browsing another menu panel does not dismiss it permanently. Repeated activation while a request is pending does not start another request.

</details>

#### No freeze the first time reeds or lily pads come into view

The first reeds, lily pads, driftwood or woodland floor to appear in a battle could freeze the game for a quarter of a second while the graphics card got ready to draw them. That now happens while the battle loads.

<details>
<summary>Explore this change</summary>

- Every kind of ground cover is drawn once, a speck's size, behind the loading screen, so nothing is left to prepare when it first appears in play.

</details>

#### Fewer stutters as fences, lamps and benches appear on a Mac

Street furniture with round parts (posts, poles, lamps, bollards, rings) no longer makes the game wait for the graphics card while it is built, which on a Mac cost up to a frame for each new shape.

<details>
<summary>Explore this change</summary>

- Rounded parts are now worked out by the game itself instead of being asked of the graphics card, so a new fence or garden coming into view no longer holds up the frame. In a minute of battle the game waited on the card 3 times instead of 85.

</details>

## v2.7.0: Attack helicopters see the battlefield through their helmet sight and radar

*11 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.7.0)

### New

#### Attack helicopters see the battlefield through their helmet sight and radar

Fly or gun an attack helicopter and every friendly and enemy unit your side knows of is marked on your helmet display as you look around, enemies ranked and numbered for the gun. The heavy gunships carry a fire-control radar that finds enemy vehicles ahead and shows them to your whole side.

[Watch: From the pilot's seat and then through the gunner's sight: enemies in diamonds, numbered for the gun, friends in circles, the radar page bottom right.](https://web-production-5a4c1.up.railway.app/changelog/#v2.7.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.7.0/attack-helicopter-targeting/attack-helicopter-targeting.webm))

<details>
<summary>Explore this change</summary>

- **Friends and enemies on the glass:** as you look round from the seat or lay the gun through the sight, each unit
  your side knows of is marked where it stands: a diamond round an enemy, a circle round a friend, and inside it
  what it is (tank, wheeled vehicle, air defence, helicopter, drone, boat or infantry squad).
- **Next to shoot:** enemies are numbered in the order a gunship's fire-control computer would take them, air
  defence first, then other helicopters, then armour, and the first is boxed. Put the sight near one to read
  what it is and how far off it is.
- **Don't shoot your own:** a friend in your sight inside gun range flashes FRIENDLY.
- **Where to look:** a box at the foot of the glass shows where you're looking against the nose and where the enemy
  is; dots round the reticle light up on the side to turn to when your next target is out of view.
- **Fire-control radar:** the Attack Helicopter, Blackfoot, Kajman and Hellcat carry a mast radar. In the air it
  finds enemy vehicles in a wide sector ahead of the nose, and aircraft all round, even ones nobody else can see,
  and passes them to the rest of your side. Its page sits bottom right, the scan bar sweeping across it.

</details>

#### US Army and Russian Army vehicles

Nine modern vehicles join the factories: the Coalition gets the Stryker, the Stryker Dragoon, the JLTV and the M1A2 SEPv3 Abrams, and the Rebels' Russian backers bring the Tigr, the BTR-82A, the BMP-3, the T-72B3 and the T-90M.

[Watch: The US column (M1A2 SEPv3, Stryker Dragoon, Stryker, JLTV) and the Russian column (T-90M, T-72B3, BMP-3, BTR-82A, Tigr) meet head on in the modern_armour scenario.](https://web-production-5a4c1.up.railway.app/changelog/#v2.7.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.7.0/us-and-russian-army-vehicles/us-and-russian-armour-clash.webm))

<details>
<summary>Explore this change</summary>

- **US Army (Coalition):** the JLTV, a light armoured truck with a remote .50, from the start; the eight-wheeled
  Stryker carrying a rifle squad, and the Stryker Dragoon with its 30 mm turret, with Mechanised Infantry; the
  M1A2 SEPv3 Abrams, with an active protection system that knocks down incoming rockets and missiles, with Urban
  Armour Packages.
- **Russian Army (Rebels):** the Tigr armoured car with a heavy machine gun, from the start; the BTR-82A with its
  30 mm cannon and the amphibious BMP-3, with a 100 mm launcher for guided missiles as well as its cannon, with
  Foreign Advisers; the T-72B3 with Armour Shipments; the T-90M, with its slat cages and Relikt armour, with
  Expeditionary Corps.
- Russian vehicles wear plain Russian green with white tactical numbers, no national markings.
- The AI builds them like any other vehicle once they are researched.
- Tank and Bradley tracks now have lighter versions for the distance, so a column of tanks costs less to draw.
- A new `modern_armour` scenario puts the two armies' columns head to head.

</details>

### Improved

#### Smoother battles on Mac, with grass back on High

Retina Macs now draw the battle at half scale and sharpen it back up with Apple's own upscaler, for a far higher frame rate at full screen. Grass shows again on High on a Mac.

<details>
<summary>Explore this change</summary>

- **Retina screens:** a Mac doubles every point on screen, so the game was filling four times the pixels a PC fills
  for the same size of window. Picking a preset on a Retina Mac now starts the render scale at 50%, upscaled to
  the screen. On a MacBook Pro (M4 Pro) at full screen, High at full scale ran about 10 frames a second; Medium at half scale
  runs about 27. You
  can still raise Render scale yourself.
- **Apple MetalFX:** on a Mac the Upscaler setting offers Apple MetalFX in place of AMD FSR 1. It looks a little
  crisper at the same speed.
- **Grass on High:** the grass failed to draw on a Mac at High and above, leaving pale, flat blades. It's back.

</details>

#### Fewer stutters as towns come into view and get shelled

Houses, roofs and street furniture are now built a little each frame instead of all at once, so panning over a town or shelling one no longer makes the game stutter.

<details>
<summary>Explore this change</summary>

- Roofs and house walls coming into view used to cost a stutter each; they're now built over a few frames and appear when they're whole.
- Lamps, fences and benches knocked down by shells no longer make the whole street corner rebuild in one go: the street is rebuilt out of sight and swaps in, and the fallen pieces topple as it does.
- Street lamps no longer cause a stutter each as a town comes into view.
- Fixed a rare crash while scenery was being put together during a battle.
- The performance readout no longer makes the game wait for the graphics card twice a second (a small stutter each time, even with the readout hidden).
- The minimap no longer freezes the game for a quarter of a second as a battle begins: its map is now painted in the background.
- A small stutter about once a second when playing on your own, from the game checking in with its simulation, is gone.
- Street corners and fences being put up in the distance no longer cost a stutter each: they are now built a little at a time, in the background.
- Tractors and vans coming into view no longer cause a stutter each, worst on Macs: their cab glass is now put together without waiting on the graphics card.
- Hovering the cursor over a sandbag wall going up no longer makes the game stutter, most noticeably on Macs.
- The first barricade, tank trap or bunker put up in a battle no longer costs a stutter as it appears.
- Tank wrecks with their turrets blown off no longer each cost a stutter as they come into view.
- Barricades, sandbag walls, HESCO, tank traps and wire going up now appear over a few frames instead of costing a stutter each.

</details>

#### The ground costs the graphics card less

Ground far from the camera is now drawn on a coarser mesh, blending smoothly from fine to coarse so nothing pops. On an RTX 3090 at 1440p High, the far ground's fine mesh was costing about 3 ms of a 17 ms frame. Wheels and distant vehicles also cast cheaper shadows.

<details>
<summary>Explore this change</summary>

- **Ground mesh:** the battlefield was drawn on a half-metre mesh out to 170 m. Far away, each of its triangles is
  a pixel or two tall, and the graphics card shades whole 2x2 blocks of pixels for every one. The ground now uses
  0.5, 1, 2 and 4 m meshes by distance, and the finer mesh's points slide onto the coarser one over a band, so
  the ground never jumps or cracks where one meets the next. Craters keep their full detail close up.
- **Shadows:** each wheel casts a simple drum's shadow instead of its full model, and distant vehicles cast a
  cheaper shadow of their far-off model.

</details>

#### The loading screen keeps moving

Parts of a battle's loading that used to freeze the loading screen for a second or more now happen in the background, so it keeps animating while the battlefield is prepared.

<details>
<summary>Explore this change</summary>

- The light and shade across the mountains is worked out in the background now. It used to freeze the loading
  screen for about a second and a half in every battle, and the game for a moment when the weather was changed.
- The pattern of mud and grass across the battlefield is made in the background as the loading screen comes up,
  instead of freezing it for about a second.
- The soldiers' models, read in while the menu is up, are kept until the battle has loaded instead of being read
  from disk a second time partway through the loading screen.
- Joining a battle, the sky, the ground, the camera and the interface are set up a piece at a time, so the
  loading screen keeps moving instead of stopping for two seconds and more as the battle begins to load.
- The battle's smoke, fire and crater textures and the distant woods are prepared while the menu is up, instead of
  holding up the loading screen.
- The soldiers' animations are fitted to them a few at a time behind the loading screen, instead of in one go
  that froze it for almost half a second.
- The battlefield's old trenches are traced in the background as the battle loads, and so is every trench dug
  during the battle, which used to stop the game for a moment each time.
- The battle's graphics get ready behind the loading screen as the last of it loads, so the moment it lifts no
  longer stalls while they are prepared.
- The minimap is drawn behind the loading screen, so it is whole the moment the battle appears instead of being
  painted in over its first second.
- The last of the ground (the river banks, the roads and the water) is laid over three frames of the loading
  screen instead of one.
- The country round the battlefield is laid out a slice a frame as a battle loads, and the air over the rivers is
  worked out in a frame of its own.
- The big buildings (depots, churches, factories) are put up a slice at a time behind the loading screen, so a
  militia depot no longer freezes it for most of a second.

</details>

#### Shells that hit hard: earth columns, hanging dust, a deeper bang

A shell bursting in the ground now throws up a tall column of dark earth that rains back down, leaves dust hanging over the field for half a minute, and lands with a deep thump you feel, a patter of falling dirt and a jolt to the view.

[Watch: A mortar bomb, a heavy shell and a grenade on open ground, before (left) and after (right): dark columns of earth climb and rain back down, and dust hangs where they landed.](https://web-production-5a4c1.up.railway.app/changelog/#v2.7.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.7.0/shells-that-hit-hard/shells-before-after.webm))

<details>
<summary>Explore this change</summary>

- **Earth columns.** Mortar bombs throw earth six or seven metres up, field-gun shells ten, heavy shells and bombs
  fifteen: a dark fountain whose sheets peel off as it climbs and lean off on the wind, then fall back as a curtain
  of dirt and a rain of grit and clods. No two shells throw quite the same shape.
- **Dust that hangs.** The finest dust stays in the air over each crater and drifts off downwind, thinning over
  twenty to thirty seconds, so a barrage leaves the field under a brown haze.
- **A deeper bang.** Under the crack of a shell is a low thump you feel more than hear. Close by, the earth it threw
  can be heard pattering down after it; further off, the roll of it comes back off the hills. A heavy burst close
  to you drowns out the wind and birds for a moment.
- **A knock to the view.** A heavy burst close to where you're looking knocks the view down and away from it, once,
  before the shake.

</details>

#### Updates download only what changed

The game used to download itself all over again for every update, about 350 MB each time. Now it fetches only the parts that changed, usually around 10 MB from one day's release to the next.

<details>
<summary>Explore this change</summary>

- An update keeps everything your copy already has and downloads just the new parts, so it's ready in seconds on
  most connections instead of minutes.
- It works across several releases at once: skip a week and you still fetch only what's different.
- This update itself still arrives as a full download, since the release you have now wasn't published in
  parts. Every one after that is small.
- If anything about a small update doesn't check out, the game quietly falls back to the full download, as before.

</details>

#### No stutter as works, fences and street furniture appear

Barricades going up, and the fences, railings, tarps and playgrounds that fill in as you move through a town, no longer cost a stutter, most noticeably on Macs.

<details>
<summary>Explore this change</summary>

- A barricade or other large work finishing used to hold up a frame while its model was handed to the graphics card; that now happens while the game carries on.
- Street furniture filling in as you move (fences, railings, tarps, playground floors) could hold up a frame for 45-60 ms on a MacBook; those pieces are now built a little at a time.
- A new shape used for the first time in a battle no longer stops the game while the graphics card hands its corners back.

</details>

### Fixed

#### A password-protected hosted battle keeps strangers out from the start

For a moment after a password-protected battle was hosted, someone could slip in without the password. The password now holds from the moment the battle opens.

<details>
<summary>Explore this change</summary>

- **No gap at the door:** a hosted battle runs in a process of its own behind your game, and it used to learn your
  password only once your game had joined it. Anyone who came in during those first moments got in without one.
  Your game now brings the password with it, and anyone who arrives before it waits and is then asked for it.

</details>

#### Join a friend's battle on the same home network

Joining an online battle hosted by someone behind the same router no longer fails when the host's computer has a firewall. Your orders also reach the host a frame sooner.

<details>
<summary>Explore this change</summary>

- **Same network:** when you join a listed battle from the same home network as its host, you connect straight to
  the host's computer. A firewall on that computer (Windows asks about one the first time) could turn you away
  with "Couldn't join". The host's game now opens the way for you first, as it already did for players elsewhere.
- **Snappier orders online:** what you do in a frame (an order, a ping on the map) leaves for the host as the frame
  ends, instead of waiting for the next one. At 30 frames a second that's up to 33 ms sooner.

</details>

## v2.6.0: Holdout: play as the Rebels, five difficulty levels and perk trees

*10 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.6.0)

### New

#### Holdout: play as the Rebels, five difficulty levels and perk trees

Holdout can now be played from either side, at one of five levels from Recruit to Nightmare, and every run earns command points to spend on three perk trees per side. Waves now arrive with a siren and a title card, the next wave is scouted during the break, and named enemies get a health bar.

![Playing as the Rebels on Veteran: the next wave scouted at the top, and four offers to pick from (one perk adds the fourth, another the redraw).](changelog/v2.6.0/holdout-sides-levels-perks/rebels-break.jpg)

<details>
<summary>Explore this change</summary>

- **Play as the Rebels:** hold the Redoubt and three outposts against the Coalition's rifle squads, Humvees, IFVs
  and tanks. Every third wave is led by Reaper, Juggernaut, Hydra or Steel Rain. You bring fighter cells, RPG and
  PKM teams, drones, technicals and old tanks, with the Rebels' own reinforcement offers and fire support. Pick the
  side under the Holdout briefing.
- **Five levels:** Recruit, Regular, Veteran, Elite and Nightmare change the size of the waves, your starting supply,
  how much each wave pays and how tough the named enemies are. In co-op the waves grow with every extra player.
- **Perk trees:** each run earns command points for the side you played: for every wave held, every named enemy
  destroyed and a win, more on the harder levels. Spend them from the menu on three branches of four perks a side
  (Logistics, Fortification, Command), such as more starting supply, wire and mines at the outposts, heavy machine
  guns, a fourth offer, a redraw of the offers each break, or artillery on call from the start. A reset gives every
  point back.
- **Waves feel like waves:** a siren and a title card announce each one with its lanes and its leader. During the
  break you see which lanes the next wave will come down, how many groups are on foot, how many vehicles and who
  leads it. A named enemy's health shows at the top of the screen.
- **End of a run:** the report shows the waves held, the named enemies destroyed, the level and the points earned.
  An endless run now ends with "Run over" instead of "Mission failed".

</details>

#### Holdout: a wave defence mode

A new mission: hold an HQ and three outposts against twelve ever-bigger waves coming down a valley's lanes, picking reinforcements between waves. Holdout: Endless has no last wave.

[Watch: The offers are dealt in over the field with the clock to the next wave and what it brings; then the countdown runs out, the siren sounds and wave 1 comes down the east lane.](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/holdout-wave-defence/holdout-wave.webm))

<details>
<summary>Explore this change</summary>

- **Twelve waves, three lanes:** the Rebels come down a valley towards FOB Bastion, more of them each time, with
  technicals, BTRs and tanks joining as the waves go on. Every third wave is led by a named, much tougher vehicle.
- **Outposts:** one on each lane, with a manned gun nest and a lookout tower. While you hold it, an outpost guns
  its lane, patches up your men and pays at every wave's end. Lose one and take it back; lose the HQ and the run is over.
- **No ground to capture:** supply comes for every wave held, every enemy taken down and every supply drop you bring
  in. Spend it on squads from the Barracks, wire, mines, sandbags, gun nests and fire support.
- **Pick one of three** before the first wave and after each one: more men, better kit or a new kind of fire
  support on call. The offers are dealt in across the screen with the clock to the next wave and what's coming
  in it; **Later** puts them away to see the field. Or press **Next wave now** to skip the break.
- **Spend your supply** on squads at the Barracks beside the HQ (**Train at the Barracks** takes you there) and on
  wire, mines and gun nests from your engineers.
- **Battlefield events:** shelling, smoke screens, drone teams, flanking parties, strafing runs and paratroopers.
- **Co-op:** host it for friends from the Missions menu; you share the force and the supply, and anyone can pick.
- **Holdout: Endless** keeps going, bosses coming round again tougher, until Bastion falls.

</details>

#### Tactical nuclear strike

Research your side's special weapons step and you can call a low-yield nuclear strike: ten seconds' warning for everyone, a fireball that nothing in the open survives, and ground that stays poisoned for minutes after.

[Watch: A tactical nuclear strike on a hamlet: the flash and the shock wave from the edge of it, the mushroom cloud from further back, then down over the flattened, glowing ground as the fallout comes down.](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/tactical-nuclear-strike/nuke.webm))

<details>
<summary>Explore this change</summary>

- **How to get it:** the last step of the land branch on the doctrine tree. That's *Nuclear Release* for the Coalition and *CSAT Special Weapons* for the Rebels. It costs 600 supply, takes two minutes, and needs Armoured Warfare or Armour Shipments first. After that the strike is on your fires list for 900 supply, once every fifteen minutes.
- **The warning:** a missile is launched from far behind the lines. Both sides hear about it at once, and a red ring with a countdown marks the target on the map and on the ground. Squads inside the ring drop what they're doing and run for it, whoever's they are.
- **The burst:** inside 30 m nothing in the open lives, and every vehicle and building goes. Out to 75 m men are thrown down or killed (a trench or a wall between them and the flash saves some), light vehicles are wrecked, armour is battered, and nothing is left standing: houses are swept away to heaps of rubble and cars to burnt-out wrecks. Everyone within 170 m is shaken. HQs, town dumps and bridges are badly battered but never destroyed.
- **The fallout:** 85 m round ground zero stays poisoned for two and a half minutes. Anyone standing on it sickens, worst at the centre and in the first minute. Squads won't stay on it, and routes go round it.
- **The look and sound:** a flash that whites out the screen with a violet glow in the air round the fireball, the shock wave kicking up a ring of dust as it races out over the ground and throwing cars, flattening houses and blowing trees down, a fireball rising and cooling into a mushroom cloud under a thin veil of ice, a ragged collar of cloud round its stem, a grey curtain of fallout trailing downwind out of the cap, a brown pall that hangs over the whole field and drains the colour from it, grass burnt off round ground zero and scorched far beyond, and a long rolling boom with the ground shaking as the sound arrives.
- **Radiation you can see and hear:** the fallout coming down and the poisoned ground it settles on glow a sickly green, hottest at the middle and fading as the minutes pass; while you look at it the edges of the screen tinge green, and a Geiger counter ticks faster the hotter it is.
- The AI commander can use it too, but only on a big concentration of the enemy with none of its own troops nearby.

</details>

#### Towers to climb and fight from

Men can climb the church tower, a new town clock tower, the water tower, a new radar mast and ladders onto flat roofs, and see and shoot from up there over the hedges and walls that hide the ground.

[Watch: A squad goes in at the clock tower's door, up the stairs inside (outlined through the stone) and out onto the gallery](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/towers-to-fight-from/climbing-the-clock-tower.webm))

<details>
<summary>Explore this change</summary>

- **Where:** the roof of the parish church's tower, behind its battlements; the gallery of the clock tower that now
  stands on many town squares; the catwalk round the water tower; the deck of a radar mast on the highest open
  ground out of town; and the flat roofs of about half the flat-roofed houses, by a steel ladder up the back wall.
- **Four men each**, one facing out over each side, behind the parapet. Whichever side gets there first holds it:
  the other side can't climb up while they're there.
- **Higher sees further:** a man up there sees over hedges, walls and roofs, and further the higher he is (about
  115 m from the clock tower, against 56 m on the ground).
- **Getting up and down takes time:** up the stairs inside the stone or up the ladder in plain view, and down the
  same way when you send the men somewhere else. Bring the tower down and they come down with it, hurt.
- **Orders:** right-click a tower with a squad selected to send men up it, the machine gunner first. AI squads
  holding quiet ground beside a tower put a lookout up it of their own accord.
- A house's roof stays drawn while a lookout is up on it, even with men inside below.
- **On foot:** walk your commander to the foot of a tower and press the use key to climb it, and again to come down.
- The radar mast's deck and the water tower's catwalk have the riveted lattice railing of an old radio mast.

</details>

#### Programs can command a side through a bot API

A battle started with --bot-api opens a local socket where a program of your own can see its side's battle and give orders, as a commander would, while the battle runs at its normal pace.

<details>
<summary>Explore this change</summary>

- Start a battle with `--aivai --bot-api=0 --bot-sides=0` and a program on the same computer can command the Coalition: it sees what that side sees, through the fog of war, and gives the orders a commander gives.
- Nothing waits for the program. The battle runs at its own pace, so a program that is slow to decide loses that time, just as a player does.
- Orders come at a commander's pace: a burst of 40, then 10 a second.
- The weekly AI benchmark plays its entries through it. docs/AI_BENCHMARK.md has the details.
- Every battle a program plays can be kept as its orders (`--record-orders=FILE`): a few KB, from which the game plays the whole battle again exactly. Open one from **Replays** in the menu to watch it.

</details>

#### Engineers cut the charges off an enemy bridge

Rush engineers onto a bridge the enemy has rigged and they find the charges under the deck and cut them away, so you can take the crossing before it's blown.

<details>
<summary>Explore this change</summary>

- Any of your engineers who spends about four seconds on an enemy-rigged bridge finds the charges and cuts them away. You don't need to give an order, so sending them over at the head of the column is enough.
- It works on charges still being laid, and on a burning fuse if they get there in time.
- Other soldiers cross without finding anything.
- You're told when your engineers have made a bridge safe. The enemy is told when its charges have been cut, and it can't fire them after that.

</details>

#### Frontline Labs: AI models compete on the website

A new Labs page on the website reports the AI benchmark: programs that language models write command real Frontline battles against each other and the game's own AI, rated every week.

![The Labs page: the round at a glance, every series a line between two entrants, lit from the winner's end](changelog/v2.6.0/frontline-labs/report.jpg)

<details>
<summary>Explore this change</summary>

- **Labs** is in the website's header. It shows the latest round: who leads, every entrant's rating with the range it most likely lies in, every pairing game by game, the full standings and how the benchmark is run.
- The round opens as a ring of entrants with every series drawn between them and each battle running along it as a signal; the figures animate in as you scroll.
- Whether a lead is clear or still within the margin is worked out from the results, not just stated.
- The first published round is a pilot between the game's own AI and the baseline bots. Model entries join in later rounds.

</details>

#### Mark targets in first and third person

On foot or at a vehicle's controls, one key marks what you're looking at for your whole side, and everyone's marks stand over the ground in front of you. In first person you no longer see a copy of your own soldier around the camera.

| Before | After |
| --- | --- |
| ![Before: Looking down in first person: the stand-in figure of your own soldier round the camera is gone, leaving your hands and rifle.](changelog/v2.6.0/mark-from-your-own-eyes/feet-before.jpg) | ![After: Looking down in first person: the stand-in figure of your own soldier round the camera is gone, leaving your hands and rifle.](changelog/v2.6.0/mark-from-your-own-eyes/feet-after.jpg) |

*Looking down in first person: the stand-in figure of your own soldier round the camera is gone, leaving your hands and rifle.*

<details>
<summary>Explore this change</summary>

- **Middle mouse (or T) on foot, T in a vehicle** marks whatever is under the middle of the screen: an enemy
  you can see becomes "enemy spotted" and the mark follows him while he's in sight; one of your own units is
  "watch this"; anything else is "look here", on the ground where your line of sight meets it.
- The marks are the same pings as Alt + click on the map: your side sees them there, and an AI ally answers
  them as it does there.
- While you're in first person, third person or a vehicle, every mark on your side stands over the ground on
  your screen with who placed it, what it says and how far away it is. One out of view waits at the edge of
  the screen, pointing the way to turn.
- **Fixed:** in first person, a stand-in figure of your own soldier was drawn round the camera when looking
  level or up. Now only your hands and rifle are there.

</details>

#### Medics who show mercy

Once the shooting stops, a medic with a heart may go over and patch up a wounded enemy, who then holds his fire.

<details>
<summary>Explore this change</summary>

- A medic with a heart in him, once it's quiet, walks over to a wounded man of the other side nearby and patches
  him up ("Easy, easy. I'm a medic."). The man stops bleeding out and holds his fire, and sometimes thanks him.
  A medic does it once a battle at most, and a cold one walks past.
- A small red cross shows over the medic's head while he works, like the other marks for what a man feels.

</details>

#### Ping, a lag warning and a notice when the host stops answering

Turn on Ping in Settings to see your round trip to the host beside the frame rate. A lag warning now says when and why the battle lags, and a notice tells you when the host has stopped responding and when it's back.

![Ping beside the frame rate at the top right: LOCAL in a solo battle, whose simulation runs on your computer](changelog/v2.6.0/ping-lag-and-not-responding/ping.jpg)

<details>
<summary>Explore this change</summary>

- **Ping** (Settings > Display) shows your round trip to the host in milliseconds, with four signal bars, beside the frame rate. In a solo battle it reads LOCAL (the battle's simulation runs on your computer), and HOST when you host.
- **LAG** comes up on the same line whenever the battle lags, whatever the settings, and says why: the host can't keep up, updates are arriving far apart, packets are being lost, or the round trip is slow or jumping about.
- **Host not responding** appears across the top of the screen when nothing has come from the host for 3 seconds, with how long it's been, and **Connection restored** when it answers again. A solo battle's own simulation is watched the same way.

</details>

#### An adviser for Play vs AI

New to Frontline? In Play vs AI an adviser now points you at the nearest towns to take and the next thing to build, and says a quiet word when supply piles up, squads stand idle or a FOB comes under attack.

[Watch: The adviser suggests two villages to take, lettered A and B on the ground and the minimap, and a barracks to build, then says a quiet word when supply sits unspent. With the pointer over the panel, Don't show again appears beside the × that closes it.](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/play-vs-ai-adviser/adviser.webm))

<details>
<summary>Explore this change</summary>

- The adviser suggests up to two towns to take, nearest first, lettered and marked on the ground and the minimap
  like a mission's objectives. A town you take is ticked off and the next one takes its place.
- Under the towns, one thing to build up at a time: a barracks, a rifle squad from it, a factory, a research post.
  Each is ticked off once it's done, and one you'd done already is skipped.
- Now and then it speaks up under them: supply sitting unspent for a minute and a half, squads of yours idle for
  two minutes, a FOB under attack (with the key that jumps there). Keys are named as you have them bound.
- It waits a long while before saying anything again, says each thing only a few times a battle, and stops
  suggesting once you hold four towns.
- It's on for new players. The × on the panel closes it for the battle; hover over the panel and **Don't show
  again** turns it off for good (**Settings → Interface → Adviser** brings it back).
- Missions, the First Command tutorial and AI battles don't have it.

</details>

#### Armour can raze a FOB, and the enemy HQ can be taken

A wrecked FOB that keeps being shelled is razed to the ground and lost, so tanks alone can finish a base. A side's HQ can now be overrun, and taking it wins the battle.

<details>
<summary>Explore this change</summary>

- **Razing:** a FOB knocked out by fire used to stand as a ruin until infantry walked in. Keep shelling the ruin
  (about half a dozen tank rounds) and it comes down for good: its dump is lost, and a side with no FOBs left has
  lost the battle. Engineers who start repairing a wrecked FOB clear the rubble back before the walls go up again.
- **Taking the HQ:** men in the enemy HQ's yard, with none of its side left there, take it in about half a minute
  for a full squad (a minute for a pair). That wins the battle outright, however many FOBs they still hold. A single
  defender in the yard stops the clock.
- Tanks and IFVs no longer waste rounds on an HQ, which can't be shot down, only overrun.
- The AI defends its HQ like a FOB, and goes for yours when it's as near as any of your bases.

</details>

#### Every battle is kept as a replay

Every battle you play is saved as a replay of a few kilobytes: its set-up and what the players did. Replays in the menu plays it again, exactly as it happened, with a timeline, speeds up to 16x and either side's view.

<details>
<summary>Explore this change</summary>

- Every battle you play, alone or with others, is saved when it's over. Players in someone else's battle get it from the host at the end.
- A replay is the battle's set-up and every order, ping and hand on the controls, so a whole battle takes kilobytes, not hundreds of megabytes. Watching it plays the battle again from those, and it comes out exactly as it was fought.
- Every replay checks itself: every 2 seconds of battle it holds a fingerprint of where every soldier and vehicle was, and playback compares against each one. The replay says it matches the battle as played, or the moment it stopped matching.
- **Replays** in the menu lists every kept battle, newest first: what it was, who played, how long it went on. **Open file** watches a replay someone sent you.
- The battle plays again in the background while you watch, faster than real time. Pause it, play it at up to 16x, follow the director's camera or look around, see either side's view or both, and jump to any point it has reached. The bar under the timeline shows how far that is.
- A replay you've watched opens at once the next time.
- A replay plays back in the version of Frontline it was played in. One from another version says which, with a link to that release.
- The Mac game now has the native simulation library that Windows and Linux already had, so a Mac's battles play back exactly too. Browser battles still play back only in the browser.

</details>

#### Replays go online for anyone to watch

Signed in, every battle you play goes online as a replay, in the background, and the menu's Replays has an Online list of everyone's battles to watch. Your battles' pages on the website have Watch in the game and Download replay.

<details>
<summary>Explore this change</summary>

- Nothing waits on it: a battle goes up a little after it ends, and battles kept before you signed in go up the next time you are. Each battle goes once, a few tens of kilobytes.
- Everyone in a battle has the same replay, so a battle is kept online once however many players put it up.
- **Replays > Online** lists the battles your version of the game can play, newest first. Pick one to fetch it and watch it. It is kept with your own replays afterwards.
- A battle played on another kind of computer (Windows, Linux or Mac) says so in the list. Until every computer works the battle's sums out alike, such a replay can drift as it plays, and the replay tells you if it does.

</details>

#### Squads earn veterancy

Squads now gain experience from kills, knocked-out vehicles and firefights they come through, and rank up to Blooded, Veteran and Elite, each rank making them a little steadier and sharper.

<details>
<summary>Explore this change</summary>

- **Earned in the fight:** every enemy a squad's men put down, every vehicle they knock out and every firefight
  the squad comes through counts towards its next rank.
- **Three ranks:** Blooded, Veteran and Elite. Each one: its men shoot a little straighter, take more fire before
  they're pinned, and the squad's morale sits higher and drains slower.
- **See it:** gold chevrons over each of your squads on the map, one a rank, and on the squad's card and in the
  order of battle, with a thin bar on the card showing how close the next rank is. You're told when one of your squads ranks up, and its leader has something to say about it.
- **Keep them alive:** the rank belongs to the squad, so a veteran squad is worth pulling back before it's spent.

</details>

#### Engineers pave fords with stone

Engineers can tip quarry stone into a river's ford and grade it into a firm bed. Vehicles then cross at nearly road speed instead of wading at half pace, and no shell or charge can take the ford away.

<details>
<summary>Explore this change</summary>

- **Stone Ford** is on the engineers' build menu (90 supply). Click on or near one of the river's natural fords, within reach of one of your FOBs, and it lies square across the stream with an apron up each bank.
- A humvee that took 4.5 seconds to wade the river at the ford crosses the paved ford in 2.5. Men still wade, a little quicker on the firm bottom.
- Once it's laid the ford belongs to nobody: either side can use it, and it can't be destroyed. It's a slower, surer crossing than a field bridge, which can be blown.
- Hover over it to see "Stone ford".

</details>

### Improved

#### Hosted battles run as smoothly as solo ones

When you host a battle (Host Multiplayer or Find Match), its simulation now runs in a background process of its own, as a single-player battle's does, instead of in the window you're playing in. In a big battle that is the difference between a few frames a second and a smooth picture.

<details>
<summary>Explore this change</summary>

- **Why:** the host's game used to run the whole battle and draw it as well, on one processor core. In a big battle, the
  battle's simulation alone took more than half of every second, and the host's frame rate fell to single figures.
- **Now:** the battle runs in the background, beside your game, as a solo battle always has. Your game keeps the port
  players join on and passes their traffic through, so routers, invites, passwords, the server browser and joining
  mid-battle all work as before.
- You still run the lobby: its settings, the password, removing players and starting the battle are all yours.
- Alone in a battle you host, you can pause it and change its speed, as in a solo battle.

</details>

#### Shelled ground looks shelled

Shell bursts no longer leave neat separate craters on green grass. Each one throws its earth and soot over the ground round it, and they add up: after a barrage the field is torn up, raw earth with the holes running together.

[Watch: A minute's barrage at four times speed: the ground darkens and tears up as the shells walk across the field, and napalm burns the flank](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/shelled-ground/shelling-barrage.webm))

| Before | After |
| --- | --- |
| ![Before: The same minute's barrage of 220 shells: separate craters on green grass before, one torn-up field of earth after](changelog/v2.6.0/shelled-ground/before-wide.jpg) | ![After: The same minute's barrage of 220 shells: separate craters on green grass before, one torn-up field of earth after](changelog/v2.6.0/shelled-ground/after-wide.jpg) |

*The same minute's barrage of 220 shells: separate craters on green grass before, one torn-up field of earth after*

<details>
<summary>Explore this change</summary>

- Each burst throws a spray of loose earth and clods out round its hole, furthest along rays, and the grass under it is buried
  or caked in soil.
- Where bursts overlap the ground is turned right over: churned dark earth with stones brought up in it, the holes running
  into each other, and no grass left. In the rain the holes fill with water first.
- Soot lies round each burst. Napalm leaves the ground black and ashy, and burnt grass and burnt-out buildings now leave
  blackened ground that stays rather than fading after a couple of minutes. Fresh earth thrown over old soot buries it.
- Strafing runs and autocannon bursts leave lines of thrown earth.
- However long the shelling goes on, it costs no more to draw than the first shell.

</details>

#### Flames that roll and roar like real fire

Fire looks real now. Flames billow upward from a white-hot root to torn, sooty tips, burning vehicles sit in pools of burning fuel, and a tank cooking off bursts in a fireball under black smoke.

[Watch: At dusk: a tank cooks off in a fireball, a pickup burns in its spilt fuel, and a hedge goes up along a field.](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/aaa-flames/flames.webm))

| Before | After |
| --- | --- |
| ![Before: Burning vehicles at dusk: rows of small, even candle flames before, broad merged flames and black fuel smoke now.](changelog/v2.6.0/aaa-flames/vehicles-before.jpg) | ![After: Burning vehicles at dusk: rows of small, even candle flames before, broad merged flames and black fuel smoke now.](changelog/v2.6.0/aaa-flames/vehicles-after.jpg) |

*Burning vehicles at dusk: rows of small, even candle flames before, broad merged flames and black fuel smoke now.*

<details>
<summary>Explore this change</summary>

- **Flames move like fire.** Each tongue swells in, rolls upward and tears apart at its tip, instead of blinking
  on and off where it stands. They are hottest at the root, yellow-white, and cool through orange to a dull red.
- **Fire is light.** The hot core glows over what's behind it and blooms, so flames hold up in daylight and
  light the wreck they stand on.
- **Burning vehicles** have flames of every size, whose tips burn off into the black smoke above them.
- **Spilt fuel burns as a pool.** Broad sheets of flame stand all over it, on dark wet ground lit in dim patches,
  rather than as a ring of small candles.
- **Cook-offs** burst out of the hatch as a fireball, and the first vents a narrow jet of flame under a black cap.
  Smoke from a fuel blast stays black, even when it goes off up on a hull.
- **Hedges and trees** char and burn away in clumps to grey ash, instead of standing as black lace in their own
  flames.
- Same number of flame particles on grass fires. Burning vehicles and pools keep slightly more on screen at once,
  because each flame lives longer.

</details>

#### Gunfire that looks and flies like the real thing

Tracers burn like comets you can follow from the gun to the target, rounds kick up earth and leave holes and chipped walls behind, and every gun fires a real cartridge that drops and loses its punch with range.

[Watch: A firefight at dusk, before (left) and after (right): tracers you can follow, strikes that throw up earth.](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/bullet-drop-and-tracers/gunfire-dusk-before-after.webm))

<details>
<summary>Explore this change</summary>

- **Bullet drop:** each gun fires its own cartridge (5.56 mm, the AK's 7.62 mm, 9 mm, 7.62 mm belts, .50 cal,
  14.5 mm, cannon shells), with its real speed, drag and sight zero. A rifle zeroed at 300 m shoots a hand high at
  100 m and about a metre low at 500 m.
- **Your own commander's rifle** now reaches as far as its round carries, and the round follows that curve: hold
  over a man far out to hit him. Up close nothing changes.
- **Damage falls off with range:** past the range where it still hits as hard as at the muzzle (about 150 m for a
  5.56 mm, 25 m for a 9 mm, 500 m for a .50), a round hits with the energy it still carries: a 5.56 mm has lost about
  a third of its punch at 500 m, while a .50 still hits hard a kilometre out.
- Soldiers firing far out sometimes misjudge the range and send rounds over or under; vehicle gunners, with their
  sights, much less. Inside the usual firefight distances this makes no difference.
- **Tracers you can see:** a hot head with a glowing halo and a tail that fades out, in warm red (Coalition) and
  orange (Rebels), readable by day from the battle camera, not only at night. A third of a machine gun's belt is
  tracer, and close by the rounds without one still flick past, so you can see where every burst goes.
- **Heavier gunfire:** a fuller muzzle flash with a white-hot core that lights the ground round the gun, and gun
  smoke that builds over a burst. Sparks fly off stone and steel far more often.
- **Strikes that land:** a round into the earth throws up a tall dark jet of soil, skirts dust out along the ground and
  leaves a dark column hanging for a few seconds,
  and every round leaves a mark: a hole in the ground with the thrown-out earth round it, pale chips in stone,
  splintered wood, torn sandbags. The marks fade after two minutes. Muzzle flashes and strikes are drawn bigger the
  further out the camera is, so a firefight reads at the battle camera's distance.
- **Tracers** fly at their round's real, slowing speed and bend along its arc on long shots, go dark where the
  tracer compound burns out (about 800 m for a rifle, 1.6 km for a .50), and missed rounds fly on and drop instead
  of stopping in mid-air.

</details>

#### Crash reports that say what led up to them

When the game crashes, the report it sends at the next launch now carries how smoothly it was running in the minutes before. After each battle it can send a short performance summary too, so slow machines and stutters get fixed.

<details>
<summary>Explore this change</summary>

- A crash report now includes the frame rate, the game logic and graphics times, memory and stutters of the battle's last minutes, and the last lines the game logged.
- It still works when the game's own crash log is gone, for instance when another copy of the game has started since.
- After a battle of a minute or more, the game sends how it ran: frame times, stutters and what caused them, your graphics settings, screen size, processor and graphics card.
- Never your name, account, files or address. Switch either off in Settings > Interface: **Send error reports** and **Send performance reports**.

</details>

#### Battles load faster, and scenery fades in

The loading screen now waits only for the scenery near the camera. Buildings farther off are finished in the battle's first seconds and fade in softly, as does scenery that comes into view later.

<details>
<summary>Explore this change</summary>

- The loading screen lifts once everything in view within about 200 m of the camera, and everything close round
  it, is built: about half the wait it was on a big town.
- Fixed the battlefield sometimes reaching your game half a minute or more late while the loading screen sat still.
- Everything near you is always there, whole, before the battle is shown.
- Buildings, walls, cars and street furniture that come into view while you play fade in over a moment instead of
  appearing all at once.
- Garden and house walls of the same shape now share one model, so a town's walls build in about a third of the
  time. Two walls of the same shape now also wear the same stains.
- The loading screen also waits for the light round the camera to be worked out, and for the grass, the paths
  worn into the ground and the dust round the houses, so none of them appear or change a moment after the battle is
  shown.

</details>

#### Lighter debris and stone shadows

Clods of earth and splinters thrown by shells and wrecks are drawn together now, not one by one, which saves about 250 draw calls a frame in a big battle on High.

<details>
<summary>Explore this change</summary>

- Earth, stones and splinters thrown by blasts look the same, but cost the graphics card far less work when the ground is littered with them.
- Small stones in the grass only cast shadows near the camera, where you can see them.

</details>

#### Fewer hitches as rooftops, fences and stone appear

Roof ridges, gables, picket fences and scattered stones built during a battle no longer make the game wait on the graphics card, which caused brief hitches as a town filled in.

<details>
<summary>Explore this change</summary>

- Joining a model's parts used to ask the graphics card for the shape of some of them (gable ends, picket tips,
  roof ridge tiles, scree stones) and wait for the answer. The game now keeps those shapes itself, so building a
  street's roofs and fences during a battle no longer holds up a frame.

</details>

#### Each kind of fire has its own smoke

Smoke now looks like what's burning. A burning vehicle puts up a black, oily column, a house grey-brown billows, a tree or hedge a soft, pale grey-white haze, and a grass fire a thin tan haze that the wind lays low over the field.

[Watch: The fire scenario at dusk, then burning vehicles by day: black smoke off the wrecks, grey off the houses, a thin haze off the grass.](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/fire-smoke-kinds/smoke.webm))

| Before | After |
| --- | --- |
| ![Before: Burning vehicles by day: pale grey smoke before, dark smoke off fuel and tyres now, while the houses and the grass stay pale.](changelog/v2.6.0/fire-smoke-kinds/vehicles-before.jpg) | ![After: Burning vehicles by day: pale grey smoke before, dark smoke off fuel and tyres now, while the houses and the grass stay pale.](changelog/v2.6.0/fire-smoke-kinds/vehicles-after.jpg) |

*Burning vehicles by day: pale grey smoke before, dark smoke off fuel and tyres now, while the houses and the grass stay pale.*

| Before | After |
| --- | --- |
| ![Before: The fire scenario at dusk: the grass fire's smoke is a thin drifting haze rather than heavy billows.](changelog/v2.6.0/fire-smoke-kinds/field-before.jpg) | ![After: The fire scenario at dusk: the grass fire's smoke is a thin drifting haze rather than heavy billows.](changelog/v2.6.0/fire-smoke-kinds/field-after.jpg) |

*The fire scenario at dusk: the grass fire's smoke is a thin drifting haze rather than heavy billows.*

<details>
<summary>Explore this change</summary>

- **Vehicles burn black.** Fuel, oil and tyres put up a dense black column that climbs fast and leans less in the
  wind, lit orange only where it leaves the flames. Fuel spilt round a wreck smokes black too, and the pall left
  over the field is dark.
- **Houses and timber** give grey-brown billows that rise well above the roof.
- **Trees and hedges** give a soft, pale grey-white haze that rises off the flames, because green wood boils its water
  off with the smoke.
- **Grass fires** give thin, pale tan smoke that the wind lays low across the field. It rises off the burning
  front where the grass is catching, not off the burnt ground inside it, and you can see through it.
- **Dying fires pale.** As a fire burns down, its smoke thins to the grey-white of smouldering, even over a
  burnt-out wreck.
- No new emitters. Most fires draw as many smoke particles as before. A burning vehicle draws about 60%
  more, which keeps its taller column dense.

</details>

#### God mode shows what you're about to put down

God mode now shows the pick itself at the cursor, see-through in its side's colour, with a card of its figures beside it. Walls, wire, sandbags and trenches drag out into a line as in the build menu, and light field defences no longer need a FOB.

![A Battle Tank picked in god mode: its see-through model where it will go, and its card by the cursor](changelog/v2.6.0/god-mode-preview/tank-preview.jpg)

<details>
<summary>Explore this change</summary>

- **See it before you place it:** soldiers, squads (in the rows they're put down in), vehicles and buildings show
  as a see-through model at the cursor, facing the way you've turned them. A building that can't go there turns dark.
- **A card by the cursor** shows the pick's own model, lit and turning slowly, with its side and role, its key figures (health, armour, speed, guns, cost,
  footprint) and its heading. The list's own tooltips now carry the short figures too.
- **Lines in god mode:** sandbags, HESCO, barricades, wire, concrete walls, tank traps and trenches are held and
  dragged out into a line, as in the build menu; each piece goes down finished where it fits. Right click or Esc
  drops the line.
- **Field defences without a FOB:** engineers can lay sandbags, barricades, wire, tank traps, mines and camo nets
  and dig trenches anywhere, not only near a FOB. They're still paid for from your side's supply. Bunkers, nests,
  walls and the rest still need a FOB.

</details>

#### Burning grass smoulders instead of glittering

Open grass on fire no longer glitters with a ring of tiny flames and white sparks. It burns as a ragged line of glowing embers creeping out over blackened ground, with a few flecks of burning grass lifting off it and pale smoke drifting downwind.

| Before | After |
| --- | --- |
| ![Before: The fire scenario at dusk: the grass fires glittered with sparks before, and now burn as a smouldering ember line.](changelog/v2.6.0/grass-fires-smoulder/field-before.jpg) | ![After: The fire scenario at dusk: the grass fires glittered with sparks before, and now burn as a smouldering ember line.](changelog/v2.6.0/grass-fires-smoulder/field-after.jpg) |

*The fire scenario at dusk: the grass fires glittered with sparks before, and now burn as a smouldering ember line.*

<details>
<summary>Explore this change</summary>

- **Embers, not sparkle.** Short open grass doesn't stand up in flames you can see from above: it burns along a
  thin line of glowing, smoking embers. That line is now the fire, orange where the grass is catching and deep red
  as it cools behind, breathing slowly as the air stirs over it instead of twinkling.
- **Hotspots and coals in the burn.** The blackened ground inside the ring isn't dead at once: clumps and tussock
  roots smoulder on as dull red hotspots with brighter hearts, and the ash between is pocked with glowing coals,
  cooling the further the fire has moved on.
- **Uneven, as a real one burns.** Only stretches of the front glow, with dark smoking gaps between, and most
  of the burn is ash with embers left in patches. The fire runs out faster downwind and uphill than it backs into
  the wind, surges and stalls along its edge where the grass is thicker or thinner, and each one takes hold at its
  own pace.
- **No white sparks.** Grass fires threw the white-hot sparks of a burning wreck. They now lift a few small flecks
  of burning grass off the front, which glow orange, dull to red and go out a little way downwind.
- **Flames where there's fuel.** Scrub, undergrowth and fuel-soaked grass still burn with flames standing up out
  of them, now with the same embers instead of sparks.
- Grass fires draw fewer particles than before, so a battlefield with many of them alight costs less to draw.

</details>

#### Gunfire with weight: heavier flashes, strikes, sound and shake

Machine guns pour out a stream of tracer, every muzzle flash is different, rounds throw up real dirt and sound like what they hit, and heavy guns shake the view.

[Watch: Machine-gun nests at dusk, before (left) and after (right): thin tracers you can follow, strikes that throw up earth, flashes with shape.](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/gunfire-you-can-feel/gunfire-feel-before-after.webm))

<details>
<summary>Explore this change</summary>

- **Impact sounds:** a round going in near the camera is heard: the punch of earth, the crack of stone, the clang
  of steel plate, the knock of timber, the slap of a hit man. Heavier rounds sound deeper and louder.
- **Weight:** a .50 cal or an autocannon hammering away right by the camera, and its rounds striking close by,
  jolt the view a little (turn it off with camera shake in the settings).
- **Machine guns read as a stream:** half the rounds of a machine gun, minigun or .50 cal belt are tracers.
- **Muzzle flashes** take a different shape every shot (a star of three or four petals, each its own length), and a
  heavy gun throws a thick cloud of smoke from its brake.
- **Strikes** are bigger and stand clear of the grass, and the dust they leave hangs for several seconds. A helicopter's
  30 mm walks a line of dark earth columns and flying clods across the ground.

</details>

#### Ready up in the lobby, with a 25-second countdown

Pressing Ready shows at once and tells the whole lobby. When the host starts with players not ready, everyone is told who, and the battle starts after a 25-second countdown or as soon as they're all ready.

<details>
<summary>Explore this change</summary>

- **Ready shows straight away:** your button turns green the moment you press it, and the lobby's chat says who is
  ready (or isn't any more), so everyone sees it, not just the host.
- **Start waits a little:** if anyone isn't ready when the host presses Start, the host and everyone else are told
  who, and a 25-second countdown appears for all. Players can still ready up; the battle starts when the countdown
  runs out or as soon as everyone is ready, whichever comes first.
- **Start now:** during the countdown the host's button reads START NOW, to go without waiting.

</details>

#### Men say the same thing many ways

Every shouted moment now has many lines, so a man knocked silly by a blast, a reload, a breach or a squad pinned down no longer always sounds the same; medics no longer patch up wounded enemies.

<details>
<summary>Explore this change</summary>

- **Many ways to say it:** shellshock, reloads, frags, breaching, room clearing, man down, pinned, hit, surrender,
  orders, bounding, ambushes, shelling, building and bridge work and the rest each have 8 to 16 lines now instead
  of 2 to 5, with each side's own words where they differ. A man's temper and background still add his own on top.
- **No more mercy:** a medic no longer kneels by a downed enemy to patch him up, and the white cross mark over a
  man's head is gone. Grief, fear, resolve, shaken and love marks stay.

</details>

#### Trees, riverbanks and vehicles appear without a hitch

The last kinds of scenery and vehicle parts that made the game wait on the graphics card while they were put together no longer do, so towns, woods and arriving vehicles fill in without brief stalls.

<details>
<summary>Explore this change</summary>

- Woods, riverbank pieces, ground clutter, sandbags, tyres, skirts and ship parts are now kept in a form the game
  can join into a model itself, instead of asking the graphics card for their shape and waiting for the answer.

</details>

#### Error and performance reports are kept until they're sent

A report the game couldn't send (offline, or closed straight after a battle) now waits on disk and goes the next time it can, so the developers hear about every stutter and crash, once.

<details>
<summary>Explore this change</summary>

- **Nothing lost on the way.** Error reports, crash reports and the battle summaries of how smoothly the game ran
  are written to disk first, and only leave once the server has them. Offline, or the game closed before a report
  went? It goes later that launch, or the next time you play.
- **Sent once.** Each report carries an id of its own, so one sent twice (its answer lost on the way back) is kept
  once.
- **Kept small.** At most 40 reports or 6 MB wait, none older than a fortnight, and switching a kind of report off
  in Settings means what's waiting of it never goes.
- The battle summaries now keep which views and parts of the simulation each stutter came from, and the battle's
  seed, so a stutter can be replayed and looked into.

</details>

#### Rooms behind the windows

House and shop windows now show the room behind the glass: walls, floor and furniture, dim by day and lamp-lit by night, instead of flat dark panes.

| Before | After |
| --- | --- |
| ![Before: A cottage by day, from the road. Before, each pane was a flat dark sheet. Now each one looks into a furnished room: a study's bookcase, a sitting room with its lamp and sofa, striped wallpaper behind the blind.](changelog/v2.6.0/rooms-behind-windows/close-day-before.jpg) | ![After: A cottage by day, from the road. Before, each pane was a flat dark sheet. Now each one looks into a furnished room: a study's bookcase, a sitting room with its lamp and sofa, striped wallpaper behind the blind.](changelog/v2.6.0/rooms-behind-windows/close-day-after.jpg) |

*A cottage by day, from the road. Before, each pane was a flat dark sheet. Now each one looks into a furnished room: a study's bookcase, a sitting room with its lamp and sofa, striped wallpaper behind the blind.*

| Before | After |
| --- | --- |
| ![Before: At night. The window with a lamp on was a flat yellow pane; now it shows the room as its lamp lights it. Rooms with no lamp stay dark.](changelog/v2.6.0/rooms-behind-windows/close-night-before.jpg) | ![After: At night. The window with a lamp on was a flat yellow pane; now it shows the room as its lamp lights it. Rooms with no lamp stay dark.](changelog/v2.6.0/rooms-behind-windows/close-night-after.jpg) |

*At night. The window with a lamp on was a flat yellow pane; now it shows the room as its lamp lights it. Rooms with no lamp stay dark.*

<details>
<summary>Explore this change</summary>

- **Each window looks into a furnished room.** Sitting rooms with a fireplace, kitchens, bedrooms, dining rooms,
  a study, a nursery, shops, and rooms the war has already been through. Each window picks its room, mirrors it or
  not, and gives it its own cast of colour, so neighbouring windows differ. A window always shows the same room, on
  every screen, and shop windows look into shops.
- **Rooms change with the light.** By day they take the light coming in through the window and get darker toward
  the back. At golden hour that light turns warm. At night only rooms with a lamp or a fire lit show, lit by their
  own lamps, and a fire still flickers. A house that has been hit and gone dark shows dark rooms.
- **Glass still reads as glass.** Seen at a low angle down the street, a pane reflects the sky and the street
  instead of showing the room.
- **Broken panes show the room too.** Where a pane has been blown in, you see the same room through the hole, with
  no glass over it, and the shards left in the frame show it as the glass does. Before, a broken pane showed a flat dark
  shape.
- Upstairs rooms look as deep as the house is, and shop windows show deeper rooms.
- No furniture models are added: each pane draws its room itself. In the browser the rooms are simpler: plain walls,
  floor and a piece of furniture.

</details>

#### Fewer stutters while a town's street furniture appears

Pavements, kerbs and road paint built during a battle no longer freeze the picture for tens of milliseconds: they're made without waiting on the graphics card, and each block's finishing touches are spread over several frames.

<details>
<summary>Explore this change</summary>

- **No waiting on the graphics card.** Every new size of pavement, kerb or road marking used to ask the renderer
  for a box's shape and wait for the answer, which held up a frame by tens of milliseconds at a time. The game now
  makes those shapes itself, exactly the same.
- **Spread over frames.** A block's benches, bins, lamps and paving are joined into a few meshes, with a shadow
  stand-in, once they're all laid out. That joining now happens a mesh at a time, a little each frame, instead of
  all at once.

</details>

#### Fewer stutters when new vehicles arrive

Mid-battle, the game used to hitch now and then while it got the next vehicles ready. That work is now spread out, so the hitches are gone.

<details>
<summary>Explore this change</summary>

- A battle keeps spare models of each vehicle ready, so a tank or truck appears without a pause. Building one was
  meant to take a couple of milliseconds a frame, but merging each part's meshes and gathering its distant mesh
  each ran in one go, 15 to 30 ms. Both now stop and carry on next frame when their time is up.
- Over every vehicle kind, frames that spent more than 8 ms on this went from 35 to 1, and the slowest went from
  about 28 ms to under 12 ms on our test machine. The models come out exactly as before.
- A vehicle's distant mesh is now finished off on a worker thread as well, instead of on the frame that shows it.

</details>

#### Steadier cameras when driving a tank

Driving by hand over ridges, ruts and shell holes no longer throws the view about: the camera rides the hull on a spring, so you still feel the ground go by without the jolt.

<details>
<summary>Explore this change</summary>

- **Every view rides softer:** from the driver's seat, the commander's hatch, the gunner's sight and outside, a ridge
  is now a gentle lift and settle instead of a jolt. The driver feels the most of it, the gunner's sight the least, as
  a stabilised sight would.
- The view still goes up and down hills with the vehicle, and the gun is still laid onto exactly what your sight is on.
- Helicopters, drones and boats are unchanged.

</details>

#### Everyone in a battle shares the same weather

Time of day and weather now belong to the battle, so every player sees the same sky. God mode, or the console's weather command, changes it for everyone at once, replays included.

<details>
<summary>Explore this change</summary>

- **One weather per battle:** the host's choice (or the mission's, or a random one) holds for every player. The
  Settings option that relit only your own screen is gone. You still pick the weather for a new battle in the menu,
  the lobby or host setup.
- **God mode's Weather list** turns the battle to any of the eleven times of day and weathers. Everyone sees it change,
  and in multiplayer everyone is told who changed it.
- **It changes the rules too:** night shortens how far men see, and rain damps fires, from the moment it turns.
- **Console:** `weather` says what it is now; `weather night`, `weather rain`, `weather snow`... changes it (Tab lists them).
- Replays change weather at the same moment the battle did.

</details>

#### Wrecks break up under fire and are cleared away in time

A knocked-out vehicle's wreck no longer stays for good: shot at again it loses its turret, then caves in, then is blown apart, and left alone it settles into the ground after a few minutes. Missile guide wires and the fallen are cleared sooner too.

[Watch: Five knocked-out tanks: burnt out, battered, gutted, blown apart, and one settling into the ground](https://web-production-5a4c1.up.railway.app/changelog/#v2.6.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.6.0/wrecks-break-up-and-are-recycled/clip.webm))

<details>
<summary>Explore this change</summary>

- **Wrecks take more punishment, then give way.** Heavy fire on a wreck tears its turret off and throws its wheels and
  road wheels clear; more caves the hull in and bends the gun; one more blow and it is blown apart, leaving open
  ground behind.
- **Wrecks don't pile up.** Five minutes after a wreck has burnt out, if nobody is sheltering behind it, it settles
  into the ground in a cloud of dust and is gone, along with the cover it gave. A battle with more than 24 wrecks
  standing clears the oldest first. Wrecks that are part of the map stay.
- **Wire-guided missiles' wires** lie on the ground for about 14 seconds instead of half a minute, no more than ten
  at once, and never longer than a minute.
- **The fallen** are still taken away after five minutes, and in a very heavy battle the longest dead go first once
  more than 120 are lying on the field.

</details>

### Fixed

#### A clear battlefield

The grey film over the battlefield is gone. The distance haze now starts well past the ground you're looking at, and ground out of sight is shaded lighter, so colours stay true at every zoom.

| Before | After |
| --- | --- |
| ![Before: Zoomed out on Medium, a clear day: haze paled the whole field and hidden ground sank into blue-grey before; now the field keeps its colour and hidden ground is still plainly darker.](changelog/v2.6.0/a-clear-battlefield/zoomed-out-before.jpg) | ![After: Zoomed out on Medium, a clear day: haze paled the whole field and hidden ground sank into blue-grey before; now the field keeps its colour and hidden ground is still plainly darker.](changelog/v2.6.0/a-clear-battlefield/zoomed-out-after.jpg) |

*Zoomed out on Medium, a clear day: haze paled the whole field and hidden ground sank into blue-grey before; now the field keeps its colour and hidden ground is still plainly darker.*

| Before | After |
| --- | --- |
| ![Before: The default view on Medium, a clear day: deeper shadows and truer greens now.](changelog/v2.6.0/a-clear-battlefield/medium-before.jpg) | ![After: The default view on Medium, a clear day: deeper shadows and truer greens now.](changelog/v2.6.0/a-clear-battlefield/medium-after.jpg) |

*The default view on Medium, a clear day: deeper shadows and truer greens now.*

<details>
<summary>Explore this change</summary>

- **No haze over the fight.** The distance haze is the bright light of the sky, so even a thin layer of it over the
  battlefield paled every shadow and greyed every colour, more the further you zoomed out. It now starts a few hundred
  metres past the ground you're looking at, so only the far scenery fades into the distance.
- **Lighter fog of war.** Ground your side can't see is still darker, but no longer sinks into a heavy blue-grey that
  covered most of the screen when zoomed out.
- Rain, snow and hazy weather still close in nearby, and smoke and dust still hang over the fighting.

</details>

#### Battles no longer fill your disk

The game stopped saving a full recording of every battle you play. Each one ran to megabytes, and over many battles they added up to gigabytes in the game's folder.

<details>
<summary>Explore this change</summary>

- Recordings already saved stay where they are: the game's data folder (on Windows `%APPDATA%\Godot\app_userdata\Frontline\replays`). Delete that folder to get the space back.
- Battles you host aren't shown live on the website's Watch page for now, since that view came from the same recording.
- Replays that take kilobytes rather than megabytes are on the way.

</details>

#### Cinematic graphics are sharp again

On the Cinematic setting, motion blur smeared every house and field even with the camera standing still. Now only things that really move are blurred.

| Before | After |
| --- | --- |
| ![Before: The camera held still over the town on Cinematic: every house smeared before, sharp now.](changelog/v2.6.0/cinematic-no-longer-blurry/town-before.jpg) | ![After: The camera held still over the town on Cinematic: every house smeared before, sharp now.](changelog/v2.6.0/cinematic-no-longer-blurry/town-after.jpg) |

*The camera held still over the town on Cinematic: every house smeared before, sharp now.*

<details>
<summary>Explore this change</summary>

- With motion blur on and the FSR 2 upscaler (Cinematic has both), the blur read every still building and patch of
  ground as racing across the screen and smeared the whole view.
- Still scenery is sharp again; vehicles, soldiers and flung debris that really move still blur.

</details>

#### The Frontline icon from the moment the game opens

On Windows the window and taskbar showed the Godot engine's icon for the first few seconds after launch. They now show Frontline's from the first frame, and the game's file properties name Frontline and its version.

<details>
<summary>Explore this change</summary>

- **The right icon straight away.** The game's window and taskbar button carry the Frontline icon as soon as they
  appear, rather than switching over from the engine's once the game has loaded.
- **Proper file details.** Right-click Frontline.exe > Properties > Details now shows Frontline and the game's version
  instead of the engine's name.

</details>

#### Hosted battles run smoother

Hosting a battle no longer slows down under a flood of hidden warnings about hedges, camouflage netting and wire fences, and those now show their proper colours.

<details>
<summary>Explore this change</summary>

- Scenery that mixes camouflage netting, foliage or wire mesh with walls and posts no longer floods the log with
  warnings. Each warning was slow to write, and a big hosted battle was logging about 15 a second.
- Those objects now show the right colours. Before, one of the two materials drew with the other's colour.
- Vehicle models are built without stopping to read their round parts (bolts, lamps, rings) back from the graphics card, so fewer frames wait on it while vehicles come into view or are knocked out.
- Vehicles look for nearby traffic more cheaply, which takes a little off each simulation tick in battles with many vehicles.

</details>

#### New squads no longer show as routing

A squad that had just arrived on the field, at the start of a battle or straight out of a barracks, flashed ROUTING in red in the unit list for a moment. It now shows nothing until its morale is known.

#### No more crash at the start of a battle on OpenGL

Computers that run the game with OpenGL (no Vulkan, or the Compatibility option chosen) no longer crash in a battle's first moments.

<details>
<summary>Explore this change</summary>

Since drawing moved to a thread of its own, the OpenGL renderer could crash as a battle came up. On OpenGL the game now starts itself again straight away with drawing on the main thread, as it was before. Vulkan and Direct3D players keep the faster separate drawing thread.

</details>

#### No more crash when a soldier dies reloading

The game could crash when a soldier was killed with his magazine out. It no longer does.

<details>
<summary>Explore this change</summary>

- The dropped magazine now knows its own size, worked out once when the rifle is first built.

</details>

#### Fewer stutters as a battle gets going

The first minute of a battle no longer freezes for a quarter of a second as the grass comes up, or again a few seconds later when the supply routes are laid. Men coming up close to the camera cost less, too.

<details>
<summary>Explore this change</summary>

- **Grass:** working out where grass grows now happens in the background. When a supply route or a new building changes
  the ground, only the grass beside it is made again, and the old grass stays until its replacement is ready. Before,
  the whole field was thrown away and grown again at once.
- **Men up close:** a soldier who comes near the camera is drawn in full sooner and for less work, so a squad coming
  close no longer makes the picture judder.

</details>

#### No script error while vehicles are built in the background

A vehicle model built a slice at a time could, now and then, log a script error when another model's build finished at the same moment.

<details>
<summary>Explore this change</summary>

- Building vehicle models in slices no longer trips over another build ending at the same moment, which logged a
  script error in the middle of a battle.

</details>

## v2.5.0: The AI commander bridges rivers in its way

*9 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.5.0)

### New

#### The AI commander bridges rivers in its way

When a river with no standing bridge cuts the computer commander off from what it means to attack, its engineers throw a field bridge across from the nearest FOB.

<details>
<summary>Explore this change</summary>

- The AI looks for a way to its target. If there's none, or only a long way round, its engineers put up a field bridge at the narrowest deep water near its front FOB, on the side facing the target.
- It puts up one at a time, and only when it can spare the supply.
- A field bridge now has to cross deep water somewhere along its length. Before, one could be laid along the river's shallow edge instead of across it.

</details>

#### The AI commander holds its river crossings

The computer commander rigs the bridges on its side of the map to blow, fires them when you come at them, and mends them once you've gone.

<details>
<summary>Explore this change</summary>

- Once its base is up, the AI's engineers go out to the bridges on its side of the map, within 500 m of its bases, and rig them to blow one at a time. The charges stay armed and are not fired yet. Base building comes first, so with a single engineer team this waits until the base has nothing to build.
- When your armour, or a few of your men, come at a rigged bridge from the far bank, the AI fires the charges and the middle drops into the river. It holds off while its own troops are still on the bridge.
- If you reach a bridge it hasn't rigged yet, any free engineers try to blow it on the spot.
- A bridge that's been dropped near its bases is mended once the bank has been quiet for half a minute, and then rigged again.
- Recruit commanders don't do any of this.

</details>

#### Bridges can be brought down, mended and built

Enough shells or bombs drop a bridge's middle into the river and cut the crossing until engineers mend it. Engineers can also throw a field bridge across a river themselves.

![A road bridge after a stick of bombs: a stub left on each bank, the middle spans down in the river](changelog/v2.5.0/bridges-brought-down-and-built/bridge-down.jpg)

<details>
<summary>Explore this change</summary>

- **Bringing a bridge down:** rifle fire and grenades only chip a bridge. Shells and bombs drop its middle spans into the river. A rope bridge goes to the first shell; an old stone arch takes the most.
- **Whatever is on it falls too:** men go into the water and swim for the bank. A vehicle goes to the bottom, and its crew swims out.
- **The crossing is gone** until it's mended. Troops and vehicles go round by the next bridge or ford, and boats can pass where it stood.
- **Mending:** select engineers of either side and right-click a fallen bridge. They work from the banks, and a stone bridge takes longest.
- **Field Bridge** (in the engineers' build menu, 180 supply): click on a river and it lies square across, up to 60 m. Coalition engineers launch a Bailey panel bridge and Rebel engineers float a pontoon bridge. It reaches further across as they work. Once it's up, anyone can cross it, and it can be brought down like any other bridge.
- A harbour quay can't be brought down.

![Coalition engineers launching a Bailey field bridge out from their bank](changelog/v2.5.0/bridges-brought-down-and-built/field-bridge-going-up.jpg)

![The field bridge across: a humvee has just driven over it, and the road bridge beyond is mended, its engineers still on it](changelog/v2.5.0/bridges-brought-down-and-built/field-bridge-across.jpg)

</details>

#### Engineers can blow bridges

Select engineers, press Blow bridge and click a bridge. They lay charges under its middle, pull back up the road, and bring it down.

![Engineers out on a road bridge, laying charges under its middle span](changelog/v2.5.0/engineers-blow-bridges/laying-charges.jpg)

<details>
<summary>Explore this change</summary>

- **Blow bridge** is on the engineers' command card (key V). Click any bridge, yours, the enemy's or one that belongs to nobody.
- The engineers go out onto the middle spans and lay the charges. Three engineers rig a rope bridge in about ten seconds, a road bridge in about half a minute, and an old stone bridge in about forty. The rest of their squad waits up the road.
- Once the charges are set, everyone pulls back past the end of the bridge. After a 10-second fuse the middle drops into the river. Anyone still on it is caught in the blast, and any vehicle on it goes in.
- If enemy engineers start rigging the same bridge, the charges already laid are lost and the work starts over.
- A bridge that's been blown can be mended like one that was bombed.

![The same bridge after the fuse: the middle span gone into the river, the ends left standing](changelog/v2.5.0/engineers-blow-bridges/blown.jpg)

</details>

#### Tell vehicles which way to face

Drag out a move order and your tanks and armoured cars now end it facing that way too, keeping their front armour towards it: they back in, or drive in and turn, whichever shows the enemy less of their sides and rear. A ghost of each hull shows where it will stop and how it will get there.

![A tank told to pull back past the riflemen while facing east: its ghost, the blue dashed route and REVERSE IN say it will back there, front plate towards the threat, while the rifle squad's men show the way each will face](changelog/v2.5.0/facing-orders/reverse.jpg)

<details>
<summary>Explore this change</summary>

- **Facing for vehicles:** hold the right button where they're to go and drag the way they're to face, as for
  infantry. Vehicles used to ignore the facing; now they finish the move turned that way, and their turrets watch
  that way while they drive.
- **Backing in or driving round:** the crew weighs the ways of getting there. For a short move with the enemy
  behind where it's going, a tank backs away with its front plate towards the threat instead of turning its thin
  rear to it; for a longer one it turns, drives there and swings round at the end. Wheeled vehicles, which can't
  turn on the spot, line up their last stretch so they arrive the right way round.
- **See it before you let go:** while you drag, a broad arrow on the ground shows the facing, each vehicle's ghost
  sits where it will stop with its front plate marked, and a dashed route says **Drive in**, **Reverse in** or
  **Turn in place**. The infantry's cover markers each show which way that man will face.
- **Into the trench:** a move order on a trench now puts the squad down on its fire step, spread along the bays
  that face the way you dragged, instead of in a ring round the spot with most of them on the open ground beside
  it. A right-click on a trench that's been shelled moves them into it rather than setting them to repair it.
  The cover markers show the fire-step places before you let go.
- A tank halted with a facing (or watching a threat) now swings round on the spot at its proper speed; it used to
  creep round a degree a second.

![Sent forward to face west, the same tank will drive there nose first and turn on the spot when it arrives](changelog/v2.5.0/facing-orders/drive.jpg)

</details>

#### God mode: set the scene yourself

Type god in the console and put soldiers, squads, vehicles and finished buildings of either side wherever you click, turned the way you like, or take them off the field again. New win, lose, supply and research commands end the battle, top up your FOBs or finish your research.

![God mode's panel on the right, a Rebel bunker picked: its footprint on the ground shows where it goes and which way it will face, and the panel what it is.](changelog/v2.5.0/god-mode/editor.jpg)

<details>
<summary>Explore this change</summary>

- **Open it from the console:** press the key under Esc, type `god` and press Enter. `god` again, or Esc, closes it.
- **Pick and place:** choose Coalition or Rebels, then Soldier, Squad, Vehicle or Building, then one from the list
  (vehicles by type, buildings bases first, then defences). Each click on the ground puts one down, and the panel
  says what it is. Your own side's units are yours to command; the other side's go to its
  commander. A vehicle that carries troops arrives with them aboard, and boats only go on water.
- **Buildings and defences go up finished,** no engineers, supply or nearby FOB needed. The ground still has to
  take them: the footprint turns dark, and the panel says why, where it can't go (too steep, in the water, on top
  of something). Trenches are still dug the usual way.
- **Turn it first:** R (or Shift + the mouse wheel) turns what you're about to place, a sixteenth of a circle at
  a time; Shift + R turns it back.
- **Take units off:** right-click a soldier or vehicle, or point at it and press Delete. With nothing picked, a
  left click removes too.
- **Hold the battle still** with the panel's Pause button (or the usual pause key) while you set things up.
- **See everything:** while god mode is on you see both sides, fog of war or not.
- **Win, lose, supply, research:** `win` and `lose` end the battle there and then (a mission counts as
  accomplished or failed), `supply 500` shares that much supply among your FOBs (1000 if you give no number), and
  `research armor` finishes a step of the doctrine tree (and what it needs) while `research all` finishes the lot.
  Add `rebels` or `coalition` to supply or research a particular side. The panel has **Research all** and
  **+1000 supply** buttons for the side it's showing.
- **Solo and multiplayer:** god mode and these commands work in any battle, multiplayer included (not a replay).
  In multiplayer everyone is told when someone turns god mode on, ends the battle or hands out supply, and the
  Pause button only works in a battle you're playing alone. Every key can be changed in Settings > Controls,
  under God mode.

</details>

#### Bridges of every kind, and footbridges for infantry

The river is crossed by stone arch, steel truss, timber trestle, Bailey and pontoon bridges, not one concrete design. A footbridge in each half gives infantry a crossing no vehicle can follow.

![Road bridges: a stone arch, a steel through truss, a timber trestle and a Bailey panel bridge](changelog/v2.5.0/many-kinds-of-bridge/road-bridges.jpg)

| Before | After |
| --- | --- |
| ![Before: A village lane's crossing on the same map: the concrete bridge every crossing used to have, now an old stone arch bridge.](changelog/v2.5.0/many-kinds-of-bridge/lane-before.jpg) | ![After: A village lane's crossing on the same map: the concrete bridge every crossing used to have, now an old stone arch bridge.](changelog/v2.5.0/many-kinds-of-bridge/lane-after.jpg) |

*A village lane's crossing on the same map: the concrete bridge every crossing used to have, now an old stone arch bridge.*

<details>
<summary>Explore this change</summary>

- **The main road** crosses the river on a concrete girder bridge or a riveted steel truss.
- **Each village lane** crosses on a different one of these: an old stone arch bridge with cutwaters and refuges, a farm's timber trestle, a Bailey panel bridge or a pontoon bridge. Every one of them carries a tank.
- **Footbridges**: away from the roads and fords, each half of the map gets a steel footbridge or a rope-and-plank suspension bridge. Infantry cross them like any bridge. Vehicles can't, so they go round by a road bridge.
- **Cover on the deck**: stone and concrete parapets, a truss's lower chords and a Bailey's panels stop bullets. Timber and rope rails don't.
- Which kind each crossing gets changes from one map to the next.

![A pontoon bridge, a steel footbridge with a squad crossing, a rope-and-plank suspension footbridge, and the concrete girder bridge](changelog/v2.5.0/many-kinds-of-bridge/more-bridges.jpg)

</details>

#### Rig a bridge now, blow it later

Engineers can lay the charges on a bridge and leave them ready, then you fire them the moment the enemy comes.

<details>
<summary>Explore this change</summary>

- **Rig bridge** (Shift+V) is on the engineers' command card. Click a bridge, and they lay the charges and pull back, but the bridge stays up.
- When the enemy comes, select engineers, press **Blow bridge** and click the rigged bridge. It goes two seconds later.
- Only your side knows the bridge is rigged, and only your side can fire it. The pointer shows RIGGED over it.
- This is how the AI commander holds its own rivers.

</details>

#### Rip rap on the river banks and the harbour

Banks where the water bites are armoured with loose quarry stone: the outside of the river's tight bends, round every bridge's ends, at the fords and along the shore by the harbour. It's rough going, and a man lying among the stones is harder to hit.

![The same bend in the browser version of the game](changelog/v2.5.0/rip-rap-on-the-banks/bend-browser.jpg)

| Before | After |
| --- | --- |
| ![Before: The outside of a bend in the river, armoured with stone from the water's edge up the bank](changelog/v2.5.0/rip-rap-on-the-banks/bend-before.jpg) | ![After: The outside of a bend in the river, armoured with stone from the water's edge up the bank](changelog/v2.5.0/rip-rap-on-the-banks/bend-after.jpg) |

*The outside of a bend in the river, armoured with stone from the water's edge up the bank*

| Before | After |
| --- | --- |
| ![Before: Stone round a bridge's ends on both banks, up to the deck and on under it](changelog/v2.5.0/rip-rap-on-the-banks/bridge-before.jpg) | ![After: Stone round a bridge's ends on both banks, up to the deck and on under it](changelog/v2.5.0/rip-rap-on-the-banks/bridge-after.jpg) |

*Stone round a bridge's ends on both banks, up to the deck and on under it*

| Before | After |
| --- | --- |
| ![Before: The shore either side of the harbour quay](changelog/v2.5.0/rip-rap-on-the-banks/harbour-before.jpg) | ![After: The shore either side of the harbour quay](changelog/v2.5.0/rip-rap-on-the-banks/harbour-after.jpg) |

*The shore either side of the harbour quay*

<details>
<summary>Explore this change</summary>

- **Where:** the outer bank of every tight bend, both ends of every bridge, both approaches of each ford, and some
  40 m of shore either side of the harbour quay - the places a real engineer would armour against the current and
  the waves.
- **What it looks like:** angular grey, ochre and dark stone, the biggest blocks at the waterline, dark and
  weed-stained where the water laps them, with the odd lump of broken concrete. At a bridge the stone runs up to the
  deck and on under it. Shell holes in the bank take the stones down with them, and no grass grows up through them.
- **Moving:** men cross it at about two thirds of their pace, and vehicles slower still (wheels worse than tracks);
  routes go round it where they can.
- **Cover:** lying down among the stones a man is harder to hit, and men looking for cover will go to ground there.
  Standing, they hide little. Hover over it to see "Rip rap" and its cover.

</details>

#### Men who remember the battle

Soldiers now make friends, remember what happened and talk about it later, harden or break over a fight, hesitate under fire, mourn their dead and sometimes show mercy, with a small mark over a man's head when he feels it.

<details>
<summary>Explore this change</summary>

- **Buddies:** men who talk in a quiet spell can become friends. A man goes for his wounded buddy under heavier
  fire, follows him through the door, shouts his name if he falls, and in the first quiet walks over and kneels
  by him a moment.
- **They remember:** first kills, men lost, rescues under fire, a grenade smothered, a negligent discharge, a shot
  deer, a house cleared - and bring it up in later chats ("Still can't believe Dorsey's gone." "Don't. Not now.").
- **A fight changes a man:** come through whole and he's a little steadier; lose friends and come out worn to the
  bone and something gives. Over a battle a nervous kid can harden into a steady soldier, and a steady one can
  break.
- **Small human moments:** a nervous man told to move out under heavy fire hesitates a beat ("Wait... okay.
  Going."), and a medic with a heart may patch up a wounded enemy once the shooting stops, who then holds his fire.
- **You can see what they feel:** a small mark floats over a man's head for a few seconds - a tear for grief, a
  start of fear, a chevron when he finds his nerve, a scribble when he's shaken, a cross for mercy.

</details>

#### Every soldier is his own man

Each soldier now has a background and a temper that shape what he says, how fear takes him, the risks he'll run and when he gives up, with hundreds of new lines for breaching, being hit, losing a friend and more.

<details>
<summary>Explore this change</summary>

- **Backgrounds:** farm boys, city kids, college grads, career soldiers, tradesmen and reservists on the Coalition's
  side; shepherds, street kids, students, old fighters, shopkeepers and villagers on the Rebels'. Each leans a man
  towards a temper: steady, brave, reckless, cautious, nervous or cold. Select one of your men to see who he is.
- **It shows in the fight:** steady men are slower to be pinned and shake it off sooner; nervous ones go to ground
  faster and give up sooner when left alone; brave and caring men run out for the wounded under heavier fire and
  are the ones who throw themselves on a grenade; cautious men take a longer breath before a door. Squads of
  steady men hold together longer, and drilled ones rally sooner.
- **A long fight wears men down:** being wounded and seeing friends killed beside them eats into their nerve until
  things go quiet again. A man's first kill stays with him, unless he's a career soldier or a cold one.
- **They talk like themselves:** new lines when stacking on a door, kicking it in, throwing the grenade in, going
  through and calling the room, when hit, when down, under shellfire, when a mate falls and after a kill - a nervous
  kid, a career sergeant and a cold-eyed one sound nothing alike, and the reservist thinks of his kids.
- **The things that really happen:** in a quiet spell a careless man may let a round off by accident and catch it
  from his sergeant, and a hunter, a reckless man or a cold one may take a shot at a deer, a hare, a rat or a bird
  in front of him.

</details>

#### Village dogs and cats

Villages and towns now have dogs and cats. Feed one and it starts to like you; feed it enough and it follows your man about, and stays by him if he falls.

<details>
<summary>Explore this change</summary>

- **They live there:** two to four dogs and cats round every village and town, wandering about, running from
  the shooting and from vehicles, and coming over to sit and look up at any man resting nearby.
- **Feed them:** your soldiers sometimes share their rations with one, the soft-hearted and the farm boys most
  of all. Playing as your own man, crouch beside one and hold still for a couple of seconds.
- **A friend for the war:** feed one enough and it follows that man everywhere, bolts when the shooting starts
  and comes back to him after. A heart shows over them both when it happens. If he's killed, it lies down by him.

</details>

### Improved

#### Every soldier moves like a rifleman

Machine gunners, anti-tank and anti-aircraft men, engineers, medics, mortarmen and commanders on both sides now use the same fully animated soldier as the riflemen, each in his side's camouflage and holding his own weapon, with his launcher, mortar or spade on his back.

![Closer: the Coalition (back) and Rebels (front), launchers and the spade on their backs, each with his own weapon.](changelog/v2.5.0/animated-men-in-every-role/lineup-close.jpg)

| Before | After |
| --- | --- |
| ![Before: Every kind of man on foot, Rebels in front and the Coalition behind.](changelog/v2.5.0/animated-men-in-every-role/lineup-before.jpg) | ![After: Every kind of man on foot, Rebels in front and the Coalition behind.](changelog/v2.5.0/animated-men-in-every-role/lineup-after.jpg) |

*Every kind of man on foot, Rebels in front and the Coalition behind.*

<details>
<summary>Explore this change</summary>

- **What you'll notice:** a squad no longer mixes smoothly animated riflemen with stiffer, differently built
  specialists. Every man on foot walks, crouches, goes prone, reloads and throws with the same captured motion.
- **Each keeps his job's kit:** the machine gunners carry their M249 or PKM, the Rebels their AKs, the anti-tank
  and anti-aircraft men their launchers on their backs (swung onto the shoulder to fire), the engineers their
  spades and the medics their aid packs and armbands.
- **Not yet:** vehicle crews, stretcher bearers and the drone operator keep their old models, and men far off in
  the distance are still drawn from the simpler model.

</details>

#### IFV cannon rounds burst like 25 mm shells, not mortar bombs

The high-explosive rounds of IFVs, attack helicopters, gunboats and the ZU-23 used to go off as little orange fireballs under tall clouds, so a burst looked like a mortar barrage. Each round is now a crack: a hard white flash, a black puff, fragments and a short fan of earth.

![A 25 mm burst walking across a field, as it lands (top) and a second later (bottom): orange fireballs and a wall of tall clouds before (left); white flashes, black puffs and thrown earth now (right)](changelog/v2.5.0/autocannon-bursts/bursts-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Autocannon bursts:** the high-explosive rounds of the IFVs' 30 mm guns, the attack helicopter's chain gun, the gunboats' 25 mm and the twin 23 mm each
  went off as a small shell burst with its own fireball and cauliflower cloud, far bigger than a few dozen grams of
  explosive makes. Now each is a sharp crack with a flash too brief to see more than once, a tight black puff that
  greys as it drifts, fragments spraying out low, a short fan of earth and a scorched scrape in the grass. A round
  that bursts in the air (on a man, or programmed over a trench) is the black puff and its fragments alone. What the
  rounds do is unchanged.

</details>

#### Open ground and water are cheaper to draw

Level ground needs fewer texture samples, and rivers and ponds use a lighter mesh. Distant sea sections can be skipped when they are off screen.

<details>
<summary>Explore this change</summary>

On the seeded naval map, the mesh for sunlight on the shallows fell from 4,008 triangles to 264 while covering exactly the same shoreline cells. In a separate software-rendered test with three quarters of the screen showing level terrain, median terrain material rendering time fell from 35.42 ms to 32.99 ms.

</details>

#### An attack plane's gun run tears up the ground

The 30 mm rounds of an A-10 or Wipeout gun run no longer burst like a string of grenades. Each one throws a white spark and a spike of earth, the burst walks across the ground, and it leaves a long low wall of dust drifting off.

![An A-10's burst as it lands (top) and four seconds later (bottom): orange fireballs and a row of round clouds before (left); a running line of sparks and earth spikes now, leaving a long low dust wall (right)](changelog/v2.5.0/cannon-run-strikes/strafe-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Gun runs:** each 30 mm round from an attack plane's cannon used to go off as a little orange fireball with its own
  round cloud. Real ones don't: a round goes into the ground and throws a thin spike of earth straight back up, with a
  white spark from its incendiary or small charge, grit and clods flying, and now and then a round skipping away. A
  burst now runs across the ground as a zipper of sparks and spikes, and its dust merges into one long, low brown wall
  that hangs for ten seconds or more as the wind takes it. What the burst does to anything it hits is unchanged.

</details>

#### Smoother frame rate on large maps

The squad roster, unit symbols and minimap cost about half as much to draw, and late or ruined building pieces merge into fewer draw calls.

<details>
<summary>Explore this change</summary>

In paired runs on a 2 km map with 500 units (RTX 3090, 1080p, High), the frame rate rose from 19.8 to about 25.8 FPS and median frame time fell from 45 ms to 35 ms. Draw calls fell from about 9,260 to about 7,200. On a 3 km map the frame rate rose from 20.8 to 22.7 FPS and the slowest 1% of frames fell from 120 ms to 81 ms.

The roster no longer scans every soldier for every squad, squad symbols and group pips are built without temporary arrays, and the minimap only rebakes when a building is added or removed instead of walking every structure every few seconds. Together these fell from about 3.9 ms to 2.2 ms per frame at 2 km. The minimap's view outline no longer traces four rays across the terrain every frame, which took its drawing from about 1.5 ms to 0.6 ms per frame. Wall and rubble pieces that arrive after their area has been merged now merge into a further block instead of drawing one by one. A wall holed in a fight used to stay out of its block for good, drawing fifteen to twenty parts on its own; once it has been left alone for 15 seconds it merges again, which in three further paired runs at 2 km (1080p) took draw calls from about 9,150 to 7,780 and the frame rate from 19.2 to 21.1 FPS.

The benchmark can now count draw calls by owner with `--draw-census`, and its report splits draw calls into scene, shadow and interface passes.

Merged scenery and vehicle crews no longer copy their materials by asking the graphics driver for every setting's default. With rendering on its own thread, those questions stalled the game about 1,100 times in a 2 km battle. Wrecks and parked cars, copied from a stocked vehicle model, are now copied without those questions too.

</details>

#### Smoother big battles when the ground changes

When shells, wrecks, fires and new walls change the ground, the route planner now catches up a little each tick instead of all at once, so it no longer causes stutters. Men waiting for a route get one sooner, and sight lines through smoke are cheaper to check.

<details>
<summary>Explore this change</summary>

- **No more repair stutters:** when the ground changes, the route planner works out again how to cross each 16 m patch
  of the map that changed. It used to do a whole patch, and its four neighbours, in one go, with hundreds of small
  searches. In a 500-unit battle on a 2 km map, that could take 20 ms in a single tick. Now one native search does the
  work, and the repair is split into small steps spread over the following ticks. A patch that changes again partway
  through just carries on from where it is. The worst tick spent on repairs drops from about 20 ms to about 4 ms, and
  the average from about 1.2 ms to 0.8 ms. Routes still fit the ground exactly.
- **Shorter waits for a route:** when lots of men are ordered off at once, the planner now works out up to 16 routes a
  tick instead of 4. Time spent standing still waiting for a route is halved.
- **Smoke:** in a smoky fight most sight lines are blocked by the same smoke screen, so that cloud is now checked
  first. What each soldier can see is unchanged.

</details>

#### A lighter fire support panel

The fire support list spends less CPU time updating during a battle. Rows update their colors when a mission becomes ready or goes back on cooldown.

<details>
<summary>Explore this change</summary>

With 14 missions split evenly between ready and cooling down, CPU time per
panel update fell from 0.54 ms to 0.05 ms in a headless Godot 4.7.2 benchmark.

</details>

#### Fortifications draw lighter from afar

FOBs, gun nests, the AT post, sandbag walls and wire now switch to a lighter model in the distance, as vehicles and the town already did, so a line of works costs far less to draw.

<details>
<summary>Explore this change</summary>

- A side's own works used to draw every sandbag and strand of wire at any distance: a FOB alone is about 250,000 triangles. From 120 m out they now draw as one simplified model, the sandbags have lighter versions of their own, and concertina wire fades out past 150 m.
- Measured on the defensive works range at 1440p High: zoomed out, the frame drew 88% fewer triangles in view and 87% fewer in the shadows. Close in, 20% fewer in view and 43% fewer in the shadows.

</details>

#### Shadows cost a fraction of what they did

The ground no longer works out its colour while drawing the sun's shadow map, about 4 ms less a frame on High: shadows went from 4.5 ms to 0.75 ms.

<details>
<summary>Explore this change</summary>

- **Shadows look exactly the same.** The ground was colouring every pixel of itself again for each slice of the sun's shadow map, though a shadow map keeps only where the ground is. It now does only the trench cut there and skips the colour.
- **About 4 ms less a frame** on the graphics card over the town in an AI battle at 1920x1080 on High, on an RTX 3090: the whole cost of shadows fell from 4.5 ms to 0.75 ms. Medium, which draws the same four shadow slices, saves about as much.

</details>

#### Lowland ground costs less to draw

Where turf hides every stone, the ground no longer reads the rock and scree textures it would mix away, about 0.3-0.7 ms a frame over a lowland battle.

<details>
<summary>Explore this change</summary>

- **The ground looks exactly the same.** On meadow and farmland where no rock can show through, no talus lies and no snow can settle, the ground shader now skips the eight texture reads (more on a slope) for the bare rock and scree it would mix away. Rocky hillsides, snow and the mountains draw as before.
- **0.3 to 0.7 ms less a frame** on the graphics card over the town in an AI battle at 1920x1080 on High, on an RTX 3090 (median 0.28 ms, fastest tenth 0.73 ms). Looking at the mountains it costs the same as before.

</details>

#### High graphics runs 3 ms a frame faster

The High preset keeps models at full detail out to Medium distance instead of Far, which frees about 3 ms a frame for the same view.

![The hills and the far side of the town at Medium: the ground keeps its fine detail](changelog/v2.5.0/high-detail-medium/detail.jpg)

| Before | After |
| --- | --- |
| ![Before: The same view on High with View distance / detail at Far (before) and Medium (after)](changelog/v2.5.0/high-detail-medium/before.jpg) | ![After: The same view on High with View distance / detail at Far (before) and Medium (after)](changelog/v2.5.0/high-detail-medium/after.jpg) |

*The same view on High with View distance / detail at Far (before) and Medium (after)*

<details>
<summary>Explore this change</summary>

- **High now sets View distance / detail to Medium**, as Medium does. Ultra and Cinematic keep Far.
- **3 ms less a frame** on the graphics card (23.4 to 20.3 ms), over the town in an AI battle at 1920x1080 on an RTX 3090.
- Far models swap to their simpler shapes a little sooner, and the far range for wildlife is shorter. The ground's fine detail and the distant forests stay.
- Already playing on High? Your saved settings keep Far. Pick the High preset again, or set View distance / detail to Medium, to get the saving.

</details>

#### Cheaper shadows on Medium and High

Below Ultra the sun's shadow cascades no longer fade into one another, which saves about 0.6 ms a frame.

<details>
<summary>Explore this change</summary>

- **On Medium and High** the sun's shadows switch from one level of detail to the next at a line, instead of fading over a band where both were filtered. Ultra and Cinematic still blend.
- **0.6 ms less a frame** on the graphics card (23.78 to 23.18 ms), over the town in an AI battle at 1920x1080 on High, on an RTX 3090.

</details>

#### Cheaper soft shadows on Medium and High

Below Ultra the sun's shadows no longer widen with distance from what casts them, which saves about 0.8 ms a frame.

<details>
<summary>Explore this change</summary>

- **Shadows on Medium and High** keep the same soft edge all along, instead of sharpening at the foot of a wall or a soldier and spreading further out. Ultra and Cinematic still spread them.
- **0.8 ms less a frame** on the graphics card (23.00 to 22.19 ms), over the town in an AI battle at 1920x1080 on High, on an RTX 3090.

</details>

#### Hosted battles merge their scenery as quickly as joined ones

The player hosting a battle no longer draws towns and woods piece by piece for the first minute or more: houses, walls and trees join their merged blocks almost at once, as they already did for everyone who joins.

<details>
<summary>Explore this change</summary>

A host builds the whole battlefield before its view exists, so every house wall, floor and tree used to be read back from the graphics card before it could be merged into its block. Seed 3's town took the best part of a minute and a half of merging, a little each frame. Until a block was merged, every piece in it was drawn on its own, several times over for the shadows. Now a host keeps each piece's triangles while it builds it, as a joining player's game does, and the same merging takes about two seconds.

- One minute into an AI-vs-AI battle seed 3, viewed low over the town: 68 to 72 blocks were still waiting to be merged before, and none are now.
- Shadow draw calls fell from about 3,300 to about 1,900, and visible draw calls from about 3,800 to about 3,200.
- Loading takes as long as before. A host holds about 200 MB more memory, for pieces it never merges.
- Merged scenery read back from the graphics card no longer goes through a script loop over every corner.

</details>

#### Idle soldiers cost less, and the tutorial's farm can be skipped

Men with nothing happening round them do their between-shots work half as often, so big battles with quiet stretches of front run lighter. Anything at all puts them straight back to full speed.

<details>
<summary>Explore this change</summary>

- A man at a halt with no enemy seen, no fire near him and his squad out of contact now does his posture, weapon and facing work every sixth tick, not every third. A round past him, his squad making contact, a target or a move order puts him back on every tick at once.
- Measured with 480 soldiers holding their ground on a 2 km map: soldiers' time per tick fell from 11.1 to 10.2 ms (faster in 5 of 6 paired runs). In a full firefight few men are idle, so little changes there.
- First Command: taking your squads on past the farm, leaving what's left of its picket behind you, now counts as clearing it, as going past the wall already counts as reaching it. Before, the tutorial could wait for the picket forever.

</details>

#### Faster sight checks in large battles

Large battles spend less time finding contacts and updating the fog of war as troops move.

<details>
<summary>Explore this change</summary>

In a seeded 600-soldier battle using the GDScript simulation, the median simulation tick fell from 26.4 to 21.8 ms and the 95th percentile fell from 38.5 to 32.4 ms. The final unit states and battle reports matched. In a separate 256-observer test, refreshing the terrain fog mask as troops moved took 32 ms at the median, down from 62 ms, with identical visibility on all twelve snapshots. Both tests measured CPU work in headless Godot 4.7.2.

</details>

#### Lighter shadows, scorch marks and distant ground on big maps

Shadows of buildings and trees draw fewer triangles, scorched grass no longer re-sends the whole map's scorch marks to the graphics card after every blast, and far-off ground draws in larger pieces. 3 km battles run a little smoother.

<details>
<summary>Explore this change</summary>

- **Shadows:** buildings, walls and trees cast their shadows from simpler shapes. That cuts about 1.7 to 2 million triangles a frame in a big battle, and the shadows look the same.
- **Scorch marks:** blackened grass round shell holes is now updated only in the area each blast touches. Before, a 3 km map sent all 19 MB of its scorch marks to the graphics card on every frame a shell landed.
- **Distant ground:** far-off terrain draws in blocks of sixteen pieces. Looking towards the horizon, that's about a tenth fewer draw calls.
- Measured on an RTX 3090 at 1080p, with 480 soldiers and 20 vehicles fighting on a 3 km map: 16.4 to 17.2 frames a second on average, and the slowest 5% of frames went from 134 ms to 119 ms. On 2 km maps the frame rate is unchanged.

</details>

#### Big firefights run lighter

In a battle of five hundred men, the soldiers' share of each simulation tick is about a tenth smaller, and the worst hitches are shorter, so orders and reactions keep up better when the whole front is firing.

<details>
<summary>Explore this change</summary>

- Men waiting in a fight, with nobody in their own sights, no enemy close by and nothing cracking past them, do their between-shots work every other tick. The moment a target shows, a round comes close or they are told to fire, they are back on every tick.
- Sight lines through smoke are now recognised as closed before anything else is checked. In a big firefight most closed sight lines are smoke, so this saves a lot of work, and who can see whom is exactly as before.
- Measured with 480 soldiers and 20 vehicles fighting on a 2 km map: soldiers' time per tick fell from 30.2 to 26.9 ms, and the median tick from 40.4 to 36.4 ms.

</details>

#### Vehicles and weather cost less in big battles

Tanks and other vehicles spend less time picking targets and checking the way ahead. Vehicles off the screen stop animating parts nobody can see, and the drifting mist and smoke cost the same at any frame rate.

<details>
<summary>Explore this change</summary>

- **Vehicle crews pick targets faster.** They check the likeliest targets first and only a handful at each look. A target that was hidden a moment ago gets checked again a second later.
- **Driving checks are cheaper.** Checking whether the road ahead is clear now skips the water lookup on dry ground.
- **Vehicles off the screen** (or hidden in the fog of war) stop moving their gun barrels, suspension, wheels and aerials until they come back into view. Their position, sound, dust and fire still update.
- **Mist, rain, dust and smoke** used to update every few frames, so a faster computer did more of that work. They now update on a fixed schedule.

In a 480-soldier, 20-vehicle battle, measured as paired runs against the previous build on the same seed:

| What | Before | After |
| --- | --- | --- |
| Vehicle simulation, per tick (3 pairs) | 3.8 ms | 2.7 ms |
| Whole simulation tick, 95th percentile (3 pairs) | 67 ms | 60 ms |
| Vehicle visuals, per frame (3 pairs, software-rendered) | 1.7 ms | 0.86 ms |
| Weather and smoke, per frame at 60 FPS | 0.50 ms | 0.15 ms |
| Weather and smoke, per frame at 144 FPS | 0.47 ms | 0.07 ms |

</details>

#### The menu opens without loading vehicle sounds

The title menu skips loading six vehicle recordings. Each sound loads the first time it is needed and is reused for the rest of the session.

#### The end of the loading screen wastes less of each frame

While the last of the scenery in view was being built, each frame of the loading screen did about half the work it could. It now does a full frame's worth, and the Rebel headquarters' sandbag walls are made while you're in the menu.

<details>
<summary>Explore this change</summary>

- A loading frame splits its time between bringing the battlefield in and building the scenery in view. Once
  everything had arrived, the first half had nothing left to do, but the scenery still got only its own half.
  It now takes both: on the computer measured, the last step of the load took 17 frames where it took 24.
- The Rebels' headquarters is walled with runs of sandbags, some eighty bags joined into each. Making them
  was an eighth of a second of the first battle's loading screen; the menu now makes them in the background.

</details>

#### Squad and vehicle symbols are cheaper to draw

The map symbols over squads and vehicles, and the strength pips under them, are now drawn together in a few batches instead of one at a time, which trims the interface's draw calls a little on a big battle's tactical map.

<details>
<summary>Explore this change</summary>

- Every symbol of a kind on screen goes to the graphics card in one batch, and every strength pip in another.
- They look exactly as before. On a 480-soldier tactical map the interface's draw calls fell from 707 to 674.

</details>

#### Coalition gunners in modern kit

The Coalition's machine gunners, engineers and anti-tank men now wear the same modern kit as their riflemen: a plate carrier over a slate combat uniform, knee pads and a helmet, instead of a padded armour suit with shoulder and shin guards.

![From behind: the plate carrier's back panel and cummerbund, the radio on the belt.](changelog/v2.5.0/modern-coalition-kit/gunners-back.jpg)

| Before | After |
| --- | --- |
| ![Before: A machine gunner, an engineer and an anti-tank specialist in the Field Manual.](changelog/v2.5.0/modern-coalition-kit/gunners-before.jpg) | ![After: A machine gunner, an engineer and an anti-tank specialist in the Field Manual.](changelog/v2.5.0/modern-coalition-kit/gunners-after.jpg) |

*A machine gunner, an engineer and an anti-tank specialist in the Field Manual.*

<details>
<summary>Explore this change</summary>

- **What you'll notice:** the support men in a Coalition squad now look like they belong with the riflemen: a
  square-cut plate carrier with magazine pouches and a cummerbund, a belt with its pouches, a dump pouch on the
  thigh and knee pads. The shoulder pads, shin guards, armoured belly and high collar are gone.
- **Heads:** most wear a helmet with a radio headset; some have goggles on the helmet, and a few behind the line
  have swapped it for a field cap.
- The Rebels' look is unchanged.

</details>

#### Mountain clouds are cheaper to draw

Mountain cloud banks skip lighting work in clear air, reducing the cost of drawing a mountainous horizon.

<details>
<summary>Explore this change</summary>

In a 640×360 software-rendered view of one Ultra-quality cloud bank, median render time went from 43.64 ms to 36.72 ms on Forward+ and 25.11 ms to 17.11 ms on Compatibility. Both images matched pixel for pixel.

</details>

#### Sandbags in earthy colours

Sandbag walls no longer look like orange and white sweets: every side's bags are now in muted coyote, hessian, olive and faded sack colours, dusted with the earth they were filled from.

![The same wall in the whole view, with the Rebel cell manning the field wall beside it.](changelog/v2.5.0/muted-sandbags/sandbags-view.jpg)

| Before | After |
| --- | --- |
| ![Before: A Rebel sandbag wall beside a field wall, close up.](changelog/v2.5.0/muted-sandbags/sandbags-before.jpg) | ![After: A Rebel sandbag wall beside a field wall, close up.](changelog/v2.5.0/muted-sandbags/sandbags-after.jpg) |

*A Rebel sandbag wall beside a field wall, close up.*

<details>
<summary>Explore this change</summary>

- **What you'll notice:** sandbag walls sit with the stone walls and the ground round them instead of standing out
  in bright orange, white and mint.
- **Still a patchwork:** each side keeps its own mix (the Coalition's coyote and olive, the Rebels' hessian, feed
  sacks and surplus), just weathered and close in tone.
- **Dustier low down:** the lower courses carry more of the ground's dust than the top.

</details>

#### Smoother frames in big battles

The game now draws each frame on a separate thread, alongside the battle's scripts instead of after them. In a 480-man battle at 1440p, frames came about 40% faster on an RTX 3090 and i9-11900K.

<details>
<summary>Explore this change</summary>

Until now every frame ran the game's scripts and then drew the scene, one after the other, on the same thread. Drawing took about 9 ms of a 30 ms frame in a large battle. It now runs on a thread of its own and overlaps the next frame's work. Some places that read values back from the renderer, and so made the game wait for it, now keep those values themselves. In paired runs on the same PC (480 soldiers and 20 vehicles, 2 km map, High preset, 2560x1440), the median frame fell from about 37 ms to 21 ms. The browser version keeps drawing as before.

</details>

#### Lighter water on maps without rivers

On riverless maps, ponds and coastlines skip a 2 MiB river-current texture and its lookup for each water pixel.

#### Men and vehicles stand on the ground

A soft shade now gathers on the ground round every soldier's boots and under every vehicle's hull, so from the command height a squad stands on the field instead of floating over it, and a tank sits in its own shade.

![Without (left) and with (right): at dusk, close up (where it is faint and a man's own shadow does the work), and the browser version.](changelog/v2.5.0/shade-under-men-and-vehicles/more-views.jpg)

| Before | After |
| --- | --- |
| ![Before: Riflemen crossing a field from the usual command height (a 2x crop): each now stands in a soft pool of shade.](changelog/v2.5.0/shade-under-men-and-vehicles/men-day-before.jpg) | ![After: Riflemen crossing a field from the usual command height (a 2x crop): each now stands in a soft pool of shade.](changelog/v2.5.0/shade-under-men-and-vehicles/men-day-after.jpg) |

*Riflemen crossing a field from the usual command height (a 2x crop): each now stands in a soft pool of shade.*

| Before | After |
| --- | --- |
| ![Before: Tanks and a fire team from the command height: the hulls sit in a soft shade on the ground round them.](changelog/v2.5.0/shade-under-men-and-vehicles/tanks-day-before.jpg) | ![After: Tanks and a fire team from the command height: the hulls sit in a soft shade on the ground round them.](changelog/v2.5.0/shade-under-men-and-vehicles/tanks-day-after.jpg) |

*Tanks and a fire team from the command height: the hulls sit in a soft shade on the ground round them.*

| Before | After |
| --- | --- |
| ![Before: A raid forming up on a road at night (a 2x crop): the men on the verge stand in their shade under the moonlight.](changelog/v2.5.0/shade-under-men-and-vehicles/night-before.jpg) | ![After: A raid forming up on a road at night (a 2x crop): the men on the verge stand in their shade under the moonlight.](changelog/v2.5.0/shade-under-men-and-vehicles/night-after.jpg) |

*A raid forming up on a road at night (a 2x crop): the men on the verge stand in their shade under the moonlight.*

<details>
<summary>Explore this change</summary>

- **What you'll notice:** from the usual command height, the ground darkens softly round each man's feet and round
  a vehicle's hull, as the sky's light is shut out where something stands close over it. Men and vehicles read as
  standing on the field, and a squad stands apart from the mottled grass and stones round it.
- **Subtle up close:** it is strongest from the command height and fades as you zoom in, where a man's own shadow
  is plenty. A man lying down casts a longer shade along his body.
- **It's part of the ground**, on fields, roads and the town's streets and square, so nothing covers it and it
  never flickers.
- **It gives nothing away:** only men and vehicles you can see cast it. A soldier hidden by the fog of war, inside a
  house or in a vehicle casts none.
- Works the same in the browser version, and costs the graphics card nothing measurable.

</details>

#### Shorter first launch on Windows and Linux

The game's shaders now ship ready-compiled with the Windows and Linux downloads, so the first launch after installing or updating spends less time preparing graphics before the menu.

<details>
<summary>Explore this change</summary>

- The engine's own shaders and the game's shader files come compiled in the download, so the first start after
  installing or updating is quicker.
- Nothing changes in how the game looks or how fast it runs once loaded.

</details>

#### A second less on the loading screen

A battle's loading screen was spending a second and more on work that could be done in bulk, on another processor core, or while you were still in the menu. It now is.

<details>
<summary>Explore this change</summary>

On the computer measured, the same 1 km battle loaded four times each way took 11.3 to 12.1 seconds before and
9.7 to 11.1 after: about a second and a half less on average.

- The beds of the rivers and the sea were written into the ground's height map one point at a time, most of
  a million of them, while the rest of the load waited: nine tenths of a second. They're now written in one go.
- The town's streets and the stones along the river banks were each worked out in a single long frame, half
  a second and four tenths. Both are now worked out on another core while the ground is being shaped.
- Your copy of the game now answers the simulation every few milliseconds while it builds the battlefield's
  buildings and trees, rather than once a frame, so they arrive as fast as they can be built.
- The menu already prepares some of what every battle needs while you choose one. It now also puts together
  the ground's materials and the streets', and builds the model each kind of soldier is drawn from at a
  distance: six tenths of a second that used to come after you pressed Start.

</details>

#### Tell the sides apart from the command height

From the usual command height each side's men now catch a little of one quiet colour, cool steel on the Coalition and warm sand on the Rebels, so you can tell whose squad is whose without reading the markers.

![The whole view at the default zoom: the Rebels behind their wall at the top, the Coalition squad at the bottom.](changelog/v2.5.0/sides-read-from-afar/field-after.jpg)

| Before | After |
| --- | --- |
| ![Before: A Rebel cell behind a wall (top) and a Coalition rifle squad advancing (bottom), from the usual command height (a 4x crop).](changelog/v2.5.0/sides-read-from-afar/men-before.jpg) | ![After: A Rebel cell behind a wall (top) and a Coalition rifle squad advancing (bottom), from the usual command height (a 4x crop).](changelog/v2.5.0/sides-read-from-afar/men-after.jpg) |

*A Rebel cell behind a wall (top) and a Coalition rifle squad advancing (bottom), from the usual command height (a 4x crop).*

<details>
<summary>Explore this change</summary>

- **What you'll notice:** zoomed out to the usual command height, Coalition men pick up a cool steel tone on their
  helmets, shoulders and packs, and Rebels a warm sand one, as if a different light lay on each side.
- **Only from afar:** it fades in between about 25 and 75 metres from the camera. Zoom in and every man is in his
  own colours.
- **Still their own kit:** the tone follows each man's light and shade, so straps and pouches stay darker than the
  jacket under them, and nothing glows.

</details>

#### Bangs arrive when their sound does, and rounds crack past you

A shell bursting a few hundred metres away now flashes first and is heard most of a second later, big bangs still rumble in from a kilometre or two off, and rounds passing close by crack overhead before the shot is heard. Blasts shake the view smoothly, harder for a heavy shell, and the jolt arrives with the bang.

<details>
<summary>Explore this change</summary>

- **Sound travels:** every bang used to be heard the instant it went off, however far away. Now it arrives at the
  speed of sound, measured from the ground you're looking at: a shell 300 m off flashes, then thuds most of a second
  later. Anything within 25 m is still immediate.
- **Distant thunder:** heavy shells, bombs and cannon fell silent past 300 m. Now they roll in from a kilometre or
  two away as a muffled thump that echoes off the hills, so you can hear a battle going on over the ridge.
- **Near misses:** zoomed in close, or looking through a soldier's eyes, rifle and machine-gun rounds passing within
  a few metres crack overhead before you hear the gun that fired them.
- **Camera shake:** blasts rock the view smoothly with a little roll instead of making it flicker. A grenade nudges
  it, a heavy shell close by throws it about, the jolt arrives with the bang rather than the flash, and it looks the
  same at every zoom. The Camera shake setting still turns it off.

</details>

#### Star shells hang under a real parachute

An illumination flare's parachute no longer burns to a flat white disc, and its smoke no longer glows as one white rope: the canopy glows in the charge's light with its gores showing, and the smoke blazes beside the charge and dims up the column.

![A star shell 25 m up, half a minute into its burn: a white disc and a white rope before (left); the sewn canopy and its shroud lines, the smoke lit from the charge, now (right)](changelog/v2.5.0/star-shell-canopy/canopy-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Star shells:** the parachute over an illumination flare used to burn to a flat white disc in its own light, and
  the smoke it trails glowed white all along as a thick rope. The canopy now glows as cloth lit from the charge
  under it, brightest at the crown, with the seams between its gores showing; the smoke blazes beside the charge
  and dims to grey up the column, as its light really falls away. Its shroud lines no longer flicker into dashes.
- **Dust under a flare:** dust and smoke under a star shell no longer blaze pure white; they're lit like the
  ground round them. The flare's own smoke hangs longer, a column standing over where it's come down.

![The same flare from further off: its smoke now stands over its path as a long column](changelog/v2.5.0/star-shell-canopy/flare-before-after.jpg)

![A convoy under an illumination flare: its dust blazed pure white before (left), lit like the ground round it now (right)](changelog/v2.5.0/star-shell-canopy/flare-dust-before-after.jpg)

</details>

#### Waders and the swash

Sanderlings work along the beach at the water's edge, running down the sand after each wave and up again ahead of the next. The waves themselves now run up the sand in rounded tongues behind a thin line of froth.

[Watch: Sanderlings at the edge of the swash, with a crab or two higher up the sand](https://web-production-5a4c1.up.railway.app/changelog/#v2.5.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.5.0/waders-and-the-swash/sanderlings.webm))

| Before | After |
| --- | --- |
| ![Before: A wave running up the beach: its edge was a white outline with straight sides, and is now a line of froth that follows the water.](changelog/v2.5.0/waders-and-the-swash/swash-before.jpg) | ![After: A wave running up the beach: its edge was a white outline with straight sides, and is now a line of froth that follows the water.](changelog/v2.5.0/waders-and-the-swash/swash-after.jpg) |

*A wave running up the beach: its edge was a white outline with straight sides, and is now a line of froth that follows the water.*

| Before | After |
| --- | --- |
| ![Before: The tide line's weed lay in flat dark lumps, and is now tangles of straps.](changelog/v2.5.0/waders-and-the-swash/beach-before.jpg) | ![After: The tide line's weed lay in flat dark lumps, and is now tangles of straps.](changelog/v2.5.0/waders-and-the-swash/beach-after.jpg) |

*The tide line's weed lay in flat dark lumps, and is now tangles of straps.*

<details>
<summary>Explore this change</summary>

- **Sanderlings:** where there is a beach, a small flock of pale wading birds keeps to the very edge of the
  water. They follow each wave down the sand as it draws back, stab at what it uncovered, and run up again
  just ahead of the next. Come near and they fly off like any other flock. They come with the Wildlife setting.
- **The swash:** a wave used to flood the sand in blocks with straight sides, outlined in white. It now
  comes up as a wedge, in rounded tongues, with a thin broken line of froth along its edge that fades as the
  water drains away.
- **The tide line:** its weed is tangles of straps thrown out over the sand, where it was flattened lumps.
- Duckweed on ponds is a little darker.

</details>

#### Homepage footage loads as you scroll

The website now fetches posters as you approach each clip and pauses footage when you scroll past it.

<details>
<summary>Explore this change</summary>

On a fresh 1280×720 desktop Chromium visit, the homepage requested two footage posters totaling 234 KB before scrolling. The previous version requested six totaling 569 KB. Returning to a clip keeps its place.

</details>

#### No more stutter when a vehicle is knocked out

A destroyed vehicle's wreck is now built over several frames instead of one, and distant soldiers are handed to the renderer in one batch. In a 480-man battle, the slowest 1% of frames fell from about 170 ms to about 90 ms.

<details>
<summary>Explore this change</summary>

Each time a vehicle was knocked out, the game built the model of her wreck in a single frame: 75-160 ms on an i9-11900K, a visible stutter every time a tank or BTR went up. The wreck is now built a few milliseconds at a time over the following frames, and the vehicle's own model stands in for it meanwhile, under the explosion and the smoke. Distant soldiers are also sent to the renderer in one call for each group of men rather than one call for each man, which saves about 0.7 ms every frame in a big battle and removes an occasional wait on the render thread. The benchmark report now lists the slowest frames of a run and what each one spent its time on.

</details>

### Fixed

#### Anti-aircraft guns no longer trip over aircraft that have left

A gun vehicle looking for a support aircraft overhead skips one that was just shot down or flew home, instead of stopping its search there.

<details>
<summary>Explore this change</summary>

- When a support aircraft was shot down or left between the air defence's checks, an anti-aircraft gun scanning for targets could stop its search on it and miss the aircraft still overhead. It now drops the one that's gone and keeps looking.

</details>

#### Troops turn off when the bridge ahead is blown

Men and vehicles already on their way over a bridge that is brought down plan another way at once, instead of carrying on to the brink and getting stuck there.

<details>
<summary>Explore this change</summary>

- When a bridge goes down, everyone whose route ran over it hears straight away and heads for the next crossing. If there isn't one, they stop where they are.
- Before, a vehicle drove on to the end of the broken bridge and sat there for a few seconds before it worked out that the way was gone.

</details>

#### Vehicle dust shows in the browser

In the browser a vehicle's dust plume now reads as clearly against the road as it does in the desktop game.

![Closer in: the dust thrown up behind each vehicle hangs over the road in the browser too](changelog/v2.5.0/browser-vehicle-dust/detail.jpg)

| Before | After |
| --- | --- |
| ![Before: A convoy on a dirt road in the browser: a dust trail along the road behind it, where before it barely showed.](changelog/v2.5.0/browser-vehicle-dust/before.jpg) | ![After: A convoy on a dirt road in the browser: a dust trail along the road behind it, where before it barely showed.](changelog/v2.5.0/browser-vehicle-dust/after.jpg) |

*A convoy on a dirt road in the browser: a dust trail along the road behind it, where before it barely showed.*

<details>
<summary>Explore this change</summary>

- **Dust you can see in the browser:** the browser draws its graphics differently, and there the dust plume behind
  a moving vehicle came out so thin it almost vanished against a dirt road. It's now given more body there, so a
  column on the move leaves the same trail of dust as in the desktop game.

</details>

#### Helicopters you fly yourself can take off

At a helicopter's controls on the ground, the climb key now lifts her off. Before, the keys worked as a car's until she was already 3 m up, so she never left the ground.

<details>
<summary>Explore this change</summary>

Sitting on a pad or in a field, a helicopter with a player at the controls now answers the flying keys from the start: hold Climb (Space or Shift) and, once the rotor is up to speed, she lifts straight off. The controls card, the speed readout and the hover-hold key treat her as an aircraft on the ground too, not only once she is flying.

</details>

#### Click anywhere on a building to select it

A building is now picked by everything drawn of it, roof, aerials and scaffolding included, not just its walls and footprint. Men standing behind a building no longer take the click meant for it.

<details>
<summary>Explore this change</summary>

- **The whole building:** each building is picked by a plain box fitted round its model as it stands, rising with it
  while it's being built. Clicks on a bunker's roof, a medic tent's canvas or the top of the HQ used to miss; on the
  showroom's buildings every pixel drawn now selects the building, where a bunker took only two clicks in three.
- **Men behind it:** a soldier or vehicle hidden behind the building the cursor is on no longer wins the click. Men
  in front of it, or in its yard, still do.
- The box is only for the cursor: it doesn't change cover, collisions or how vehicles drive round buildings.

</details>

#### Trucks and vehicles stop getting stuck

Supply trucks are smaller and drive round FOBs instead of through them. Every vehicle that gets hung up now backs off and finds another way, and a route the planner used to lose is found.

![The new supply truck, in Coalition and Rebel colours](changelog/v2.5.0/supply-trucks-stop-getting-stuck/supply-truck.jpg)

<details>
<summary>Explore this change</summary>

- **Smaller trucks:** the supply convoy now runs a seven-metre, canvas-covered M35 in each side's colours instead of
  the ten-metre HEMTT and the eight-metre Zamak, and it collides at the size it's drawn.
- **Round FOBs, not through them:** a truck bound for a FOB further up the chain used to drive straight through the
  FOBs on the way. It now drives round them.
- **No more wedged trucks:** a truck that gets nowhere for a few seconds backs off and finds its own way round to
  where its road was going. One that pulls up against its FOB or depot counts as there.
- **Blocked roads are reported:** when a wreck leaves no way through, you're told the road is blocked and where, so
  you can clear it.
- **Every vehicle keeps out of walls:** cars, trucks and APCs no longer drive partway into FOBs, depots, wrecks and
  other buildings when they turn near them. A vehicle that a blast pushes up against a building can drive away again.
- **No vehicle stays stuck:** one that keeps getting hung up in the same spot scrapes past what it's caught on. One
  that shunts back and forth without getting any closer (a three-point turn that never comes out) backs off and
  plans again. One that's told there's no way to where it's going keeps looking instead of giving the order up.
- **Routes that went missing:** some moves (often from a factory in a walled corner) got no route at all, though a
  way existed, so the vehicle never set off. Long moves across the map could be refused when a building had gone
  up on the way. The planner now finds them. This also helps soldiers.

</details>

#### Tank guns hit the men you put the sight on

Driving a tank by hand, the main gun and the machine gun now land where the crosshair is, from every view. Before, from the hatch or from outside they fired a metre or more under it and mostly missed men, above all men lying down.

<details>
<summary>Explore this change</summary>

- **The gun is laid on what you're looking at.** Your eye isn't where the gun is: from the hatch it's a metre above
  the barrel, from outside several metres above and behind it. The guns used to fire parallel to your line of
  sight, so a round passed under what was in the middle of the screen and hit the ground short of a man lying down,
  or under the knees of a man standing. Now, like a real tank's fire control, the gun is laid from its own muzzle
  onto the point the crosshair is on, and its mark sits on the crosshair once the turret has come round.
- **A shell bursts on the man it strikes**, for your shots and the crew's, instead of flying on through him and
  bursting on the ground or wall behind. Lying flat still shelters a man from a burst nearby, but not from one
  that lands on him.
- **The coaxial machine gun hits more of the men you lay it on**, and reaches out as far as the sight shows them,
  less surely the further they are.

</details>

#### Updates install themselves, and you stay signed in

A new version downloads when the game starts and the game restarts into it on its own; you're no longer signed out between launches; and signing in on the website hands the sign-in to the game you have open instead of starting another.

<details>
<summary>Explore this change</summary>

- **Updates just happen.** The game looks for a new version as it starts (and every hour while it stays open), downloads it in the background and, once it's installed, restarts into it after a five-second countdown in the menu corner. It never restarts out of a battle, a lobby or a join: it waits until you're back in the menu. Press Later to hold it off until you next start the game, or Restart now to go straight away.
- **You stay signed in.** The battle simulation the game starts in the background used to read your saved sign-in and use it up, which signed you out the next time you launched. It now leaves your sign-in alone, the game keeps it through restarts and updates, and the file it's saved in only works on this computer.
- **Signing in on the website comes back to your game.** The browser's link now starts a hidden helper that passes the sign-in (or a Join or Find Match) to the game you have open and brings it to the front, rather than a second game window appearing. If the game isn't running, it starts normally.

</details>

#### Soldiers on the move no longer see through hills

A soldier who was walking or running checked his sight lines against walls and vehicles but not the ground, so he could spot and call out enemies behind a hill or ridge. Moving men now lose sight behind the ground just as men standing still do.

<details>
<summary>Explore this change</summary>

- **Hills and ridges** now hide men from soldiers on the move, not only from soldiers who are standing still.
- Ambushes behind a crest and dead ground work the same whether the enemy is marching or halted.

</details>

#### The performance readout no longer blames a healthy simulation

The console's why, top and render reports count the battle's 30 ticks a second, not the engine's faster physics steps, so they stop saying the simulation can't keep up when it can.

<details>
<summary>Explore this change</summary>

With the skinned soldier models, the engine's physics steps 120 times a second while the battle itself still ticks 30 times a second. The readout multiplied each battle tick's cost by 120, so a 9.6 ms tick was reported as 115% of real time and "5.2 ticks a frame". It now counts battle ticks: the same tick is about 29% of real time, and the advice points at what is actually slow.

</details>

## v2.4.0: Take the controls of any vehicle

*8 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.4.0)

### New

#### Take the controls of any vehicle

Select one of your vehicles and press M: you drive, fly or steer it yourself and lay and fire its guns, from outside, the seat, the gunner's sight or the commander's hatch.

![Driving a battle tank: the ring is where the gun points, the cross where the sight is laid](changelog/v2.4.0/take-the-controls/tank-outside.jpg)

<details>
<summary>Explore this change</summary>

- **Every vehicle:** cars and trucks, APCs, tanks, anti-aircraft vehicles, self-propelled guns, helicopters,
  drones, boats and ships, supply haulers included. **M** takes the selected vehicle; **F**, **M** or **Esc**
  hands it back to its crew where it is.
- **Driving:** W / S and A / D (or the arrows), Space to brake. Cars have a turning circle, tanks turn on the
  spot, boats answer the engines and the helm as slowly as a boat does. In a car or truck the camera swings
  back behind her as you drive, unless you're aiming.
- **Flying, the way games fly:** the nose follows the mouse. W / S fly forward and back, A / D slide, Space
  climbs and Ctrl comes down; let go and she holds her height. Q / E turn without the mouse, hold **Alt** to look
  round without the nose following, and **H** is hover hold: let go and she comes to a stop and stays there.
  Drones fly the same way. A bar shows the rotor winding up before she'll lift.
- **Guns:** the mouse lays the sight and the turret follows at its own speed. Left button fires the main
  armament, right the coaxial machine gun (or a gunship's rockets), R (or the middle button) a missile at the
  vehicle, aircraft or bunker nearest the sight, G the smoke dischargers. Guns reload as fast as they always
  did. Machine guns hit the men they're laid on.
- **Seeing:** with you in charge the crew watch three times as far all round, and the gunner's sight shows
  everything down the gun's line out to its range, so you can fight at the distance the gun reaches.
- **Views:** V cycles outside, the driver's or pilot's seat, the gunner's sight (Z or the wheel changes its
  magnification) and the commander's hatch.
- **Instruments:** speed, a heading tape with the sight's bearing, height and rate of climb in the air, engines
  and helm afloat, the hull's state, and each weapon's readiness.
- **In multiplayer** your own vehicle answers at once: your computer moves it as you steer and the host confirms.
- **F1** shows a card of every control the vehicle you're in answers to.
- Every key is in Settings > Controls, under "Driving", "Flying" and "Vehicle weapons and view".

![Flying an attack helicopter by hand, with speed, height, climb, torque and rotor speed along the foot of the glass](changelog/v2.4.0/take-the-controls/helicopter.jpg)

</details>

#### Drop in as your commander

Press Shift+M and your own soldier parachutes in over the cursor. Steer the canopy down, fight on foot in first person, and climb into any of your vehicles to drive it yourself.

![Coming down: height, rate of descent and seconds to the ground along the foot, and a ring where he'll land](changelog/v2.4.0/commander-drop/under-canopy.jpg)

<details>
<summary>Explore this change</summary>

- **The drop:** from the map, **Shift+M** drops your commander over the ground under the cursor, anywhere on
  land, the enemy's ground included. He comes down as the paratroopers do, about 14 seconds in the air, and can be shot
  on the way down. Left alone he lands on the spot; the movement keys steer the canopy, and the ring on the
  ground is where he lands if you hold your line.
- **On foot, in first person:** you see through his eyes with his rifle in your hands. W / S / A / D move, Shift
  sprints, C crouches (or hold Ctrl; in a sprint, a slide), Z goes prone, Space jumps and vaults, the left button fires, R reloads, G
  throws a grenade, Q strikes with the rifle's butt.
- **Aiming:** hold the right button to bring the rifle up to your eye: steadier and more accurate, slower on
  your feet. The M4 looks through its ACOG's magnified picture; the AK over its iron sights. Crouched and prone
  he holds steadier still.
- **The feel of it:** the rifle kicks with every round, the crosshair opens as you move and fire and closes as
  you settle, a marker shows your hits (and kills), the edge of the screen and a red arc show which way you're
  being hit from (and his head is knocked away from it), and the magazine count, reserve and grenades sit bottom
  right. You hear your own footsteps (softer crouched, a slosh in water), the thump of landing, the magazine
  coming out and going home, a tick for each hit and a click on an empty magazine. V switches to the view over
  his shoulder.
- **Into a vehicle:** stand beside any vehicle of yours and press **F** (or M) to climb in and take its controls.
  F again steps out beside it. If it's destroyed under him he is thrown clear, hurt.
- **Back to the map:** **B** or Esc. He holds where he is and looks after himself; Shift+M puts you back in him.
- **If he's killed** you're back at the map, and can drop again a minute later. Nothing else is lost.
- **Settings > Interface** has the first-person field of view, mouse look sensitivity and invert look.
- **F1** shows every key for where he is: on foot, under the canopy or in a vehicle.
- The keys are in Settings > Controls, under "Orders" and "On foot".

![On foot in first person, firing on the move: the crosshair opens as he walks and fires](changelog/v2.4.0/commander-drop/on-foot.jpg)

![Aimed through the M4's ACOG](changelog/v2.4.0/commander-drop/aimed.jpg)

</details>

#### First Command: a tutorial for new commanders

A new player's first launch offers First Command, a ten-minute mission that walks a rifle squad through its first fight one order at a time. Nothing in it can be lost.

![Each step shows one prompt, with the keys as you have them bound](changelog/v2.4.0/first-command-tutorial/look-around.jpg)

<details>
<summary>Explore this change</summary>

- **Nine steps, in one small fight:** look around, select a squad, move it into cover, win a firefight, attack-move a second squad round the flank, call artillery on a machine gun, take a village, train a squad at the barracks, then hold the village against a counterattack.
- **It waits for you.** Nothing moves on until you've done the step, and nothing pauses: Sergeant Mercer talks you through it on the radio while it happens.
- **Prompts that point.** Each step's prompt names the keys as you've bound them and marks the button, squad or place on the ground it means.
- **You can't lose it.** Your men are hurt and pinned but not killed while you're learning, and patched up before the last fight, which is a real one.
- **Skip ahead if you know the genre:** a step is done as soon as what it was for has happened, however you got there.
- **Offered once.** A first launch offers it; players who already have settings are never asked. It stays first under **Missions** (single player only), and its end screen lists what it left out and where to find it.

![A prompt points at the part of the screen it is about: here, the artillery on call](changelog/v2.4.0/first-command-tutorial/fire-support.jpg)

![Offered once, on a first launch](changelog/v2.4.0/first-command-tutorial/offer.jpg)

</details>

#### Graphics picked for your computer

The game no longer starts everyone on High. A first launch picks the preset your graphics chip and screen can carry, and your first battles check it against the real frame rate, stepping down until the battle runs smoothly.

[Watch: Real Settings UI in an isolated Compatibility/llvmpipe fixture: Tab focuses Detect; Enter changes a manually selected Medium preset to Low and shows the next check as pending. No hardware performance or in-battle Optimize demonstration.](https://web-production-5a4c1.up.railway.app/changelog/#v2.4.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.4.0/graphics-for-your-computer/quality-detect.webm))

<details>
<summary>Explore this change</summary>

- **A first guess from your hardware:** a separate graphics card starts on High; a chip built into the processor (an
  Apple M1 or M2, Intel or AMD graphics) on Medium, or on Low when it also has a high-resolution screen to fill, such
  as a Retina MacBook.
- **Checked in your first battles:** after a few seconds of play, the game times its frames. If drawing them can't
  keep up 45 frames a second, it lowers the preset one step and tells you, and checks again. A computer with plenty to
  spare is raised one step instead, up to High.
- **Only graphics it can help:** if it's the battle itself that's slow rather than the drawing, the graphics are left
  alone, and the battle says so.
- **Your choice wins:** picking a preset or changing a graphics setting yourself turns the check off. **Detect**,
  next to the presets in Settings, runs it again.
- **An Optimize button when a battle runs slowly:** if you chose your own settings (or the check has finished) and a
  battle's drawing drops under 30 frames a second, a card offers to **Optimize**. It lowers the graphics a step and
  keeps checking until the battle runs smoothly. **Not now** leaves them alone for the rest of the battle.
- If you already play on one of the presets, your next battles check it too, but they only ever lower it.

- Detect, Optimize and Not now can be reached with Tab and activated with Enter or Space, with a visible focus outline.

![A battle running slowly on settings you chose: the game offers to optimize them rather than changing them itself](changelog/v2.4.0/graphics-for-your-computer/optimize.jpg)

</details>

#### See your men behind buildings and under the trees

When a house, a wall or a wood hides one of your men or vehicles from the camera, a faint shape in your side's colour shows where it is, so you don't lose your squads in towns and woods.

![In the browser.](changelog/v2.4.0/hidden-unit-shapes/browser.jpg)

| Before | After |
| --- | --- |
| ![Before: A rifle squad and a tank behind two houses, an MG team under the trees and a Rebel cell behind the far house: each now shows through what hides it.](changelog/v2.4.0/hidden-unit-shapes/day-before.jpg) | ![After: A rifle squad and a tank behind two houses, an MG team under the trees and a Rebel cell behind the far house: each now shows through what hides it.](changelog/v2.4.0/hidden-unit-shapes/day-after.jpg) |

*A rifle squad and a tank behind two houses, an MG team under the trees and a Rebel cell behind the far house: each now shows through what hides it.*

| Before | After |
| --- | --- |
| ![Before: The same at night, when the men are hardest to find.](changelog/v2.4.0/hidden-unit-shapes/night-before.jpg) | ![After: The same at night, when the men are hardest to find.](changelog/v2.4.0/hidden-unit-shapes/night-after.jpg) |

*The same at night, when the men are hardest to find.*

<details>
<summary>Explore this change</summary>

- **Whose shapes:** your own side's men and vehicles (your allies' too), and enemies you can see right now. An enemy
  hidden by the fog of war or by concealment shows nothing, so the shapes never give anyone away.
- **Where they show:** only where a building, a wall, a roof or the trees hide them. Low cover a man lies behind (a
  fold of the ground, a trench's lip, long grass, a low wall) doesn't outline him, and nor does his own body.
- **How they look:** a faint wash of the side's colour, a little stronger at the edges, drawn over what hides the man.
  Not on the dead, on men riding in vehicles, on boats, or in photo mode.

</details>

#### Helicopter and drone instruments

Flying a helicopter yourself, you get a helmet display like an attack helicopter's: horizon, pitch ladder, airspeed, radar altitude and hover symbols. Drones show their camera's feed with its telemetry.

![An attack helicopter banking: the horizon tilts with her, airspeed on the left, radar altitude on the right](changelog/v2.4.0/pilot-hud-aircraft/helicopter-seat.jpg)

<details>
<summary>Explore this change</summary>

- **From the pilot's seat:** a horizon and pitch ladder that bank and pitch with the helicopter, a heading tape,
  airspeed in knots, radar altitude in feet with a rising bar and a climb caret, torque and rotor speed.
- **Hover symbols:** a line from the centre shows which way she's drifting over the ground and a small circle
  where that drift is heading; put the circle on the centre to stop. HOVER HOLD shows when it's on.
- **Warnings** flash for low altitude, low rotor speed and a damaged or failing airframe.
- **Gunships** add their weapons. Through the sight: a reticle with the range to the ground, the gun cross,
  where a rocket salvo would land and which way to turn for it, the missile box (solid when a missile is ready)
  and the lock.
- **Transport helicopters** fly on the same symbols, without the weapons.
- **Drones** show a ground station's camera feed: heading, height, ground speed and position on the left;
  the camera's bearing and elevation, slant range and the grid of the spot it's looking at on the right; the
  mission clock, link strength and a north arrow at the top. Armed drones show their missiles and lock.

![The gunner's sight: range to the ground, the rocket pipper and the missile constraint box](changelog/v2.4.0/pilot-hud-aircraft/helicopter-sight.jpg)

![A Falcon drone's camera feed, with heading, height, the sensor's bearing, slant range and the target's grid](changelog/v2.4.0/pilot-hud-aircraft/drone-feed.jpg)

</details>

#### Gunner's sights, a driver's panel and an air-defence radar

At the controls of a tank, an APC or an anti-aircraft vehicle you now look through its own instruments: a NATO or Soviet-pattern gunner's sight, a driver's panel, and a radar scope with a missile seeker.

![A Coalition tank's gunner's sight: mil lines, stadia, the laser's range and the fire-control panel](changelog/v2.4.0/pilot-hud-armour/nato-sight.jpg)

<details>
<summary>Explore this change</summary>

- **The gunner's sight** is a round picture through the gun's own optics. Coalition and AAF vehicles have the
  NATO graticule: an open centre mark, lines marked in mils and stepped stadia. CSAT's have the Soviet one:
  chevrons, a range scale down the side with a pointer, and the curved stadiametric rangefinder.
- **Range:** a laser reads the distance to the ground or the vehicle under the mark. Or judge it as gunners
  did: a vehicle that just fits between the stadia's base line and a step is at that step's range (in tens of
  metres). The marks stay true at all three magnifications.
- **Beside the eyepiece:** the field in use, the round loaded with a lamp that lights when it's ready, the coaxial
  gun, missiles and smoke left, and the turret drawn over the hull so you know which way the gun points
  when the hull turns under it. A diamond shows where the turret is still traversing to.
- **The driver's seat** has a speedometer, a rev counter, the gear, the heading, and warning lamps that light
  as the vehicle takes damage.
- **Anti-aircraft vehicles** with missiles have a search radar: the sweep goes round and every aircraft your side
  can see shows as a blip, hostile ones in red. The sight has lead rings. The seeker rings the aircraft a
  missile would go for ("tone") and boxes the one a missile is flying at, with its range, height and speed.
- From the hatch and from outside the glass stays clear: the sight and gun marks, the heading and the weapons.

![The Soviet pattern: chevrons, the range scale down the side and the rangefinder's curve](changelog/v2.4.0/pilot-hud-armour/soviet-sight.jpg)

![The driver's seat: speed, revs, gear, heading and warning lamps](changelog/v2.4.0/pilot-hud-armour/driver-panel.jpg)

![An anti-aircraft vehicle's sight, with lead rings and the search radar's scope](changelog/v2.4.0/pilot-hud-armour/air-defence.jpg)

</details>

#### A helm console and a bridge for boats and ships

Take the wheel of a boat and you get the instruments its coxswain has: an outboard's dials in an RHIB, and on anything bigger a bridge with a gyro compass, rudder indicator, engines, echo sounder and navigation radar.

![The Patrol Ship's bridge, turning to port: gyro, log, rudder angle, engines, revolutions, echo sounder and radar](changelog/v2.4.0/pilot-hud-naval/bridge.jpg)

<details>
<summary>Explore this change</summary>

- **Open boats** (the RHIB, the Armed Motorboat) have an outboard's cluster from the seat: tachometer, speed in
  knots, a compass, the trim she's running at, the helm, the engine and the depth of water under her.
- **Riverine craft, the Patrol Ship and the Gun Trawler** have a bridge: a gyro repeater whose card turns under
  the lubber line, a speed log in knots, a rudder angle indicator with the rate of turn under it, the engines
  (levers on the fast hulls, an engine order telegraph on the trawler), shaft revolutions and an echo sounder
  with its trace.
- **Port is red and on the left, starboard green and on the right**, on every gauge. The pointer shows where
  the rudder lies and the small marker where you have the wheel, so you can see it following.
- **Shoal water:** the sounder turns amber as the bottom comes up and flashes red when she's about to touch.
- **Navigation radar** on the bridge, bow up: range rings, the shore painted as the trace sweeps over it, other
  boats and ships your side can see as bright paints, and a bearing line where your sight is looking.
- **Through the sight** of an armed vessel: a gun director's cross with lead marks for a target crossing at 10,
  20 and 30 knots (they open out as you magnify), the gun's bearing true and off the bow, its elevation, the
  range along its line to the water against what the gun reaches, and whether it's on target and ready.
- **From the hatch and outside:** course, speed in knots, rudder and engines in a corner.

![An RHIB's console: revolutions, knots, compass, trim, helm and the depth under her](changelog/v2.4.0/pilot-hud-naval/rhib-console.jpg)

![The gun director's sight: bearing, red or green off the bow, elevation and the range along the gun](changelog/v2.4.0/pilot-hud-naval/gun-director.jpg)

</details>

#### Rain at dusk and rain at night

Two new kinds of battle: rain as the light fails and rain in the dark, with the street lamps, windows and headlights on and every wet road doubling them.

![A town in the rain at night from the command camera.](changelog/v2.4.0/rain-after-dark/town-from-above.jpg)

| Before | After |
| --- | --- |
| ![Before: The same street at dusk, dry and in the rain: the sun gone behind the cloud, the lamps on early, the light smeared down the wet road.](changelog/v2.4.0/rain-after-dark/dusk.jpg) | ![After: The same street at dusk, dry and in the rain: the sun gone behind the cloud, the lamps on early, the light smeared down the wet road.](changelog/v2.4.0/rain-after-dark/rain-at-dusk.jpg) |

*The same street at dusk, dry and in the rain: the sun gone behind the cloud, the lamps on early, the light smeared down the wet road.*

| Before | After |
| --- | --- |
| ![Before: And at night: no moon or stars through the cloud, only the lamps, the windows and their reflections.](changelog/v2.4.0/rain-after-dark/night.jpg) | ![After: And at night: no moon or stars through the cloud, only the lamps, the windows and their reflections.](changelog/v2.4.0/rain-after-dark/rain-at-night.jpg) |

*And at night: no moon or stars through the cloud, only the lamps, the windows and their reflections.*

<details>
<summary>Explore this change</summary>

- **Pick them** under Time and weather (Dusk rain, Night rain), or let a random battle bring them: a battle that
  falls at dusk or at night is now a wet one about three times in ten. Every other random battle keeps the weather
  it always had.
- **What changes:** the rain, the thunder and the wet ground of a rainy day, with the street lights, lit windows and
  headlights of dusk and night. Fires are damped as in any rain.
- **How it looks:** dusk is a heavy grey-blue overcast with a faint warm band low in the west, and the mountain and
  the far hills fade into the mist. At night the cloud is a dark grey-blue all round, the mountain is gone, and the fields are just visible
  in the little light the cloud gives back. Street lamps glow
  with a halo in the wet air. The rain shows only where a lamp or a pair of headlights lights it, and most brightly
  when you look toward the light; the splashes vanish in the dark between. Grass goes darker as it soaks.
- Like the other weather, they hold when Time passes is on.

![A column on a wet track at dusk, its headlights on.](changelog/v2.4.0/rain-after-dark/column-at-dusk.jpg)

</details>

#### Clouds with depth

On Cinematic, and in photo mode, the flat painted clouds give way to real ones: cumulus with bright sunlit tops and grey bases, a silver lining against the sun, sheets, mackerel skies and cirrus above them, coloured by golden hour and dusk, and their shadows crossing the field beneath them.

![From the command camera tilted low, golden hour's cumulus fill the sky over the battle.](changelog/v2.4.0/volumetric-clouds/command-view.jpg)

| Before | After |
| --- | --- |
| ![Before: Golden hour from the grass: the painted cloud layer, then cumulus lit gold on the sun's side.](changelog/v2.4.0/volumetric-clouds/golden-before.jpg) | ![After: Golden hour from the grass: the painted cloud layer, then cumulus lit gold on the sun's side.](changelog/v2.4.0/volumetric-clouds/golden-after.jpg) |

*Golden hour from the grass: the painted cloud layer, then cumulus lit gold on the sun's side.*

| Before | After |
| --- | --- |
| ![Before: Dusk: the low sun lights the clouds orange, their shaded sides the violet of the cooling sky.](changelog/v2.4.0/volumetric-clouds/dusk-before.jpg) | ![After: Dusk: the low sun lights the clouds orange, their shaded sides the violet of the cooling sky.](changelog/v2.4.0/volumetric-clouds/dusk-after.jpg) |

*Dusk: the low sun lights the clouds orange, their shaded sides the violet of the cooling sky.*

| Before | After |
| --- | --- |
| ![Before: Midday: fair-weather cumulus, grey underneath with the sun bright round their edges.](changelog/v2.4.0/volumetric-clouds/day-before.jpg) | ![After: Midday: fair-weather cumulus, grey underneath with the sun bright round their edges.](changelog/v2.4.0/volumetric-clouds/day-after.jpg) |

*Midday: fair-weather cumulus, grey underneath with the sun bright round their edges.*

| Before | After |
| --- | --- |
| ![Before: Rain: a low, ragged deck of dark cloud in place of a flat grey sky.](changelog/v2.4.0/volumetric-clouds/rain-before.jpg) | ![After: Rain: a low, ragged deck of dark cloud in place of a flat grey sky.](changelog/v2.4.0/volumetric-clouds/rain-after.jpg) |

*Rain: a low, ragged deck of dark cloud in place of a flat grey sky.*

<details>
<summary>Explore this change</summary>

- **Volumetric clouds** (Settings > Graphics > Volumetric clouds) are on in the Cinematic preset, and photo mode has
  a Clouds switch of its own on any preset.
- Every time of day has its own sky, following the day's weather: grey-based sheets at dawn, fair-weather cumulus
  heaping up through midday, flattening in the evening, pink and orange undersides at dusk, moonlit sheets at night,
  and a low, dark deck in rain, overcast and snow.
- One sky holds several kinds of cloud, arranged as real weather arranges them. Cumulus all share one flat base
  level and stand in rows along the wind, with the odd one towering over the rest; stratocumulus lies in sheets of
  rounded cells with open lanes round them. High above, fine streaks of cirrus lead the coming weather, with a
  mackerel field of altocumulus behind them on the upwind side of the sky and clear blue downwind. Behind the breaks
  in a rain deck is a grey sheet, not blue.
- The clouds drift with the wind, and the shade crossing the battlefield is cast by the clouds you see above it.
- With the clouds on, midday's sky is drawn rather than photographed, so the photograph's own clouds don't clash
  with them.
- They are drawn into a map of the whole sky a strip at a time, about once a second, and slide and drift between
  drawings, so they cost about half a millisecond a frame on a fast graphics card with the sky in view, under 0.1 while
  the camera looks down at the ground, at any screen size. The browser version keeps the painted clouds.

</details>

#### Wet roads mirror the night

In the rain the road turns into a dark mirror: lamps, headlights, lit windows and fires run down it toward you as narrow streaks with a hot core, and the shopfronts and lamp posts show in it.

![Rain at night: burning crates, a hedge and a house glinting in the puddles.](changelog/v2.4.0/wet-road-reflections/fires-in-the-rain.jpg)

| Before | After |
| --- | --- |
| ![Before: A town street in the rain at night, from street level: the near-black wet asphalt mirrors the shopfront and the lamps, and their light runs down it toward the camera.](changelog/v2.4.0/wet-road-reflections/street-night-before.jpg) | ![After: A town street in the rain at night, from street level: the near-black wet asphalt mirrors the shopfront and the lamps, and their light runs down it toward the camera.](changelog/v2.4.0/wet-road-reflections/street-night-after.jpg) |

*A town street in the rain at night, from street level: the near-black wet asphalt mirrors the shopfront and the lamps, and their light runs down it toward the camera.*

| Before | After |
| --- | --- |
| ![Before: A column's headlights on a wet track in the rain at night (a 2x crop): two narrow streaks down the road, broken up by the puddles in the ruts, and a faint glint on the soaked verge.](changelog/v2.4.0/wet-road-reflections/road-night-before.jpg) | ![After: A column's headlights on a wet track in the rain at night (a 2x crop): two narrow streaks down the road, broken up by the puddles in the ruts, and a faint glint on the soaked verge.](changelog/v2.4.0/wet-road-reflections/road-night-after.jpg) |

*A column's headlights on a wet track in the rain at night (a 2x crop): two narrow streaks down the road, broken up by the puddles in the ruts, and a faint glint on the soaked verge.*

<details>
<summary>Explore this change</summary>

- **What reflects:** street lamps, headlights and tail lights, lit windows, fires and burning wrecks, and the flash of
  a shell bursting nearby. A rifle's muzzle flash is too small to show, and tracers don't reflect.
- **How it looks:** wet asphalt goes near-black and glossy, and reflects the street around it: shopfronts, lamp
  posts and lit windows, softly and smeared up and down by the water, never as a sharp copy. The lower you look along
  the road, the longer the streaks; from the command camera a lamp is a short, soft glint. Standing water gives a short,
  sharp stripe and the wet film on asphalt a long, soft one, each with a bright core. A gravel track breaks the light
  up into its puddles. Pavements, kerbs and the town square get wet too, and soaked grass glints faintly near a lamp.
  Dry ground shows nothing.
- **Rain rings:** small, quick, scattered rings in the puddles; the wet film on the road only shivers.
- **Wet ground dries:** change the weather from rain mid-battle and the puddles shrink and the streets dull over
  three minutes (the reflections with them) instead of drying at once; rain setting in soaks them over half a minute.
- **Best after dark:** in the new rain at dusk and rain at night, with the lamps and headlights on.
- Off on Effects Low and in the browser.

![Without (left) and with (right): a street and a column in the rain at dusk, and the town and the column from the command camera in the rain at night, where the wet streets and the square glint under every lamp.](changelog/v2.4.0/wet-road-reflections/more-views.jpg)

</details>

### Improved

#### Water that looks like water

The sea, rivers and ponds have lost their painted look: a real sea's deep colours, foam that thins to lace, sunlight glittering in points, wakes that fray as they fade, and river banks with reeds, turf and silt in place of a kerb of mud.

![A patrol boat's wake: white water right astern thinning to lace, and the sun glittering in points on the sea beside her](changelog/v2.4.0/a-natural-looking-sea/wake-after.jpg)

<details>
<summary>Explore this change</summary>

- **Colour:** the sea is a dark blue-green that takes most of its colour from the sky it mirrors, paler and
  greener only over shallow sand. Rivers and ponds are dark, greenish water, no longer teal.
- **Ripples:** seen along it, the sea shows its short waves and ripples, each with its own piece of sky. Rivers
  and ponds have the wind's small ripples on them close to, in place of slow oily swirls.
- **Foam:** thick foam (right astern of a boat, in a splash, where a wave breaks) is a sheet of white; as it
  thins it opens into lace with fine bubbles in it, and the last of it fades without greying the sea around it.
- **Sunlight:** the sun glitters off the sea in a scatter of small points, as it does off real ripples.
- **Wakes:** the white water astern wanders and frays as it's left behind, and the two arms of the bow wave
  break only here and there along their length, their crests heaping and sagging as they run.
- **Spray** from a shell or a bullet in the water, and off a boat's bows, is a ragged cloud of drops and no
  longer soft round puffs.
- **Whitecaps** far off are small flecks of white. Reflected clouds lie more softly in the water.
- **River and pond banks:** reeds stand in beds along the water's edge and out into the shallows (never across
  a ford); in stretches the meadow grows right down to the water; the bare bank between is pale silt with
  drifts of gravel, dark only where it's wet. The bed is silt and weed, and shows through the shallows.
- **Beaches:** a breaker is a roller of white water with a sheet of foam sliding behind it, heavier here
  and lighter there along the beach. The sea deepens in colour evenly out from the sand, weed and
  stones lie on its bed in dark patches, and the net of light on the sand comes and goes. Sand under water is
  darker, wet sand, and the wet line up a beach follows the lie of the sand.
- **Wakes** leave their last foam in long streaks down the boat's track, with clear water between.
- Low water quality keeps its simpler sea, with the same colours and a finer glitter.

![The same moment before: a turquoise sea, foam in an even net, glints as wide as the waves](changelog/v2.4.0/a-natural-looking-sea/wake-before.jpg)

![Off the beach: the wakes wander and fade, the deep water is dark and the shallows green over the sand](changelog/v2.4.0/a-natural-looking-sea/coast-after.jpg)

![The same view before: wakes ruled straight across a bright blue sea](changelog/v2.4.0/a-natural-looking-sea/coast-before.jpg)

![The open sea from the usual height](changelog/v2.4.0/a-natural-looking-sea/offshore-after.jpg)

![The same view before: the sea lit up turquoise wherever the sun fell on it](changelog/v2.4.0/a-natural-looking-sea/offshore-before.jpg)

![Looking in to the shore across the water: the sky's colour in it, not the water's own](changelog/v2.4.0/a-natural-looking-sea/horizon-after.jpg)

![The same view before](changelog/v2.4.0/a-natural-looking-sea/horizon-before.jpg)

![A river: reeds in beds along its banks, the meadow down to the water in stretches, pale silt between](changelog/v2.4.0/a-natural-looking-sea/river-after.jpg)

![The same river before: teal water between two even strips of mud](changelog/v2.4.0/a-natural-looking-sea/river-before.jpg)

![A pond's edge close to: reeds standing in the shallows, the bed showing through under them](changelog/v2.4.0/a-natural-looking-sea/bank-after.jpg)

![A ford: the bed of silt and weed shows through the shallow water, reeds along the banks but none across the crossing](changelog/v2.4.0/a-natural-looking-sea/ford-after.jpg)

![The same ford before: an even net of light on dark water](changelog/v2.4.0/a-natural-looking-sea/ford-before.jpg)

![A beach: a breaker rolling in white with foam sliding behind it, weed on the sea bed, the light on the sand in drifting patches](changelog/v2.4.0/a-natural-looking-sea/surf-after.jpg)

![The same beach before: thin lines of foam and an even net of light over bright turquoise](changelog/v2.4.0/a-natural-looking-sea/surf-before.jpg)

![A pond](changelog/v2.4.0/a-natural-looking-sea/pond-after.jpg)

![The same pond before](changelog/v2.4.0/a-natural-looking-sea/pond-before.jpg)

</details>

#### Guided missiles pay out their wires

A wire-guided anti-tank missile now trails its two control wires back to the launcher. They settle to the ground behind it and glint where they catch the sun, and they lie across the field for a while after the missile hits.

![The ground an anti-tank missile has just flown over, a few seconds after it hit: nothing before (top); its two control wires now (bottom), a faint thread through the grass that glints where it catches the sun](changelog/v2.4.0/atgm-guidance-wire/wire-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Guidance wires:** an anti-tank missile is steered down two hair-fine wires it pays out behind it. Now you can
  see them: a faint thread from the launcher to the missile's tail that settles to the ground behind it. Where the
  wire catches the sun it twinkles in points that move as the camera moves. Once the missile hits, the wires lie
  across the field for about half a minute, then fade.

</details>

#### Smoother large battles, and a 60 FPS cap for new players

The command HUD takes less time to refresh during large battles. New installations start with a 60 FPS cap, and existing installations keep their saved frame-rate setting.

<details>
<summary>Explore this change</summary>

With 500 soldiers in 100 squads and one squad selected, the median time to refresh squad orders and the command card fell from 0.291 ms to 0.076 ms. The 99th percentile fell from 0.514 ms to 0.194 ms. These timings cover those two HUD operations in Godot 4.7.2 on Linux, across three headless runs of 1,800 updates each.

Starting soldiers in hosted battles now receive one animation update per frame. The GDScript contact search also skips distant map cells once they cannot contain a closer contact.

</details>

#### The battlefield reaches your game sooner

In single player the map is prepared by a helper in the background, then handed to the game you see. That handover took seconds though the map was ready; it now starts earlier and goes as fast as the two can talk.

<details>
<summary>Explore this change</summary>

- Your game used to finish building its sky, camera and interface before asking for the battlefield. It now
  asks first, so the map is on its way while those are built.
- The map comes across in a few hundred pieces, each lot sent when the last is acknowledged, and both ends
  only looked once a frame. While a battle loads they now keep answering each other straight away.
- On the computer measured the map arrived 2.2 seconds into the load where it took 4.1, and the loading screen
  was a second and a half shorter. Joining a multiplayer battle answers the host faster in the same way.

</details>

#### The battlefield is laid out while you're still in the menu

A battle against the AI, or a mission, starts several seconds sooner: its ground, town and routes are worked out while you're choosing, and are ready when you press Start.

<details>
<summary>Explore this change</summary>

- **Ready when you are.** While the menu is up the game now lays out the next battle's map in the background.
  Press Start once it's done and the six seconds or so of laying it out are already behind you: only your own
  view is left to build.
- **For the battle the menu shows.** It prepares a battle of the size you have selected, and starts again if you
  pick another.
- **Missions too.** Open a mission's briefing and its ground is laid out while you read it. Its forces move in
  when you start it: the wait was about seven seconds on the computer measured, and is about three.
- **The same battles.** A battlefield prepared this way is exactly the one its seed gives when it's laid out
  after Start.
- It takes about a gigabyte of memory while it waits, the same the battle itself would use, and lets it go if you
  join or host a multiplayer battle instead.

</details>

#### Decoy flares that hang in the sky, and white phosphorus

An aircraft's decoy flares now burn white-hot as they sink, each leaving a long rope of white smoke that hangs in the sky. Mortar smoke rounds burst as white phosphorus: burning lumps arc out on trails of thick white smoke before the screen builds.

[Watch: A mortar smoke round lands by a convoy: white phosphorus bursts into burning lumps that arc out and fall back, each trailing white smoke.](https://web-production-5a4c1.up.railway.app/changelog/#v2.4.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.4.0/decoy-flares-and-phosphorus/phosphorus-burst.webm))

<details>
<summary>Explore this change</summary>

- **Decoy flares:** the pellets an aircraft fires to draw off a heat-seeking missile used to be a few sparks.
  Now each one leaves at the aircraft's own speed, is stopped by the air within a second or two and sinks,
  burning white-hot for three or four seconds. Each leaves a dense white trail that hangs in the sky and
  drifts on the wind for a quarter of a minute.
- **White phosphorus:** a mortar smoke round now bursts where it lands. A dozen burning lumps arc up and out,
  each trailing a thick rope of white smoke, and fall back and go on burning in the grass while the smoke
  screen builds up in the middle.

![An aircraft pops its decoy flares, a second after and three seconds after: a few sparks that are gone before (left), white-hot pellets each laying a trail of smoke that hangs in the sky now (right)](changelog/v2.4.0/decoy-flares-and-phosphorus/decoys-before-after.jpg)

![Decoy flares at night, still burning at the ends of their trails](changelog/v2.4.0/decoy-flares-and-phosphorus/decoys-night.jpg)

![White phosphorus at night: the lumps burn on where they've come down](changelog/v2.4.0/decoy-flares-and-phosphorus/phosphorus-night.jpg)

</details>

#### Lighter woods, towns and shadows in the distance

Distant trees, houses and scenery now switch to lighter versions of themselves, so looking out over a battlefield draws about a fifth fewer triangles, and its shadows as many fewer, with no visible change.

<details>
<summary>Explore this change</summary>

- **Distant woods:** trees far off use lighter trunks and boughs, and thinner crowns of leaves, both in view and in
  the sun's shadows. Each lighter version comes in only once it's smaller than a pixel, so nothing pops or thins as
  you watch.
- **Towns and scenery:** sills, gutters, frames, posts and other fine parts of houses, walls, wrecks and roadside
  clutter drop out once they're thinner than half a pixel.
- **How much:** a low view across the town and woods (seed 3) drew 11.7 million triangles and 19.1 million in
  its shadows. It now draws 8.9 million and 15.4 million. Battles load just as fast as before.

</details>

#### No pause while the far woods are planted

Working out where the tens of thousands of trees beyond the map stand held the loading screen still for most of a second. It now happens in the background while the rest of the battle comes in.

<details>
<summary>Explore this change</summary>

- The woods on the hills beyond the map are tens of thousands of trees, and placing them means trying a million
  spots against the map's seed: most of a second (0.87 s on the computer measured) in a single frame, with the
  loading screen frozen.
- A battle that is loading now works that out on another processor core while the ground, the town and the
  troops come in, and the screen lifts once the woods are there. They are the same woods, tree for tree.

</details>

#### Fire that jumps, wrecks that cook off, walls that fall in dust

Big fires throw burning embers downwind and start new fires beyond their heat, knocked-out armour cooks off its ammunition as it burns, badly hit vehicles can catch fire, and masonry comes down in a cloud of its own dust.

![A knocked-out tank cooking off, a jet of flame out of its turret, beside the truck its heat set alight](changelog/v2.4.0/fire-and-wrecks/cook-off.jpg)

| Before | After |
| --- | --- |
| ![Before: A burning roof keeps its tiles, sooted, and burns through in a vent with the flames pouring out of it, instead of turning a blotched brown.](changelog/v2.4.0/fire-and-wrecks/roof-before.jpg) | ![After: A burning roof keeps its tiles, sooted, and burns through in a vent with the flames pouring out of it, instead of turning a blotched brown.](changelog/v2.4.0/fire-and-wrecks/roof-after.jpg) |

*A burning roof keeps its tiles, sooted, and burns through in a vent with the flames pouring out of it, instead of turning a blotched brown.*

<details>
<summary>Explore this change</summary>

- **Firebrands:** a fire at full blaze lofts burning embers that the wind carries off and drops well downwind. A
  burning roof can set another alight across the street, and a burning wood starts spot fires in the grass beyond it.
  A roof falling in throws a shower of them. Rain all but stops them.
- **Fire runs uphill** faster than down, as well as with the wind.
- **Ammunition cooks off:** a tank or IFV knocked out with its magazine intact burns with its rounds going off one by
  one: sharp cracks and sprays of sparks out of the hatches, now and then a whole round going up, sometimes a jet of
  flame roaring out of the turret. Stay clear: the fragments carry a few metres. Ammunition trucks are worse.
- **Burning fuel:** a vehicle that brews up spills burning fuel into the grass round it.
- **Vehicles catch fire:** a hit that leaves a vehicle badly damaged may set it burning. The men in the back bail out,
  and the fire eats the vehicle until the crew beats it out, a modern tank's or IFV's extinguisher floods the engine
  bay, engineers put it out, or it brews up. A truck parked in burning grass, or beside a burning house or wreck,
  soon catches too; a tank drives through a grass fire.
- **Honest damage:** a damaged building or vehicle shows flames only when it's really on fire; otherwise it smokes.
  A timber hut, tent or log bunker that's shot to pieces can really catch fire.
- **Burning houses:** a burning roof's tiles soot over from the smoke forced up through them, heaviest towards the
  ridge, and the fire burns through in one vent and then another: a ragged black hole with charred, glowing edges and
  flames pouring out of it. Once the fire has taken hold, flames show in the windows too. The smoke of small fires
  rises as a plume rather than in separate puffs.
- **Collapse:** a wall, a storey or a building coming down throws a rolling cloud of its own dust (reddish from brick,
  pale from plaster, grey from concrete) with a deep rumble, instead of flashing like a shell. Blow out a third of a
  cottage's walls and its roof comes down on what's left.
- **Shell holes:** a rocket or shell that bursts on a house wall without bringing it down leaves a torn, sooted hole
  through it, and a mortar bomb that comes down through a roof leaves a hole in the tiles. The holes stay as the
  fight goes on. A hand grenade only scars the wall.

![A blown-out brick wall comes down in a cloud of its own dust](changelog/v2.4.0/fire-and-wrecks/collapse-dust.jpg)

</details>

#### Grass fires burn like grass

A grass fire is now a low ragged line of flame working out over black, burnt ground, as high as there is fuel to feed it, instead of a ring of tall flames standing on green grass.

![Close up: black burnt ground frayed at its edge, a thin smouldering line, low flames and the smoke rolling off downwind](changelog/v2.4.0/grass-fires/detail.jpg)

| Before | After |
| --- | --- |
| ![Before: Burning fuel from a technical has set the grass alight: the fire now works out over the field as a low ragged line over black ground instead of candles dotted about on the grass.](changelog/v2.4.0/grass-fires/before.jpg) | ![After: Burning fuel from a technical has set the grass alight: the fire now works out over the field as a low ragged line over black ground instead of candles dotted about on the grass.](changelog/v2.4.0/grass-fires/after.jpg) |

*Burning fuel from a technical has set the grass alight: the fire now works out over the field as a low ragged line over black ground instead of candles dotted about on the grass.*

<details>
<summary>Explore this change</summary>

- **Burnt ground:** a grass fire blackens the ground behind it on every setting, with grey ash, a thin broken glow
  along its edge and embers dying out behind. Its edge bulges and dips where the grass carried the fire better or
  worse, instead of growing as a circle.
- **Flames as high as the fuel:** open grass burns in a low creeping line of small flames that leans with the
  wind; brush and undergrowth among trees, and grass soaked in fuel round a wreck, stand up in tall flames.
- **On hillsides** a grass fire burns on the ground instead of buried in it or floating above it.
- The smoke of ammunition cooking off and of a burning building falling in now billows like the rest of the
  fire smoke.

</details>

#### Grass, reeds and bushes are cheaper to draw

Each grass clump, reed bed and bush now shares the corners of its blades and leaves between their triangles, so the card places far fewer points for the same picture.

<details>
<summary>Explore this change</summary>

The grass looks exactly as before.

- **A grass clump** is 150 points for the card to place instead of 270; a bush leaf 4 instead of 6. A battle draws hundreds of thousands of clumps, each in the depth pass as well as the colour pass, and the bushes again in every shadow cascade.
- **Measured:** 0.3 ms less a frame on the graphics card (15.71 to 15.38 ms), over the town in an AI battle (seed 3) at 1920x1080 on High, on an RTX 3090. That is the fastest tenth of 60 alternating blocks of each mesh in one running game, since other work on the card only ever slows a block.

</details>

#### Litter, tracks and puddles on the battlefield

The ground is no longer a clean lawn: rubble and grit round the houses and walls, clods and stones on bare soil, a farmer's tractor tracks round the fields, and muddy hollows that fill with puddles in the rain.

![Before (left) and after (right), the same meadow by day and in rain: the pale blots and rings are gone, and a muddy hollow fills with a puddle in the rain](changelog/v2.4.0/ground-clutter/farm.jpg)

<details>
<summary>Explore this change</summary>

- **Round the buildings:** chips of brick, plaster and slate, boards and lumps of fallen wall lie round every house,
  over a skirt of grit and dust the colour of what it's built of, and much more round a house that's fallen in.
  Stones lie at the feet of the stone field walls, split boards and dug earth round the military's posts, torn
  panels round the burnt-out wrecks.
- **On bare ground:** clods and pebbles over bare and churned soil, lying in drifts and nests, mostly grit with the
  odd bigger stone, and no two shaped alike. The edge of a bare patch frays into the turf in tongues and tussocks
  instead of a clean line.
- **Round the fields:** a tractor's track runs along the inside of the field walls and hedges (on the field's
  side, never the road's): two wheel lines that wander and come and go, nearly grassed over in one stretch and
  churned to mud in the next, and on across any bare patch in their way. Rain lies in them first.
- **In the towns too:** the grit and dust round a house now lies on its yard and the pavement in front, not only
  on open ground.
- **No more blots on the meadows:** the pale, blurred spots that repeated across every field are gone, and so are
  the pale rings with dark edges that looked like paving stones laid in the grass.
- **In the hollows:** the bottoms of shallow dips are trodden to mud, and fill with puddles in the rain.
- It's all for looks: none of it blocks movement, gives cover or hides anyone. It follows the Grass setting and
  is gone where a shell or a trench digs the ground out. The browser version has the litter and the puddles but
  not the field tracks or the grit round the buildings.

![Before and after round a ruined house at golden hour and by day: grit and dust round its walls and over its front path, broken brick in the grass](changelog/v2.4.0/ground-clutter/hamlet.jpg)

![Before and after from the commander's camera over open ground at golden hour, and closer in by day: pebbles on the bare earth, and its edge frayed into the turf](changelog/v2.4.0/ground-clutter/attack.jpg)

![Before and after, a field's edge by day and in rain: the tractor's two wheel lines wander, narrow and widen, fade where the grass has come back and churn to mud where the ground is soft](changelog/v2.4.0/ground-clutter/tracks.jpg)

![Before and after: the pale blots that repeated across the meadows are gone (close in, by day), and the town keeps its look](changelog/v2.4.0/ground-clutter/tiling.jpg)

</details>

#### The loading screen no longer waits on distant soldiers

The last stretch of a battle's loading screen was spent making the figures soldiers are drawn as far from the camera, one a frame. They're now made as fast as the computer can, and the screen lifts sooner.

<details>
<summary>Explore this change</summary>

- Far from the camera a soldier is drawn as one of fifteen ready-made figures for his kind: standing, kneeling
  and lying, still and at each step of a walk. A battle opens with six kinds of men, ninety figures, and the
  loading screen made one each frame: quick work, but ninety frames of it, most of them after everything else
  had arrived.
- Under the loading screen they're now made as many a frame as fit. On the computer measured, the last step of
  the load took 24 frames where it took 63, and the whole loading screen three seconds less of fourteen. In play
  it's one a frame, as before, so reinforcements of a new kind don't cost a stutter.

</details>

#### Soldiers stand out from the ground

From the command height, soldiers are drawn a little larger and their dark kit a shade lighter, so a squad crossing a field reads as men rather than tufts of scrub, by day, at dusk and at night. Up close they look as they always did.

![The same riflemen from the usual command height, before (left) and after (right): by day, at dusk, at night, and at dusk in the browser version](changelog/v2.4.0/men-read-from-afar/before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Men read as men:** from 50 m a soldier in dark kit was a dozen pixels as dark as the shrubs round him. Now
  he is drawn larger the further off the camera is, up to about a third larger at the usual command height, and
  his kit a shade lighter, so his upright shape stands apart from round bushes and shadows.
- **Up close nothing changes:** zoomed in, in photo mode and in the Field Manual, men are their real size and
  colours.
- **Only the picture changes.** Who can see whom, cover and hits are worked out at a man's true size, and men
  hidden by the fog of war or in cover are still not drawn at all.
- Works the same in the browser version.

![The whole view by day, before (left) and after (right)](changelog/v2.4.0/men-read-from-afar/whole-view-day.jpg)

</details>

#### Battles start a little sooner from the menu

While you're in the menu the game now also builds the shapes the trees come in and reads the soldiers' animations, a third of a second less of the first loading screen.

<details>
<summary>Explore this change</summary>

- **Trees.** A map's trees come in about a hundred shapes, and each battle used to build the eighty or so in its
  opening view behind the loading screen. They're now built while the menu is up and kept from one battle to the
  next.
- **Drill.** The first soldier drawn in full reads over a hundred animation files. The menu now reads them in
  the background, so the first battle doesn't wait for the disk.
- On the computer measured that is about a sixth of a second less of every loading screen, and as much again of
  the first. The trees and the soldiers are the ones they were.

</details>

#### The next battle doesn't start from scratch

After a battle, the simulation that ran it is kept for your next one instead of being shut down and started again, so a second battle no longer waits about nine seconds for a new one to get ready.

<details>
<summary>Explore this change</summary>

- **Battle after battle.** A single-player battle runs in a simulation of its own beside the game. Each battle
  used to start a new one, which spent about nine seconds getting ready before it could lay out a map: time you
  waited if you started another battle soon after leaving one. The simulation is now kept, and starts on your
  next battlefield as soon as you're back in the menu.
- **Sooner after launch, on bigger computers.** With eight or more processor threads, the first simulation is
  started alongside the title rather than after the menu has finished loading, so the first battlefield is ready
  several seconds earlier.
- The battles are the same: one fought in a kept simulation plays out exactly as in a new one.

</details>

#### No two trees alike: varied woods, shrubs, stones and sandbags

Field trees now grow tall, spreading, leaning or forked, in many greens. Shrubs, field stones, grass and sandbag walls no longer repeat one shape and colour, and the trees cost the graphics card less than before.

![The river meadow: forked, spreading and leaning trees in several greens, shrubs of their own shapes](changelog/v2.4.0/no-two-trees-alike/meadow-after.jpg)

<details>
<summary>Explore this change</summary>

- **Field trees:** each grows its own way. Some shoot up tall and narrow, some spread low and broad, most lean a
  little, and about a quarter fork at the foot into two stems. Each is also sized and stretched on its own.
- **Leaf colour:** leaves come in seven greens, from yellow-green to blue-green. A stand of trees, or a tree within
  it, can be a shade lighter, darker or more autumnal than its neighbours.
- **The far woods:** distant forest on the hills is drawn mirrored or not, taller or squatter, and in shades of
  green of its own, so the slopes no longer show the same few firs repeated.
- **Shrubs:** shrubs are clumps of shoots instead of round balls. Each is stretched and leaning in its own way, and
  the shrubs on one patch of ground share a darker or a yellower shade.
- **Field stones:** stones lie at their own angles, in grey or buff, mossy on top and earth-stained at the foot.
  Scree on the hills is broken, faceted grey rock instead of smooth orange pebbles.
- **Grass:** each tuft is laid over its own way, so the meadow no longer looks stamped.
- **Sandbags:** no two bags are alike. New tan bags sit beside weathered grey-green ones, and the walls are less
  glaring in the sun.
- **Performance:** under the leaves, trunks and boughs now use the lighter detail level baked with the scans. A
  tree averages about 10% fewer triangles than before, even with the second stems.

![Before: one tree shape in one green, round shrubs](changelog/v2.4.0/no-two-trees-alike/meadow-before.jpg)

![Sandbags filled from different stacks, some new, some weathered](changelog/v2.4.0/no-two-trees-alike/fob-after.jpg)

![Before: a wall of identical pale bags](changelog/v2.4.0/no-two-trees-alike/fob-before.jpg)

</details>

#### Less drawing beyond the battlefield

The game draws the hills beyond the battlefield in patches, so looking into the map lets it skip off-screen terrain.

<details>
<summary>Explore this change</summary>

In the attack scenario at 80 m zoom, the renderer reported about 811,000
primitives in the sampled frame, down from 970,000. The comparison used the
Low preset at 800 × 450 with the Compatibility renderer.

</details>

#### Menus and battle panels open when you need them

The title menu waits until you open the server browser, lobby, host setup, or sign-in form to build that screen. Battles do the same for the Field Manual, statistics, Settings and the controls reference.

<details>
<summary>Explore this change</summary>

Opening a Field Manual entry directly builds just that model. Reopening the Field Manual takes you back to the entry you were reading. Settings builds each tab on its first visit. Holding Tab and opening statistics from the pause menu share the same panel.

</details>

#### The main menu appears sooner

The operation, mission, service record and insignia panels are built the first time you open them and reused on later visits.

<details>
<summary>Explore this change</summary>

In a headless desktop run, the opening menu built 496 UI nodes, down from 1,174.

The browser game also waits until you open a screen that needs battlefield code to compile it. That screen can take a moment to open the first time.

</details>

#### Dials for cars and trucks, a laying panel for the guns

At the controls of a car, a truck, a self-propelled gun or a rocket launcher you now get that vehicle's own instruments: a dial cluster in the seat, the weapon's real sight, and a gun-laying panel that shows where the round will fall.

![Laying a Scorcher: bearing and elevation in mils, range, time of flight, charge, and the fall of shot on the plan and on the ground](changelog/v2.4.0/pilot-hud-wheeled-artillery/gun-laying.jpg)

<details>
<summary>Explore this change</summary>

- **In the seat of a car:** a tachometer that climbs through the gears, a speedometer, fuel, temperature and
  volts, the gear you are in, and lamps for the brake, blackout lights and a hurt engine. A damaged vehicle runs
  hot and lights its warnings.
- **Trucks, vans and supply haulers** get a lorry's plainer panel: speed, fuel, temperature and brake air.
- **Through the sight** you look through what the weapon really has: a ring and post on a pintle machine gun, a
  reflex window on the lighter guns, a remote weapon station's screen with range, rounds and field-of-view
  brackets, a missile launcher's tracking sight whose gate closes on the target it has hold of, and a telescope
  with a range ladder on a recoilless rifle.
- **Self-propelled guns and rocket launchers** get a gun-laying panel: the bearing the piece is laid on and the
  one you have ordered, elevation, the range that gives, the round's time of flight, the charge, and whether she
  is ready, laying, firing or loading. Western pieces read in 6400 mils, eastern ones in 6000.
- **Fall of shot:** a plan with the gun at the middle shows its shortest and longest reach and where the round
  will land, with the spread to expect; the same point is marked on the ground in the outside and hatch views.
- **Rocket launchers** show their tubes emptying as the ripple fires and filling as they reload.

![A Humvee's seat: tachometer, speedometer, fuel, temperature, volts, the gear and the lamps](changelog/v2.4.0/pilot-hud-wheeled-artillery/dial-cluster.jpg)

![A remote weapon station's screen: range, belt, bearing, and the brackets of the next magnification](changelog/v2.4.0/pilot-hud-wheeled-artillery/weapon-station.jpg)

![Through a gun's panoramic telescope, graduated in mils](changelog/v2.4.0/pilot-hud-wheeled-artillery/panoramic-telescope.jpg)

![A Sandstorm laid on its target: tubes, bearing, range and the fall of shot](changelog/v2.4.0/pilot-hud-wheeled-artillery/rocket-launcher.jpg)

</details>

#### Rockets, missiles, bombs and sabots in flight

RPGs light their motor clear of the firer and burn out, anti-tank missiles fly on their tracking flare, 40 mm grenades lob visibly to their bursts, Grad rockets climb on a burning motor, bombs fall under their air bag, tank shot sheds its sabot, and shells draw a fine thread.

[Watch: A ripple of Grad rockets at night: each climbs on its flame and lights its own smoke, then burns out and coasts on.](https://web-production-5a4c1.up.railway.app/changelog/#v2.4.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.4.0/projectiles-in-flight/grad-ripple-night.webm))

<details>
<summary>Explore this change</summary>

- **RPGs** are drawn as RPG rounds: the long pointed warhead, the motor and the finned tail. Each leaves the
  tube dark, kicked out by its booster, and lights its motor a dozen metres out with a spurt of flame, so the firer
  isn't in the blast. It burns for about a second, leaving a thin smoke trail that swells behind it, then flies the
  rest of the way dark. Its folded fins spring out on their hinges as it leaves the tube, and it spins on them.
  A recoilless gun's round does the same about twenty metres out and carries a tracer.
  A helicopter's rockets leave their pods already burning. A shoulder-fired anti-aircraft missile's motor is spent
  after a couple of seconds as well, so a long shot coasts the last of the way at the end of its trail.
- **Anti-tank missiles** have their wings, a stand-off probe on the nose and the two side jets of the flight motor,
  and the tracking flare at the tail that the launcher's sight follows. They roll slowly as they fly and weave
  a little about their line as the guidance corrects them.
- **Grad rockets** are drawn as rockets now, nearly four metres long from the Coalition's launchers and three from
  everyone else's. Each climbs on a white-hot flame and a thick white trail that its flame lights orange at night,
  then burns out and coasts the rest of the way. A ripple fired at night is a column of fire going up.
- **Bombs** dropped by a jet are proper 500 lb bombs. Behind each one, an air bag fills on its tether as it leaves
  the rack. The bag shakes in the airflow and stands the bomb on its nose, which is why it comes down so steeply.
- **Tank shot** fired at a vehicle sheds its sabot. Three alloy petals peel off just out of the muzzle and tumble
  away short of the target. A tank round's tracer is a short orange dash by day and a long streak only at night.
- **40 mm grenades** from a grenade machine gun can be seen now: a dark blur lobbing out to the target. Each burst
  comes when its grenade gets there, not the moment it's fired, and a cannon's high explosive bursts when its
  tracer arrives.
- **Mortar bombs and shells** leave one fine grey thread you can follow down their arc, instead of a few
  scattered puffs.

![An RPG round close up, by day and at night: a dark rod in a string of glowing puffs before, the warhead, motor and finned tail with its jet streaming back over them now](changelog/v2.4.0/projectiles-in-flight/rpg-before-after.jpg)

![An anti-tank missile at night: a thin rod in a ball of flame before, the missile with its wings, two side jets and the tracking flare at its tail now](changelog/v2.4.0/projectiles-in-flight/atgm-before-after.jpg)

![A Grad rocket at night: a string of dark puffs with a glowing ball before, a burning motor and a trail lit by it now](changelog/v2.4.0/projectiles-in-flight/grad-before-after.jpg)

![A bomb from a jet: a dark block before, a 500 lb bomb under its air bag now](changelog/v2.4.0/projectiles-in-flight/bomb-before-after.jpg)

![An artillery shell's arc: scattered pale puffs before, one fine thread now](changelog/v2.4.0/projectiles-in-flight/shell-before-after.jpg)

![A tank's shot leaving the muzzle, its sabot petals tumbling away](changelog/v2.4.0/projectiles-in-flight/sabot.jpg)

[Watch: RPGs at night: each leaves the tube dark, lights its motor a dozen metres out, and burns for a second, lighting its smoke and the ground under it.](https://web-production-5a4c1.up.railway.app/changelog/#v2.4.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.4.0/projectiles-in-flight/rpg-night.webm))

</details>

#### Big battles run lighter while the front is quiet

Soldiers holding a position with nothing happening around them now take much less of the simulation's time, so large battles keep up better, especially between the fights.

<details>
<summary>Explore this change</summary>

- A man at a halt with no enemy seen or reported, no fire coming in, and nothing to reload now updates his stance,
  weapon and idle habits a few times less often. Nothing he does looks or plays differently.
- He's back to full attention as soon as anything happens: an enemy spotted, a shot fired, rounds coming in or
  an order to move.
- In a 500-soldier battle where the two sides hold their ground, the simulation's work per step fell by about a
  fifth. Fighting soldiers cost what they did before.

</details>

#### Helicopter rockets ripple off the pods

A helicopter's rocket salvo no longer leaves all at once: the rockets ripple off the pods, left and right in turn, an eighth of a second apart, and stream down on the target one behind another.

![An attack helicopter's salvo, a third of a second and two-thirds of a second after it fires: two pairs side by side before (left), one rocket after another now (right)](changelog/v2.4.0/rocket-pods-ripple/ripple-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Rocket salvos:** a helicopter's rockets used to leave all in the same instant, two by two. Now they ripple
  off the pods one at a time, left and right in turn, as a pilot holding the trigger fires them, and stream down
  on the target one behind another. Each still goes where it would have.

</details>

#### A new battlefield's routes are plotted faster

Working out the routes across a new map, the longest single step of laying one out, takes about half a second less on Windows and Linux.

<details>
<summary>Explore this change</summary>

- **Plotting the routes.** Before a battle starts, the game works out what it costs to cross every small patch
  of the map between each pair of ways in and out of it: a few hundred thousand short searches, and the longest
  step of laying out a battlefield. That searching now runs in the game's native code on Windows and Linux, and
  the step takes about a quarter less time (around 1.5 seconds rather than 2 on the four-core computer measured).
- You notice it when a battle can't be laid out ahead of time: one started straight after launch, or straight
  after changing its settings.
- The routes are the same ones, to the last decimal: units take the paths they took before.

</details>

#### See what you've selected, and what's under the cursor

Selected men stand in a crisp accent ring and selected vehicles inside four corner ticks, readable from the command camera; the squad or vehicle under the cursor is marked too, lighter, or in the enemy side's colour for an enemy you can see.

![The cursor on an enemy cell in sight: its men are marked in the enemy side's colour.](changelog/v2.4.0/selection-and-hover-marks/enemy.jpg)

| Before | After |
| --- | --- |
| ![Before: From the command camera: two squads and an IFV selected, the cursor on a third squad. Before, the men's thin blue rings all but vanished at this height and the squad under the cursor had no mark at all.](changelog/v2.4.0/selection-and-hover-marks/command-before.jpg) | ![After: From the command camera: two squads and an IFV selected, the cursor on a third squad. Before, the men's thin blue rings all but vanished at this height and the squad under the cursor had no mark at all.](changelog/v2.4.0/selection-and-hover-marks/command-after.jpg) |

*From the command camera: two squads and an IFV selected, the cursor on a third squad. Before, the men's thin blue rings all but vanished at this height and the squad under the cursor had no mark at all.*

| Before | After |
| --- | --- |
| ![Before: Closer in: the selected squad's rings in the accent, the squad under the cursor in white.](changelog/v2.4.0/selection-and-hover-marks/close-before.jpg) | ![After: Closer in: the selected squad's rings in the accent, the squad under the cursor in white.](changelog/v2.4.0/selection-and-hover-marks/close-after.jpg) |

*Closer in: the selected squad's rings in the accent, the squad under the cursor in white.*

<details>
<summary>Explore this change</summary>

- **Selected:** a thin ring at each man's feet and four corner ticks round each vehicle, in the interface's accent.
  They lie on the ground and tilt with the slope, and their lines never thin out to nothing, so a selection reads
  from the command camera as well as from beside the men.
- **Under the cursor:** the whole squad (or the vehicle) gets the same marks, lighter and in white, or in the enemy
  side's colour for an enemy, flickering on as the cursor arrives. Pointing at a squad's row in the order of battle or its symbol on the
  map marks it on the ground too.
- **Only what you can see:** enemies hidden by the fog of war are never marked.
- **Behind cover:** where a house, a tree or a hull hides a mark, a faint copy of it shows through, so a squad you've
  selected behind a building is still easy to find.

![A selected squad behind a house: a faint copy of its rings shows through the roof.](changelog/v2.4.0/selection-and-hover-marks/behind-a-house.jpg)

![Top: the cursor on a tank (white ticks; the selected IFV in the accent), and the selection at night. Bottom: the browser version, before and after.](changelog/v2.4.0/selection-and-hover-marks/more-views.jpg)

</details>

#### Smoke and dust that billow like the real thing

Fire smoke, smoke screens, collapsing walls, vehicle dust and the puffs a shot throws up now roll and billow and thin into wisps, instead of stacking up as round puffs. Burning roofs no longer grow a row of flames along the ridge.

![A heavy shell's dust, a burning house with a wall down in its dust, and a technical brewing up, with effects at their highest](changelog/v2.4.0/smoke-and-dust/gallery.jpg)

| Before | After |
| --- | --- |
| ![Before: A burning house, a wall coming down beside it and a technical brewing up: the smoke and dust billow and thin away instead of stacking up in round puffs.](changelog/v2.4.0/smoke-and-dust/house-before.jpg) | ![After: A burning house, a wall coming down beside it and a technical brewing up: the smoke and dust billow and thin away instead of stacking up in round puffs.](changelog/v2.4.0/smoke-and-dust/house-after.jpg) |

*A burning house, a wall coming down beside it and a technical brewing up: the smoke and dust billow and thin away instead of stacking up in round puffs.*

| Before | After |
| --- | --- |
| ![Before: A smoke grenade's screen on the Low setting: one rolling bank instead of separate balls of cotton wool.](changelog/v2.4.0/smoke-and-dust/screen-before.jpg) | ![After: A smoke grenade's screen on the Low setting: one rolling bank instead of separate balls of cotton wool.](changelog/v2.4.0/smoke-and-dust/screen-after.jpg) |

*A smoke grenade's screen on the Low setting: one rolling bank instead of separate balls of cotton wool.*

<details>
<summary>Explore this change</summary>

- **Smoke that billows:** a burning house, a wood or a field puts up a column that rolls and billows, is lit
  orange by the flames only where it leaves them, and frays into rags as it climbs and drifts downwind. Grass
  smoke is thinner and paler than a house's, and a fuel fire's is still black.
- **Dust:** a wall coming down, a shot striking the ground and a vehicle driving over dry ground raise dust that
  rolls and spreads like dust, in the colour of what it came from, instead of white puffs.
- **Smoke screens** on the lower settings (and in the browser) build up as one rolling bank hugging the ground,
  with no gaps to see through.
- **Burning roofs:** flames pour out of the holes the fire has burnt through the roof, with only a few tongues
  licking up along the ridge, instead of a row of flames along its whole length.

</details>

#### The town square's bollards are cast iron

The bollards where the square meets its streets are now cast-iron posts in gloss black, a row of them 1.6 m apart, set through the paving in a ring of mortar, with a band of reflective sheeting under a domed cap and a ball on top, chipped and scored where traffic hits them.

[Watch: Matched seed-3 pre-final/final art: both rows, flush mortar ring, revised plinth and reflector. Separate-ref Compatibility / llvmpipe software fixture; road shading also differs. Fine wear needs a larger view. Forward+ bounce lighting unverified.](https://web-production-5a4c1.up.railway.app/changelog/#v2.4.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.4.0/street-bollards/bollard-motion.webm))

<details>
<summary>Explore this change</summary>

- **Each bollard** is one casting of the old pattern, its mouldings crisp: a plinth, a gently tapering shaft, square
  beads between fillets, a round cornice that oversails the neck, and a dome with a ball on top. It stands just
  under a metre above the paving.
- **Gloss black paint** all over, the sky in its dome and the sunlit paving in its foot. At bumper height on the
  side facing the street it's chipped here and there through to the grey primer and the iron, and scored by
  bumpers; the road's dust has dried to a faint film round its foot.
- **A band of reflective sheeting** stuck round its neck, a shade grubbier towards its lower edge; on some posts
  it's half torn away, leaving a strip of glue.
- **Set into the paving**: each post goes down through a round hole drilled in the slabs, the gap filled flush
  with mortar gone dark with the street's dirt.
- **A row, not a scatter**: a post every 1.6 m along each street side, too close for a car to get between.
- **Bounce light** no longer lifts black gloss paint to a pale tan where it stands on sunlit paving.

![The square's bollards from the battle camera and from the closest zoom, before and after](changelog/v2.4.0/street-bollards/comparison.jpg)

![One bollard from a man's eye, up close, at its foot, and a post whose band is torn half away, before and after](changelog/v2.4.0/street-bollards/close-up.jpg)

![Bounce light before and after: black paint stays black on sunlit paving; a parked car is as it was](changelog/v2.4.0/street-bollards/bounce-light.jpg)

</details>

#### Buildings, vehicles and props draw faster

Only the paving that a shell hole or trench cuts through can now cut itself away, so everything else drawn with the shared surface material gets the graphics card's fast depth and shadow path back.

<details>
<summary>Explore this change</summary>

The shared surface material (walls, roofs, vehicles, props, paving) could cut a hole in itself over a crater or a trench, though only the paving ever did. A material that can cut holes loses Godot's cheap depth-only draw for the depth pass and the shadow maps, so every wall and vehicle paid for the paving's holes.

- Paving now has a copy of the material that cuts; everything else uses one that never does.
- Nothing looks different: paving still opens over craters and trenches.
- Paving inside a building's merged town batch still batches, and still takes snow.

</details>

#### Faster fog of war

On elevated maps, refreshing fog on the battlefield and minimap takes less CPU time, especially when many units are holding position.

<details>
<summary>Explore this change</summary>

In a headless Godot 4.7.2 benchmark with 64 stationary observers covering
13,781 visible cells, median CPU time to prepare a fog redraw fell from
7.32 ms to 0.04 ms over 82 refreshes. The renderer now draws those cells
with one texture and reuses it while the terrain and sight coverage stay the same.

</details>

#### The water's edge

River banks, ponds and beaches are dressed: reeds in seed, cobbles and stranded branches, lily pads and duckweed, white water over the fords, a tide line of weed and driftwood along wider sand, and crabs that run for the sea.

![A pond's edge: sedge up the bank, reeds in seed standing in the shallows, lily pads rafting beyond them](changelog/v2.4.0/the-waters-edge/pond-after.jpg)

<details>
<summary>Explore this change</summary>

- **Reeds:** short sedge grows up the bank and taller stems stand in the shallows. Some carry brown seed
  heads, and here and there a bed has died back to straw.
- **River banks:** cobbles lie in nests on the bare gravel, with a boulder or a stranded branch among them,
  dark and slick where the water laps them. The bank runs down into the water in one slope, so the
  water's edge wanders where it used to step.
- **Ponds:** lily pads raft over the shallows, a few in flower, and a film of duckweed gathers on still
  water under the banks.
- **Fords:** where a river runs shallow over its stones it breaks into short, quick ripples flecked with white.
- **Beaches:** the sand is wider, reaching up to where the turf begins in a frayed edge. The tide has left a
  line of weed, shells and driftwood along it, with an older storm line above and shingle below. Each wave
  runs up the sand in lobes behind a soft lip of froth, and the wet sand it leaves ends in scallops.
- **Shallows** off a beach deepen in colour evenly: the breaker no longer rules a line across them.
- **Crabs** sit about the sand and scuttle a few paces sideways. Come within a few metres, or put a round
  near one, and it runs sideways down the beach and is gone under the water. They come with the Wildlife setting.
- No meadow grass grows on the sand any more.
- The stones, branches and lilies come with the grass, so there are none at Grass Off.

![The same bank before](changelog/v2.4.0/the-waters-edge/pond-before.jpg)

![The pond from higher up: lilies over its shallows, duckweed under the banks](changelog/v2.4.0/the-waters-edge/lilies-after.jpg)

![The same pond before](changelog/v2.4.0/the-waters-edge/lilies-before.jpg)

![A river: its edge wanders, the reed beds vary in height and colour, pale cobbles lie on the bare stretches](changelog/v2.4.0/the-waters-edge/river-after.jpg)

![The same river before: a waterline cut in steps](changelog/v2.4.0/the-waters-edge/river-before.jpg)

![A ford: the river breaks into short ripples over the stones, with boulders at its edge](changelog/v2.4.0/the-waters-edge/ford-after.jpg)

![The same ford before](changelog/v2.4.0/the-waters-edge/ford-before.jpg)

![A beach in evening light: sand up to the turf, driftwood and weed where the tide left them, the wet sand's edge in scallops](changelog/v2.4.0/the-waters-edge/beach-after.jpg)

![The same beach before: a narrow strip of sand with nothing on it](changelog/v2.4.0/the-waters-edge/beach-before.jpg)

![Crabs out on the wet sand below the tide line](changelog/v2.4.0/the-waters-edge/crabs-after.jpg)

![Surf: the shallows deepen evenly in colour out to the breaker](changelog/v2.4.0/the-waters-edge/surf-after.jpg)

![The same surf before](changelog/v2.4.0/the-waters-edge/surf-before.jpg)

</details>

#### Rivers and coasts are cheaper to draw

Rivers and ponds skip the ocean swell calculation. Sunlight on the shallows takes less work to draw on High and Ultra water quality.

<details>
<summary>Explore this change</summary>

Water reflections reuse depth samples. Changing terrain reflections or switching between Medium and High water quality also keeps the existing water tiles in place.

In a 640×360 software-rendered test of the sunlight pattern alone, with half the pattern too fine to see, median render time fell from 5.30 ms to 2.48 ms. The resulting image matched pixel for pixel.

</details>

#### Your own game builds its battle sooner

Once the battlefield reaches your game, the buildings in view go up in about half as many frames of the loading screen, and the ground's light and the far mountains are worked out on every core instead of one.

<details>
<summary>Explore this change</summary>

- **Buildings go up several to a frame.** Behind the loading screen your game builds and joins up the buildings,
  walls and trees your opening view shows. It was taking a little of that work each frame and drawing a frame of
  the loading screen in between: a town in view took 164 frames, and now takes 91.
- **The ground's light on every core.** The light and shade baked into the ground (which hollows are dark, which
  slopes the sun reaches, where water runs) took about a second and a half on one core. Shared out over four it
  takes about one, and comes out the same picture.
- **Joined-up scenery is packed in the background.** Each block of buildings and trees is joined into a few
  large meshes so it draws quickly. Packing those for the graphics card (about five milliseconds apiece, several
  to a block) now happens on another core, behind the loading screen and in play alike, so a town scrolling
  into view takes that much less out of each frame.
- **The far mountains don't hold anything up.** The country beyond the map is worked out in the background while
  the rest of your view is put together.
- **The menu gets your view ready.** While you're in the menu, the game now reads the ground's textures and the
  soldiers' models it used to read behind the first battle's loading screen, and builds the trucks of the opening
  supply convoys. On the computer measured that was about three seconds of the first loading screen, and a
  second and a half of every one after.
- **Less waiting on a ready battlefield.** With everything built, the loading screen stayed up another second and
  more before it lifted. It now lifts after about half a second.
- The battlefields are the same: nothing here changes a map, only how soon you see it.

</details>

### Fixed

#### Soldiers walk when they walk, wherever you see them

Men moving off from a wall they were firing over walk properly instead of gliding in a stiff stand-in pose, a dazed man stumbles along with his rifle slung, and distant soldiers stride whenever they move, firing on the move included.

![The pose gallery, before (top) and after (bottom): the dazed man in the centre used to walk off with his rifle up; now he stumbles along with it slung](changelog/v2.4.0/animation-follows-movement/dazed-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Leaving a wall:** a soldier who was firing over a wall walks or runs off along it with the normal stride
  instead of switching to a stiff stand-in walk. Standing at the wall still uses the over-the-wall firing pose.
- **Dazed:** a man stunned by a blast reels where he stands and stumbles when he moves, rifle slung.
- **From afar:** distant soldiers stride whenever they are actually moving, including while firing or reloading
  on the move, and stand still when they stop, whatever they were ordered to do.

</details>

#### No stray second game after opening a link

Opening a Frontline link with the game already running could leave a second copy stuck in the background. That copy now exits as soon as it passes the link to the open game.

#### The order preview shows in solo battles again

With a squad selected, the dots that show where each man will go, and the cover he'll find there, were missing in battles and missions played on your own. They're back.

![Five places for five men, and what cover the ground gives](changelog/v2.4.0/order-preview-solo/places.jpg)

| Before | After |
| --- | --- |
| ![Before: A rifle squad selected in a mission played solo: the men's places and the cover there show by the cursor again.](changelog/v2.4.0/order-preview-solo/before.jpg) | ![After: A rifle squad selected in a mission played solo: the men's places and the cover there show by the cursor again.](changelog/v2.4.0/order-preview-solo/after.jpg) |

*A rifle squad selected in a mission played solo: the men's places and the cover there show by the cursor again.*

<details>
<summary>Explore this change</summary>

- Playing solo (a mission, or a battle against the AI) or in a battle you joined, pointing at the ground with a squad selected showed
  nothing:
  no dots for the men's places, no note of the cover there. Battles you host for others always showed them.
- The preview places the squad where the order will: beside a wall you point at rather than in it, on the near
  side of deep water, and all on one side of an obstacle.

</details>

#### Vehicles raise dust on every setting

On Low and in the browser a vehicle driving over dry ground now leaves a plume of dust hanging along its route and drifting off downwind, where before it raised almost none.

![Seen from low down behind the column: a warm haze thrown up off the road, drifting off across the field](changelog/v2.4.0/vehicle-dust-on-low/detail.jpg)

| Before | After |
| --- | --- |
| ![Before: A convoy on a dirt road on the Low setting: a trail of dust behind it drifting off across the field, where before there was none.](changelog/v2.4.0/vehicle-dust-on-low/before.jpg) | ![After: A convoy on a dirt road on the Low setting: a trail of dust behind it drifting off across the field, where before there was none.](changelog/v2.4.0/vehicle-dust-on-low/after.jpg) |

*A convoy on a dirt road on the Low setting: a trail of dust behind it drifting off across the field, where before there was none.*

<details>
<summary>Explore this change</summary>

- **Dust you can see from afar:** with volumetric fog off (the Low setting and the browser) a vehicle's dust
  sat as small puffs pressed flat on the ground and barely showed. It now billows up behind the vehicle into one
  continuous haze that hangs along its route and drifts away downwind.
- **Dust that looks like dust:** a fine, warm haze with faint wisps in it, thickest near the ground and glowing
  when the sun is behind it, instead of the rolling billows of smoke. This holds on every setting.
- With volumetric fog on, the air still carries the dust as before, so the two never double up.

</details>

## v2.3.1: Battles load faster

*6 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.3.1)

### Improved

#### Battles load faster

Laying out a battlefield takes about half as long: the ground, the town, the woods and the routes across them are worked out in about six seconds where they took eleven and a half.

<details>
<summary>Explore this change</summary>

- **Half the wait for the map.** A full 1 km battle's ground, water, town, farms and woods are laid out in about
  3.7 seconds, where they took 6.8: that is the stretch of the loading screen before the battlefield starts to
  appear.
- **Routes in half the time, too.** The cover map and the network of routes your men and vehicles plan their moves
  on are ready in about 2.5 seconds rather than 4.8, so the battle starts sooner once the map is up.
- **No more frozen loading screen for the town's furniture.** Your own game used to stop for a few seconds
  building every fence, lamp, bench and road verge on the map before it showed you the battle. It now builds
  what your opening view shows and brings the rest in over the battle's first half minute, nearest first, as it
  already does with buildings.
- **The same battlefields.** A seed gives exactly the map, the cover and the routes it gave before; only the wait
  is shorter.
- Measured as the average of three different maps on a four-core computer.

</details>

#### Fast ropes that look like ropes

The ropes helicopters put their men down are now thick plaited fast ropes that hang, sway and coil on the ground, and the men slide down them hands and boots on the rope.

![A Ghost Hawk over a walled yard: the ropes bow in the rotor wash, their tails coiled on the ground](changelog/v2.3.1/fast-rope-look/fast-rope.jpg)

<details>
<summary>Explore this change</summary>

- **The ropes** were two straight rods. Now each runs out of its door under its own weight, hangs bowed and
  stirring in the downwash, pulls straight under the men on it and leaves a few metres of tail coiled on the
  ground. It casts a shadow.
- **The men** no longer climb down as if on a ladder. They slide as they really do, with no harness: hands on the
  rope in front of the face, knees up and boots clamped round it, rifle slung across the back.
- **When the last man is down** the ropes are cast off rather than hauled in: they fall where they hung and lie
  there for a few seconds.
- Nothing about how fast-roping plays has changed.

![Two men near the foot of the ropes: gloves on the rope, boots clamped round it, rifles slung](changelog/v2.3.1/fast-rope-look/on-the-rope.jpg)

</details>

#### Helipads laid out as forward landing pads

A helipad is a forward landing pad now: the Coalition's aluminium landing mat or the Rebels' old cracked concrete, laid to the ground on a bed of gravel and worn by the helicopters, with a full-size windsock, a fuel point and a fire point beside it.

![Both sides' helipads where their commanders build them in a battle, from the battle camera, before and after](changelog/v2.3.1/helipad/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The Coalition's pad** is aluminium landing mat: long panels laid in a staggered bond under a dark olive-drab non-skid coat, dusted khaki toward its edges, dust packed along the joints so the grid reads from the battle camera, the coat worn through to bright bare metal where the wheels come down, a stencilled pad number. **The Rebels'** is an old concrete slab: poured in bays, cracked, dark algae in its joints, stained where water stood, patched with new concrete, its edge broken back in ragged scallops with broken pieces and rubble lying off it, its pad number stencilled on again. They mark its edge with half-buried tyres, their sidewalls painted white and their treads left black.
- **Laid to the ground:** a pad follows the fall of the ground under it and sits on a bed of gravel and bare earth, built up where the ground drops away.
- **Worn by use:** the downwash scours the ground round a pad back to bare soil and thins the grass round it, further downwind; a truck track or a footpath runs to it from the nearest base. The paint is worn where the wheels come down, with soot and oil stains round the H. No two pads wear the same, and the grass no longer grows up through a pad built mid-battle.
- **Round it:** a full-size windsock in faded orange on a thin hoop, half filled by the breeze, tapering and rippling as it bends over and hangs; a cloth flag; the Coalition's fuel bladder in a lined pit inside an earth bank off the pad's corner, sandbags along its crest, its hose run past a pump to a nozzle at the pad's edge (the Rebels' fuel is a stack of faded, rusting drums with a hand pump, their windsock on a scaffold tube in a drum of concrete); a wheeled fire extinguisher (the Rebels' a sand drum); chocks.
- **Room round it:** nothing can be built within 5 m of a pad's edge, and a pad can't be laid within 5 m of another building, so the windsock, the fuel point and a helicopter's rotors have their room.

![Close up: the Coalition's landing mat and fuel pit, the Rebels' concrete pad, and a pad on sloping ground, before and after](changelog/v2.3.1/helipad/closeup.jpg)

</details>

#### A clearer battlefield: map and key stats stay, lists come when needed

The minimap, the status line and your objectives stay on screen; the order of battle, fire missions and log stay out of sight until you move the cursor to their edge. Warnings and newly pinned or broken squads still show.

![The same moment: before, every list up; after, the battle with the map and key stats, the left column when the cursor goes to it, and how a pinned squad and a warning still get through (staged for the picture)](changelog/v2.3.1/hide-side-panels/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Always on screen:** the minimap, the status line (your side, supply and its rate, units, FOBs, towns and the clock) and a mission's objectives.
- **Out of sight until you reach for them:** move the cursor to the left for the order of battle and fire missions, or to the right for the log. Each comes up at once and fades away when you go back to the battle.
- **Nothing urgent is missed:** cautions, warnings and teammates' chat still appear in the log's place. A squad that has just been pinned, is routing or is low on ammunition, or a vehicle just immobilised or badly hit, gets a line where the order of battle would be for six seconds. Click it to select the unit.
- **Everything is up** for the first seconds of a battle, on the tactical map, and whenever a menu or the message history is open. Your selection and its orders show as before.
- Prefer the lists up all the time? Turn off **Settings > Interface > Hide side lists**.

</details>

#### Squad names when you need them, and one line for one event

Squad names on the map appear when they help, pointing at a unit in the order of battle marks it on the map, and a report several units make at once is one line in the log.

![The same moments before and after: a busy fight (the log) and a quiet advance (the map)](changelog/v2.3.1/right-info/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Squad names on the map** appear when they help: for the units you've selected or are pointing at, ones under fire, ones you've just given an order, and on the tactical map. The rest of the time the symbol and its strength say enough, and the battle isn't buried under names.
- **Pointing at a squad or vehicle** in the order of battle, or on the map, marks it with gold corner brackets, so you can find it at once.
- **The log** puts the same report from several units into one line: "Bravo 1, Charlie 1 and Delta 1 are moving out of the shellfire." That leaves room for the warnings that matter.

Scrolling the order of battle keeps the highlight on the row actually under your pointer, even when the pointer stays still. Reports from different units are grouped for four seconds after the first one. A repeat from the same unit is counted on its line, while a change of urgency and chat messages each get their own line.

</details>

#### Ruined houses' walls break off along their tops

The walls of a house that burned and fell in are broken off raggedly along their tops in their own brick or stone instead of standing to a clean level edge, and the house is burned inside.

[Watch: Fresh matched silhouette, room and garden passes on the current ruin: irregular plaster around the window and render below the crown. Neutral Compatibility / llvmpipe software fixture; no gameplay or hardware claim.](https://web-production-5a4c1.up.railway.app/changelog/#v2.3.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.3.1/ruin-walls/ruin-motion.webm))

| Before | After |
| --- | --- |
| ![Before: A ruin in the town from the command camera (same map, same seed): its walls broken off raggedly along their tops instead of standing to a level edge.](changelog/v2.3.1/ruin-walls/command-before.jpg) | ![After: A ruin in the town from the command camera (same map, same seed): its walls broken off raggedly along their tops instead of standing to a level edge.](changelog/v2.3.1/ruin-walls/command-after.jpg) |

*A ruin in the town from the command camera (same map, same seed): its walls broken off raggedly along their tops instead of standing to a level edge.*

| Before | After |
| --- | --- |
| ![Before: Rendered, brick, stone and weatherboarded ruins: the walls broken off course by course, the rooms sooted from head height up with their fittings scorched and their floors dark under ash, heaps of each house's own brick, stone or charred boards, and a weatherboarded house's walls burned down to charred studs over scorched boards.](changelog/v2.3.1/ruin-walls/houses-before.jpg) | ![After: Rendered, brick, stone and weatherboarded ruins: the walls broken off course by course, the rooms sooted from head height up with their fittings scorched and their floors dark under ash, heaps of each house's own brick, stone or charred boards, and a weatherboarded house's walls burned down to charred studs over scorched boards.](changelog/v2.3.1/ruin-walls/houses-after.jpg) |

*Rendered, brick, stone and weatherboarded ruins: the walls broken off course by course, the rooms sooted from head height up with their fittings scorched and their floors dark under ash, heaps of each house's own brick, stone or charred boards, and a weatherboarded house's walls burned down to charred studs over scorched boards.*

| Before | After |
| --- | --- |
| ![Before: Inside a rendered ruin: the wall sooted charcoal grey from head height up, the plaster broken off round the window and under the break to the brick of the break itself, the glass gone, the frame and reveals charred, the kitchen and radiator scorched, debris along the floor.](changelog/v2.3.1/ruin-walls/room-before.jpg) | ![After: Inside a rendered ruin: the wall sooted charcoal grey from head height up, the plaster broken off round the window and under the break to the brick of the break itself, the glass gone, the frame and reveals charred, the kitchen and radiator scorched, debris along the floor.](changelog/v2.3.1/ruin-walls/room-after.jpg) |

*Inside a rendered ruin: the wall sooted charcoal grey from head height up, the plaster broken off round the window and under the break to the brick of the break itself, the glass gone, the frame and reveals charred, the kitchen and radiator scorched, debris along the floor.*

| Before | After |
| --- | --- |
| ![Before: A rendered wall's break from its garden, the room behind it: the brick stepping back a course and a half brick at a time, the render broken back off it in rounded bites, hairline cracks running down from some of them.](changelog/v2.3.1/ruin-walls/render-before.jpg) | ![After: A rendered wall's break from its garden, the room behind it: the brick stepping back a course and a half brick at a time, the render broken back off it in rounded bites, hairline cracks running down from some of them.](changelog/v2.3.1/ruin-walls/render-after.jpg) |

*A rendered wall's break from its garden, the room behind it: the brick stepping back a course and a half brick at a time, the render broken back off it in rounded bites, hairline cracks running down from some of them.*

<details>
<summary>Explore this change</summary>

- **A ruin's walls break off raggedly** along their brick courses or stones: each broken course ends on its own
  joints, stepping back a course and a half brick at a time, highest at the corners and between the windows, lowest
  over the windows.
- **The face and the room's side break apart,** each to its own height with the broken core lower between them; a
  stone house's top course is its own stones, settled askew.
- **On a rendered house the break is the brick under the render,** the render broken back off it in rounded bites
  large and small, its thickness showing as a pale lip, hairline cracks running down from some of the bites.
- **A burned house is burned inside.** Its rooms' walls are sooted a charcoal grey from about head height up,
  smoke-stained below, the plaster broken off most under the break and round the windows; the window glass is gone,
  the frames and reveals are charred, and the kitchen units and radiators are scorched dark; the floor is dark under
  grey drifts of ash, with the rafters that fell lying in charred lengths and fallen plaster and tiles along the
  walls. A stone house's rooms are stone, not brick, behind their plaster.
- **A weatherboarded house burns rather than breaks:** its walls burn down to charred studs standing at their own
  heights over boards burned back raggedly, charcoal at the burned edge running down through scorched wood into the
  paint.
- **What falls is what the house was built of:** heaps of its own brick or stone (charred boards for a
  weatherboarded one), lumpy, with pieces down their slopes, and its own brick or stone lying at the foot of its
  walls.
- The walls give the same cover as before.

![The break up close in brick, stone and weatherboard, and the ruin in the town from its garden](changelog/v2.3.1/ruin-walls/close-up.jpg)

[Watch: Weatherboard ruin: the former solid stepped outline compared with the current exposed charred studs and shorter boards. Matched exterior and oblique views, separate-ref neutral Compatibility / llvmpipe software fixture; no gameplay or hardware claim.](https://web-production-5a4c1.up.railway.app/changelog/#v2.3.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.3.1/ruin-walls/timber-motion.webm))

</details>

#### The website's 3D models no longer download the whole game

Turning over one vehicle in the website's Field Manual used to download the entire game first, about 250 MB. It now downloads about 40 MB and starts by itself, without asking.

<details>
<summary>Explore this change</summary>

- **A sixth of the download:** the Field Manual's 3D viewer fetches the game without its battlefield photographs
  (ground, town walls, foliage, the sky, the soldiers' detailed models), none of which a model on the stage shows.
  Vehicles, buildings and soldiers look exactly as they did.
- **No more asking first:** the download is small enough that the first model you open simply loads.
- **Air support still flies:** the gun runs and air strikes you can watch from a vehicle's page keep their real
  explosions.
- Watching a battle on the website downloads everything, as before.

</details>

#### Wildlife detail by distance

Animals carry their finest detail (eyes, beaks, toes, small fins, the grain of fur and feathers) only up close, and simpler models further off, so lots of wildlife costs less.

![The same animals at the near, middle and far levels of detail (top to bottom), seen from close up to show what each keeps.](changelog/v2.3.1/wildlife-detail-levels/levels.jpg)

<details>
<summary>Explore this change</summary>

- Each animal now has three levels of detail, chosen by how far it is from the camera and how big it is: a sparrow
  simplifies a few metres off, a bear well over a hundred.
- **Near**: everything, with eyes, a bird's toes, a deer's muzzle band and brow tines, a fish's side fins and the fine
  grain of fur and feathers.
- **Middle**: the eyes, toes and small fins go and bodies are built from fewer sides; coats keep their colouring
  and markings but lose the grain.
- **Far**: the plainest shape, a quarter to half the triangles of the near model, with the markings gone too.
- The distances follow Settings > Graphics > View distance / detail.

</details>

### Fixed

#### The browser build draws the ground and the town again

In the browser, and on computers that fall back to the compatibility renderer, the ground drew flat white and the town's buildings went missing. Both are back.

![A town on fire in the browser build: the grass, the watchtower, the burning house and the car all drawn](changelog/v2.3.1/browser-ground-and-town/fire.jpg)

| Before | After |
| --- | --- |
| ![Before: The same view in the browser build: the town square's houses and the ground are drawn again.](changelog/v2.3.1/browser-ground-and-town/before.jpg) | ![After: The same view in the browser build: the town square's houses and the ground are drawn again.](changelog/v2.3.1/browser-ground-and-town/after.jpg) |

*The same view in the browser build: the town square's houses and the ground are drawn again.*

<details>
<summary>Explore this change</summary>

- The ground, roads, paving, buildings and vehicles asked the graphics card for more textures at once than a browser
  allows, so they weren't drawn at all. They now keep within the limit.
- To fit, the browser build does without a few fine details the desktop build keeps: the ground's small-scale relief,
  the grain in brick, plaster and asphalt, the worn patches on armour and the soft shade
  under men and vehicles. The desktop build looks as it did.

</details>

## v2.3.0: Air defence in depth: missile trucks, shoulder-fired teams and flares

*6 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.3.0)

### New

#### Air defence in depth: missile trucks, shoulder-fired teams and flares

Both sides get a long-range missile truck and a two-man anti-aircraft team. Gunships answer with flares that can draw a heat-seeker off, and the jets and gunships flying fire support can now be hit, driven off and shot down.

![An S-750 Rhea's missile, thrown out of its tube unlit, lights its motor above the truck](changelog/v2.3.0/air-defence/rhea.jpg)

<details>
<summary>Explore this change</summary>

- **Missile trucks:** the Coalition's MIM-145 Defender and CSAT's S-750 Rhea (Factory, after the new doctrine step
  Area Air Defence). Four radar-guided missiles that reach 300 m, far beyond any gun, and a radar that shows your
  side every helicopter and drone within 320 m that the ground doesn't hide. The truck must stand still for five
  seconds before it can fire, can't hit anything closer than 60 m, reloads slowly, has no armour and can do
  nothing about troops or tanks. Keep it back, and keep an ammunition truck near it.
- **Launches after the real thing:** every anti-aircraft missile is the size of the round it's modelled on and leaves
  the way that round does. The Defender's comes out of its raised canister on a small flame that builds to the full
  plume, and flies straight before it turns for its target. The Rhea's is thrown out of its tube unlit and lights its
  motor in the air above the truck. A shoulder-fired missile is kicked clear of the tube before its motor lights.
- **Anti-aircraft teams:** an AA team (Coalition) or an Igla team (Rebels) from the Barracks. The gunner carries
  three heat-seeking missiles good to 120 m: one shot, then a long reload. He fires only at aircraft.
- **Flares:** attack helicopters, the A-10s and the big gunships pop flares when a missile is launched at them.
  Flares fool about half the heat-seekers, which fly at the flares and burst there, and they run out; an
  ammunition truck replaces a helicopter's. They do nothing against a missile truck's radar-guided missiles.
  Transport and light helicopters carry none.
- **Fire support can be fought:** jets, gun runs, gunships and drones overhead are now targets for missiles and
  anti-aircraft guns. Hit hard, a pilot breaks off and goes home with the job half done; hit harder, the aircraft
  is shot down. One launcher rarely stops a strike outright, so air defence where the enemy likes to strike blunts
  his air support rather than switching it off.
- **The AI commander** buys anti-aircraft teams and missile trucks when you use the air against it, and keeps its
  helicopters away from ground it knows your air defence covers.
- The Field Manual lists the new units, the missile ranges and which aircraft carry flares.

![The Coalition's MIM-145 Defender fires from its raised canisters](changelog/v2.3.0/air-defence/defender.jpg)

![A Blackfoot throws out flares as a shoulder-fired missile comes up at it](changelog/v2.3.0/air-defence/flares.jpg)

</details>

#### Deer, coyotes and bears in the woods

Deer graze at the edge of the woods, coyotes roam the country and, once in a while, a black bear turns up deep in the trees. All of them run from the fighting.

[Watch: Left: a herd of deer grazing by the trees, heads down, then bounding off with their white tails up when a shot goes off. Right: a black bear sees someone coming, stands up on its hind legs to look, then drops and runs.](https://web-production-5a4c1.up.railway.app/changelog/#v2.3.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.3.0/deer-coyotes-and-bears/woods.webm))

<details>
<summary>Explore this change</summary>

- **Deer** graze in small herds at the edge of the woods, a few steps at a time, heads coming up to look round.
  When men or vehicles come into view they stop and stare. If anything comes closer, or a shot goes off, they
  bound away into the trees with their white tails up.
- **Coyotes**, on their own or in pairs, trot about the country, stop to sniff and pounce on mice in the grass.
  Frightened, a coyote lopes off and then stops to look back.
- **Black bears** are rare and keep to the thickest woods, foraging with their noses down. Now and then a mother
  has a cub at her heels. A bear that sees you coming stands up on its hind legs for a look before it makes off.
  Bears sleep through snowy weather.
- They walk, trot and gallop with proper leg movement and lower their heads to graze. Like the other wildlife they
  only appear on your own screen, never in or near the town, and they can be hit by stray fire. Settings >
  Graphics > Wildlife turns them off with the rest.

</details>

#### Fast-roping from helicopters

Troop helicopters can now hover and put their men down ropes instead of landing: into a yard, a street or a wood where there is no room to set down.

![A Ghost Hawk holds the hover over a walled yard while its rifle squad slides down the ropes](changelog/v2.3.0/fast-roping/fast-rope.jpg)

<details>
<summary>Explore this change</summary>

- **How:** select a transport helicopter with men aboard, press **Shift+U** (or **Fast-rope** on the command
  card) and click the spot. She flies there, hovers about 12 m up, and two ropes drop from the cabin doors.
- The men slide down a pair at a time and form up underneath as their squad. A full squad is down in several
  seconds; then the ropes are hauled in and the helicopter is free again.
- **No landing ground needed.** Only somewhere to stand at the bottom. Click on a roof or in water and they come
  down on the nearest ground beside it.
- **The risk is the hover.** She hangs still until the last man is off. Shot down mid-rope, the men on the ropes
  fall and are hurt, and those still aboard go down with her.
- Order her away part-way through and nobody else leaves the cabin: the men already on the ropes are let down
  first, the rest stay aboard.
- The AI commander ropes its helicopter sections in short of an objective it is attacking, rather than landing
  beside it.

</details>

#### Missile defence: active protection and gun trucks

The heaviest tanks now shoot down rockets and missiles a few metres from the hull, and a new gun truck on each side knocks mortar bombs, shells and rockets out of the sky over a position, until a big salvo swamps it.

![A HEMTT Praetorian: a radar-laid 20 mm rotary gun on a flatbed, guarding the ground round it](changelog/v2.3.0/missile-defence/praetorian.jpg)

<details>
<summary>Explore this change</summary>

- **Active protection.** The M2A4 Slammer UP and the T-140 Angara (and Angara K) carry launchers that fire a charge
  at an incoming rocket, recoilless round or guided missile and break it up just short of the hull. You'll see the
  burst and hear the crack, and you are told when a tank has fired its last charge.
  - The Slammer UP has four charges, covers all round and can meet a missile diving on its roof, but needs a
    second and a half between shots.
  - The Angara has six and reloads faster, but its tubes point where the turret points: nothing covers its rear,
    and a diving missile comes in over them.
  - Nothing stops a tank gun's shot. Two rockets close together beat it (the second arrives while it reloads), and
    so does an empty tray: count the bursts, then fire.
  - The burst throws fragments outwards. Keep your infantry a few metres off a tank that's being shot at.
- **Gun trucks.** The Coalition's HEMTT Praetorian (Fire Support) and the Rebels' Tempest Kashtan (Expeditionary
  Corps) watch the sky 60 m round them. Halted, they fire a burst at each mortar bomb, shell, rocket or missile
  about to land inside that circle, whoever fired it, called-in barrages included, and most bursts are a kill.
  - They can only take on one round at a time. A mortar section is well within their means; a rocket ripple isn't,
    and most of it lands.
  - A heavy bombardment empties the magazine. Bring an ammo truck alongside.
  - A truck on the move can't engage. Its gun also fires at aircraft and at men in the open.
- Charges and bursts left show on the vehicle's order bar, and an ammo truck refills both.
- The AI commander buys a gun truck once your shells start landing on it, and trains more missile teams when your
  tanks carry active protection.
- The Field Manual has a page for each (Active protection, Shooting shells down).

</details>

#### Paratroopers: drop a squad from a transport

A new support for each side flies a transport along the line you draw and a squad jumps from it: six men coming down under canopies on the wind, yours to command once they land. Anti-aircraft guns can shoot the transport down, and whoever hasn't jumped goes with it.

![An Airborne Section coming down over the field it was dropped on, six canopies in the order the men left the door](changelog/v2.3.0/paratroopers/stick.jpg)

<details>
<summary>Explore this change</summary>

- **Two new supports, from minute five, every 210 seconds:** the Coalition's **V-44X Blackfish Airborne Drop**
  (260 supply) carries an Airborne Section of three riflemen, a machine gunner, an AT man and a medic; the Rebels'
  **Y-32 Xi'an Desant Drop** (230 supply) carries a Desant Cell of three fighters, a PKM, an RPG and a medic.
- **Calling it:** pick it from the support panel, press on the spot and drag to set the run-in. The strip the stick
  will come down on is drawn on the ground. The transport runs in along your line at 75 m and lets the men go a
  little short of the spot and upwind of it, so they land on it.
- **Coming down:** each man falls for a second, his canopy opens, and he comes down at about 5 m/s, a quarter of a
  minute in the air, drifting on the wind and steering for open ground. He can be shot as he hangs and can't shoot
  back. A man who comes down in the trees or on a roof may be hurt; one over deep water is put ashore.
- **On the ground** he gets out of his harness, the canopy spills and lies there a few seconds, and the squad forms
  up on the spot. It's yours from the moment the first man jumps: an order given while they're in the air is
  carried out as each one lands.
- **The transport can be shot down.** The Cheetah, the Tigris and the AA technical fire on it as they do on
  helicopters, with guns and missiles. If it goes down before the drop, the men still aboard are lost. Don't run
  it in over anti-aircraft guns.
- **On the map** the transport shows like any aircraft, and each man in the air has a small canopy over his dot.
- **The AI uses it too:** a regular or veteran commander drops its paratroopers on a town or village that's too far
  forward to walk to, where it can see few defenders, no vehicles and no anti-aircraft guns on the way in.
- The Field Manual lists both drops under Fire support and both squads under Squads.

![The first four are down, their canopies spilling over them; the last two are still coming in beside the farmhouse](changelog/v2.3.0/paratroopers/landing.jpg)

</details>

### Improved

#### A sea of real waves

The open sea is now a wind-blown sea simulated from a wave spectrum: no two waves alike, whitecaps where the crests break, and a far sea that reflects the sky softly instead of in blotches.

![Looking out to sea: uneven waves all the way to the horizon, the sky lying softly in them](changelog/v2.3.0/a-sea-of-real-waves/horizon-after.jpg)

<details>
<summary>Explore this change</summary>

- **The wind's waves are simulated.** The sea's chop used to be one rippled pattern sliding over the swell.
  It is now a patch of open sea worked out from the spectrum of waves a steady wind raises, each wavelength
  running at its own speed, laid down at several sizes from ripples to a long uneven heave. No two waves are
  alike and the pattern doesn't visibly repeat.
- **Whitecaps break where the crests do.** Foam appears where a crest has bunched up enough to topple, trails
  behind it for a couple of seconds and is torn into ribbons by the wind: none in a light air, more as the
  weather gets up.
- **The far sea.** Looked along, the water reflects the sky as a ruffled surface does, softly and from higher
  up, so clouds no longer show in it as hard blotches and the horizon is an even band.
- **No more sand in the reflections.** A steep wave face turned towards the camera could mirror the sea bed
  as a tan smudge on the surface; it now shows the sky.
- Rivers and ponds keep their own ripples. Low water quality draws the wind's waves alone, Medium adds the
  short ones, High and Ultra the ripples close to and the long heave.
- The browser build keeps the sea's earlier ripples (its renderer has no room for another texture in the
  water), with the softer far sea.

![The same view before: the reflected clouds broke into hard-edged blotches](changelog/v2.3.0/a-sea-of-real-waves/horizon-before.jpg)

![Off the beach from the usual height: the wind's waves, the short ones riding them, the sun's glitter on their faces](changelog/v2.3.0/a-sea-of-real-waves/offshore-after.jpg)

![The same view before](changelog/v2.3.0/a-sea-of-real-waves/offshore-before.jpg)

![The same sea in a squall: steeper, greyer, the crests breaking and leaving foam behind them](changelog/v2.3.0/a-sea-of-real-waves/squall-after.jpg)

![The same squall before](changelog/v2.3.0/a-sea-of-real-waves/squall-before.jpg)

</details>

#### Bows throw spray

A boat driving her bow into a wave now throws a sheet of spray out either side and leaves the water white round her stem.

![A patrol boat's bow coming down into a wave: spray flung out from both shoulders, white water round the stem](changelog/v2.3.0/bows-throw-spray/slam-after.jpg)

<details>
<summary>Explore this change</summary>

- When the sea comes up under a boat's bow faster than she can lift to it, she throws a sheet of spray out to
  port and starboard and leaves a patch of foam where she struck. A light boat slaps into every wave, a ship
  only into the big ones, and none of them while dawdling; the rougher the weather, the more often and the
  harder.
- Every boat does it, including the ships that had no bow spray before. The steady spray a light boat trails
  when going hard is unchanged.

![The same moment before](changelog/v2.3.0/bows-throw-spray/slam-before.jpg)

</details>

#### A town playground built like the real thing

The town playground is a council's, ten years on: heavy frames gone chalky in the sun, a roofed tower slide, a climbing dome, a roundabout, a seesaw on its tyres, a sandpit and spring riders, on a poured rubber floor faded by the sun and worn grey under the swings.

![The town's playground before and after, close up and as the battle camera sees it](changelog/v2.3.0/playground/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Nothing is new.** Frames are the council's moss green, red or blue, or bare galvanised, chalky where the sun
  gets at them, with dirt and a little rust at their feet; the moulded panels, the roof and the spring riders are
  faded.
- **The floor** is poured rubber inside a concrete edging, a sun-bleached sage or terracotta laid in bays with
  their joints showing, the ground under the swings, the slide and the roundabout picked out in a second colour
  with a clean, rounded edge, its granules speckling it close to. Feet have worn it grey and down to the dark base
  under the swing seats and round the roundabout, and the dirt they bring in greys the ways from the gate to each
  piece. Sand is kicked out round the sandpit.
- **Swings** hang from a heavy top beam on A-frames of thick round tube, on galvanised chain: a curved rubber
  seat in steel clamps, and a toddler's cradle seat.
- **The slide** is a tower of thick posts with a deck, moulded side panels with portholes cut through them and a
  moulded roof with ribs and a rolled lip, a ladder with hand loops at the top, and a polished steel chute in
  coloured sides.
- **The climbing dome** is a geodesic frame with a few of its triangles filled with panels.
- **The roundabout** has a blue-painted steel deck chipped back to the zinc, grab rails bent down from its hub and a
  handrail ring.
- **The seesaw** stands on a concrete footing, has moulded seats with a back to them, and has an old tyre half
  sunk under each seat.
- **The sandpit** has seats across its corners, scuffed sand with a hole dug and a heap beside it, castles turned
  out of the bucket and a spade stuck in the sand.
- **Spring riders**, a horse or a duck cut from two-colour board either side of a seat, the horse with a long face,
  pricked ears and a tufted mane, its saddle and the duck's wing and beak let in in other colours, with handles and footrests, each on one painted coil
  spring, stand behind the seesaw and by the slide, and the council's notice stands by the gate.

![The kit and its floor from the camera's nearest, in the town: swings, the tower slide, the spring riders and seesaw, the roundabout and dome](changelog/v2.3.0/playground/equipment.jpg)

</details>

#### The research post carries its kit

The research post is a precast concrete block on its apron, with a felted, drained roof, a satellite terminal on a ballast frame, glazing set back with its blinds drawn, cables in a ladder tray, tall T-walls before its door and its generator on a pad.

![Details: by daylight in a battle, its door side with the T-walls and its stencilled number; the roof's tray and terminal; the generator, sooted round its stack, and its switch; the long side's glazing and blinds from a man's height](changelog/v2.3.0/research-post/details.jpg)

| Before | After |
| --- | --- |
| ![Before: In a battle, from its commander's camera: a precast block under a felt roof, its dish a grey bowl on its struts, instead of a corrugated shed with a white plate on a stick.](changelog/v2.3.0/research-post/battle-before.jpg) | ![After: In a battle, from its commander's camera: a precast block under a felt roof, its dish a grey bowl on its struts, instead of a corrugated shed with a white plate on a stick.](changelog/v2.3.0/research-post/battle-after.jpg) |

*In a battle, from its commander's camera: a precast block under a felt roof, its dish a grey bowl on its struts, instead of a corrugated shed with a white plate on a stick.*

| Before | After |
| --- | --- |
| ![Before: From its door side: the glazing set back with its blinds, the stencilled number, twelve-foot T-walls before the door on their slab, the second dish on the parapet.](changelog/v2.3.0/research-post/door-side-before.jpg) | ![After: From its door side: the glazing set back with its blinds, the stencilled number, twelve-foot T-walls before the door on their slab, the second dish on the parapet.](changelog/v2.3.0/research-post/door-side-after.jpg) |

*From its door side: the glazing set back with its blinds, the stencilled number, twelve-foot T-walls before the door on their slab, the second dish on the parapet.*

| Before | After |
| --- | --- |
| ![Before: Close up from the front: precast panels, the parapet and felt, the satellite terminal on its ballast frame, the cable tray, the generator on its pad.](changelog/v2.3.0/research-post/front-before.jpg) | ![After: Close up from the front: precast panels, the parapet and felt, the satellite terminal on its ballast frame, the cable tray, the generator on its pad.](changelog/v2.3.0/research-post/front-after.jpg) |

*Close up from the front: precast panels, the parapet and felt, the satellite terminal on its ballast frame, the cable tray, the generator on its pad.*

| Before | After |
| --- | --- |
| ![Before: From the back: the dish's feed on its four struts, scuppers and downpipes at the corners, the smaller dish clamped to the parapet.](changelog/v2.3.0/research-post/back-before.jpg) | ![After: From the back: the dish's feed on its four struts, scuppers and downpipes at the corners, the smaller dish clamped to the parapet.](changelog/v2.3.0/research-post/back-after.jpg) |

*From the back: the dish's feed on its four struts, scuppers and downpipes at the corners, the smaller dish clamped to the parapet.*

<details>
<summary>Explore this change</summary>

- **The block** is precast concrete panels with sealed joints in a weathered warm grey (it was clad in corrugated
  sheet), grimed under the slab and muddied at its foot, on a concrete apron, its number stencilled front and back
  in round-bowled figures.
- **The windows** stand a hand back in the wall over a cast sill, a mullion at every panel joint, their grey frames
  proud of glass that holds the sky's reflection over a dark line of trees, venetian blinds let down part way behind
  all but one pane or so a side.
- **On the roof:** a parapet under a weathered coping, a dull, mottled felt membrane lapped every metre and turned
  up the parapet, with the broad silt rings of dried ponds, patches and moss; scuppers to hoppers and downpipes; a
  hatch on its curb with ribs, hinges and a handle, the cables' hooded entry, vents, an air conditioner with its
  coil, lightning protection along the coping and down a corner, and a faded flag hanging limp from the mast.
- **The satellite terminal:** a 2.4 m dish, a true bowl in matte grey with a rolled rim and a ribbed grey back, its
  flared feed horn and finned transmitter held on four tubular struts, set by a jack on its pole, on a ballast frame
  weighed down with concrete blocks. A smaller dish on a pole clamped to the parapet looks at the same satellites.
- **The cables** from the big dish and the mast run in a galvanised ladder tray on stands to where they go down
  through the roof.
- **At the door:** two twelve-foot precast T-walls on a slab, with steel lifting loops, rust run down from them, mud
  splashed up their foot and their top corners chipped pale where the crane's chains caught them; a hood and a lamp
  over the door, its hinges, lever, kick plate and closer, a precast step, and a plate stencilled RESTRICTED / NO
  ENTRY.
- **The generator** stands on a concrete pad in its canopy: doors with their seams and handles, louvres, the
  radiator's grille, a roof with rolled edges and a drip lip, lifting rails and eyes, a fuel cap, its data plate and
  its rating stencilled on a door, and an exhaust stack under a flap rain cap, its faded roof blackened round it.
  Its cable runs to a switch on the wall and on in a conduit.

</details>

#### Shade lies in the water

A boat, a pier or a bank now shades the water under the surface rather than painting a hard shadow on top of it.

![A patrol boat in the evening sun: her shade is a soft, uneven darkening down in the water](changelog/v2.3.0/shade-lies-in-the-water/golden-after.jpg)

<details>
<summary>Explore this change</summary>

- The sea's colour comes from sunlight scattered back out of the water below the surface, so that is where a
  shadow shows. The shade of a hull, a pier or a bank is now taken some way down into the water along your line
  of sight: soft at the edges, uneven as the ripples move, and it shifts a little as the camera does.
- Foam floats, so it still takes a shadow at the surface.
- The browser build is unchanged.

![The same moment before: a crisp shadow lay on the surface as if the sea were solid, her gun and mast drawn on it](changelog/v2.3.0/shade-lies-in-the-water/golden-before.jpg)

![At dusk, with the sun nearly level](changelog/v2.3.0/shade-lies-in-the-water/dusk-after.jpg)

![The same moment before](changelog/v2.3.0/shade-lies-in-the-water/dusk-before.jpg)

</details>

#### The town's street furniture is laid out sooner

Joining a battle, the kerbs, pavements and road markings of the town are made from a few hundred shapes kept as they're first made, instead of each of a thousand being fetched back from the graphics card: about half a second off the loading screen in a town battle, with the same town.

<details>
<summary>Explore this change</summary>

- **What was slow:** every kerb, pavement slab and painted road marking starts as a simple box cut into strips,
  and its shape was read back from the graphics card before being fitted to the ground: most of a millisecond
  each, for over a thousand of them in a town, in one go while the loading screen waited.
- **Now:** the boxes come in a few hundred sizes, and each size is fetched once and kept. The town is laid out
  exactly as before.

</details>

#### Wakes and splashes move the water

A boat's wake, a shell's splash and a sinking hull now disturb the sea itself: waves run out from them, their foam is the water's own, and churned water lies pale and smooth astern.

![A patrol boat turning: the bow wave runs out as a crest with a trough either side, and the water she has churned lies pale astern](changelog/v2.3.0/wakes-move-the-water/patrol-after.jpg)

<details>
<summary>Explore this change</summary>

- **Wakes are waves now.** A boat under way throws a crest off each bow that runs out in a V, with the waves
  that follow her standing across her track astern. They bend the sky, the sun's glitter and the bed seen
  through the water, as the sea's own waves do.
- **Churned water.** The water a screw has beaten full of air lies pale and milky behind the boat and
  smooth, the wind's ripples kept off it, long after the white has gone.
- **Splashes send out ripples.** A shell landing in the water, a hull going down and a fish jumping each
  send rings out over the surface, and their foam breaks up into lace like the rest of the sea's.
- In a browser the foam and the churned water are drawn this way too; the wake's waves need the desktop
  renderer. Oil from a wreck lies on the water as before.

![The same moment before: the wake was white strips laid over the water](changelog/v2.3.0/wakes-move-the-water/patrol-before.jpg)

![Two boats off the beach, their wakes crossing](changelog/v2.3.0/wakes-move-the-water/boats-after.jpg)

![The same view before](changelog/v2.3.0/wakes-move-the-water/boats-before.jpg)

![Seen low across the water, the wake's waves bend the sky's reflection](changelog/v2.3.0/wakes-move-the-water/low-after.jpg)

![The same view before](changelog/v2.3.0/wakes-move-the-water/low-before.jpg)

</details>

#### Wet sand behind the surf

Each breaker that runs up the beach leaves the sand dark and shining where it ran back, drying before the next one comes.

![A breaker has just run back down the beach: the sand it covered lies darker and wet above the water's edge](changelog/v2.3.0/wet-sand-behind-the-surf/swash-after.jpg)

<details>
<summary>Explore this change</summary>

- On the sea's beaches the sand now knows where the surf has been: as far up as each breaker's run-up
  reached, it is left darker, smooth and glossy as the water runs back, and dulls again in a few seconds as it
  drains, in step with the breakers you see.
- At every graphics preset.

![The same moment before: the sand was the same whether the water had just been over it or not](changelog/v2.3.0/wet-sand-behind-the-surf/swash-before.jpg)

</details>

#### Better-looking wildlife

Deer, coyotes, bears, hares, rats, birds and fish have truer shapes and coats: dark backs shading to pale bellies, a grain of fur and feathers, antlers on bucks, birds that stand on their legs, and striped perch and mackerel.

![Deer, a coyote and black bears, before (top) and after (bottom).](changelog/v2.3.0/wildlife-looks/big.jpg)

<details>
<summary>Explore this change</summary>

- Every animal is countershaded the way real ones are, darker along the back and paler underneath, and coats have a
  fine grain of fur or feathers that catches the light at the edges. Fish are silvery and dolphins look wet.
- **Deer** have a deeper chest, a slimmer waist and round haunches, a longer head with a dark nose and white muzzle
  band, eyes and broad ears. Some are bucks with antlers.
- **Coyotes** have a deep chest and tucked-up belly, a thick ruff, eyes, dark-backed ears and a black tip to the tail.
- **Black bears** have a shoulder hump, a big round head, small round ears and a tan muzzle, and are no longer flat black.
- **Birds** feeding on the ground stand up on their legs, heads up, instead of lying half sunk in the grass. Their legs
  tuck away in flight, and folded wings lie along their sides instead of sticking out.
- **Fish** are no longer plain silver lozenges. River fish are perch: olive-green with dark bars down the flanks,
  orange fins below and grey-green spiny fins on the back. Sea fish are mackerel: blue-green backs with wavy black
  stripes over silver bellies. Both have eyes, a mouth, the gill cover's edge, a line along each side, fins with
  rays, and a deep-forked tail. Their fins are no longer drawn black from one side.
- **Mallard drakes** have the white collar under the green head, a chestnut breast, a curl of black over the tail
  and a blue patch on each wing. **Dolphins** have eyes, a darker cape along the back, and fins no longer drawn
  black. Every bird has eyes.
- **Rats** stand on little pink feet, with a pointed head, eyes and ears. **Hares** have long flat ears with black
  tips, and their heads sit properly on their bodies.
- Legs and necks are round instead of square, and a leg carries the coat's colour down from the body, darkening
  toward the foot, instead of looking stuck on. Paws and hooves sit forward under the ankle.
- None of this costs extra frame time.

![A hare, a rat, small birds, a crow, a mallard and a fish, before (top) and after (bottom).](changelog/v2.3.0/wildlife-looks/small.jpg)

![Close up: a buck and a grazing doe, before (top) and after (bottom).](changelog/v2.3.0/wildlife-looks/deer.jpg)

![Close up: a sparrow, a starling, a pigeon and a crow feeding on the ground, before (top) and after (bottom).](changelog/v2.3.0/wildlife-looks/birds.jpg)

![A perch from the rivers and a mackerel from the sea, before (top) and after (bottom).](changelog/v2.3.0/wildlife-looks/fish.jpg)

![A mallard drake, a dolphin and a coyote, before (top) and after (bottom).](changelog/v2.3.0/wildlife-looks/duck-dolphin-coyote.jpg)

</details>

### Fixed

#### Bursts stand up from where they went off

From the height you command from, a shell's smoke lay flat on the ground beside the burst. It now rises out of the burst itself at every zoom, with a fireball at its heart, and the light and drifting smoke start there too.

[Watch: A shell landing, seen from the game camera.](https://web-production-5a4c1.up.railway.app/changelog/#v2.3.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.3.0/burst-origins/shell.webm))

| Before | After |
| --- | --- |
| ![Before: The same shell from the same camera: a flat stain beside the burst before, a billowing cloud standing on it now.](changelog/v2.3.0/burst-origins/flat-before.jpg) | ![After: The same shell from the same camera: a flat stain beside the burst before, a billowing cloud standing on it now.](changelog/v2.3.0/burst-origins/standing-after.jpg) |

*The same shell from the same camera: a flat stain beside the burst before, a billowing cloud standing on it now.*

<details>
<summary>Explore this change</summary>

- **Smoke rises from the burst.** Seen from above, the fire and smoke of a burst tipped right back to face the
  camera, so their foot landed short of the burst and half of them sank into the ground: a flat patch. They now
  stand on the burst and rise up the screen, with the sun on their tops and their undersides in shade.
- **One cloud, one place.** The dark smoke and the dust round it lean the same way instead of each going its own.
- **Light from the fire.** A burst's flash lit the ground and its own smoke from a point well above it. The light
  now sits in the fireball.
- **A fireball, not a white cut-out.** The instant of the burst painted the whole cloud one flat cream. It is now
  a ball of fire round where the charge went off: white-hot at its heart, orange at its rim, going out from the
  outside in and reddening as it does.
- **The smoke left behind stays with the burst.** The thin smoke drifting after a burst used to appear at its full
  length straight away, its thickest part ten metres downwind, then ran off at twice the speed of the burst's own
  smoke, leaving a dark shadow on the grass with nothing over it. It now comes out of the burst, leaves with the
  smoke it belongs to, and throws only as much shade as it has smoke. The last puffs are the colour of that smoke
  instead of white.
- **Fire that looks like fire.** The fireball was a smooth orange dome that blinked out. It now has the folds of
  the flame in it, bright where it rolls towards you and darker between, and burns out from its edges inwards.
  Embers are thrown up out of it and cool from yellow to dull red as they fall, instead of white streaks.
- **Dark smoke and pale dust are one cloud.** The charge's smoke sat on the dust as a flat dark patch on a pale
  one. It now starts out the colour of the dust it comes up through and darkens as it billows, its folds picked
  out by the sky, and the smoke that lingers afterwards is the same colour instead of a dark smudge.
- **Pulled right out.** From the furthest zoom the smoke stood too upright for so steep a camera and was seen
  edge on, a dark sliver, and the dust sat metres to one side of it. Both now sit on the burst at every zoom.
- **Grenades.** A grenade's smoke was small and dense enough to look like a grey stone on the grass. It is a thin
  puff that billows up.

[Watch: A bomb from high up: the column stands on the burst, and the smoke it leaves hangs over it and drifts off slowly.](https://web-production-5a4c1.up.railway.app/changelog/#v2.3.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.3.0/burst-origins/bomb.webm))

[Watch: Grenades: a flash and a thin grey puff that billows up and is gone.](https://web-production-5a4c1.up.railway.app/changelog/#v2.3.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.3.0/burst-origins/grenades.webm))

</details>

## v2.2.2: Grenades, shells and their bursts look the part

*4 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.2.2)

### Improved

#### Grenades, shells and their bursts look the part

A burst is fire for an instant, then dark smoke climbing out of its dust, with hot splinters and smoking debris flung clear. Grenades tumble, trail fuze smoke and bounce; incoming shells can be seen.

[Watch: A shell landing: white-hot for an instant, then dark smoke climbing out of the dust.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.2/blasts-and-grenades/shell.webm))

<details>
<summary>Explore this change</summary>

- **Bursts.** A shell or grenade going off used to be a cloud of tan dust from its first frame. Now the charge
  shows: white-hot fire for an instant and a glare round it, then the dark smoke of burnt explosive rising out
  of the dust and thinning away on the wind. White-hot splinters streak out, the blast drives a ring of dust along
  the ground, and the bigger pieces arc clear with smoke trailing off them before they thump down.
- **Grenades.** A thrown grenade is a grenade, not a ball: it turns over in the air, its lever springs off as it
  leaves the hand, a thread of fuze smoke marks its arc, and it knocks up dust (with a knock you can hear) each
  time it lands. A smoke grenade pops and spins on the ground, smoke jetting from it, before its cloud builds.
- **Shells.** Mortar bombs and gun shells have their own shapes, and a dark streak behind them on the way down,
  so the last second of an incoming round can be seen as well as heard. An airburst is a near-black puff, and a
  bomb or heavy shell leaves a column of smoke standing over where it fell.
- **Rockets and missiles** lay an unbroken rope of smoke that goes ragged and drifts (it broke into dashes).
- **Hits on armour** throw a fan of sparks and drops of burning steel off the plate.
- **Debris and dust.** Thrown clods are broken lumps rather than little boxes, in the colour of the earth they
  came from (they were chalk-pale), and the dust and smoke that bullets, guns and blasts
  throw up is the colour it should be rather than chalk-white.

![A shell landing, frame by frame: before (top) and now](changelog/v2.2.2/blasts-and-grenades/shell-burst.jpg)

![A grenade going off, before (top) and now](changelog/v2.2.2/blasts-and-grenades/grenade.jpg)

![The same shell after dark](changelog/v2.2.2/blasts-and-grenades/night-burst.jpg)

[Watch: A thrown grenade tumbles, bounces, and goes off.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.2/blasts-and-grenades/grenade.webm))

[Watch: An aircraft bomb, and the column of smoke it leaves standing.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.2/blasts-and-grenades/bomb.webm))

[Watch: A rocket and a guided missile, and the smoke they lay behind them.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.2/blasts-and-grenades/rocket.webm))

[Watch: Tanks, rockets and missiles from the game camera.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.2/blasts-and-grenades/battle.webm))

</details>

#### Your view of the battle starts loading seconds sooner

In a battle against the AI, the battlefield is now handed to your copy of the game as soon as it's laid out, so your view is built while the simulation works out its routes and cover: about three seconds off the loading screen.

<details>
<summary>Explore this change</summary>

- **What was slow:** a battle against the AI is simulated by a second copy of the game. Once it had laid out the map,
  it went on to work out the cover every wall gives and the routes across the map (four seconds or so) before it
  handed you the battlefield, though your view needs neither. Only then did your copy start building the ground,
  the town and the troops you see.
- **Now:** the battlefield is sent the moment it's laid out, and the simulation keeps the connection going while it
  finishes its own work, so the two happen side by side. The battle still waits for you to finish loading before
  anything moves, and it's the same battle as before: nothing is decided any differently.

</details>

## v2.2.1: Less stutter while the camera follows a squad

*4 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.2.1)

### Improved

#### Less stutter while the camera follows a squad

The ground that bodies, wrecks and thrown debris land on is laid under the camera five times faster: a camera following a squad across the map no longer stalls a frame for several milliseconds each time it moves on.

<details>
<summary>Explore this change</summary>

- **What was slow:** the ground under the camera is given a solid surface for the men who fall, the bits of wreck
  thrown about and the dirt a shell throws up to land on, in tiles of 32 metres, a few tiles ahead all round. Each
  tile took nearly three milliseconds to lay, and a camera following a squad brings a dozen at a time, up to two in a
  frame.
- **Now:** each tile takes about half a millisecond, with exactly the same heights.

</details>

#### Posts, pipes and wheels are made faster

Straight cylinders in models (posts, pipes, barrels, wheels) are now worked out from one kept cylinder of their kind instead of being read back from the graphics card one by one: about half a second off loading a town battle, and less stutter as new vehicles come into view.

<details>
<summary>Explore this change</summary>

- **What was slow:** the game puts each model's pieces together into a few meshes, and for every cylinder of a new
  size it asked the graphics card for the cylinder's points back and waited for the answer, about half a millisecond
  each. A town battle has over a thousand sizes, and new vehicles bring more.
- **Now:** a straight cylinder's points are those of a cylinder of size one with the same number of sides, stretched
  to its radius and height, which comes out exactly as the graphics card would give it. That one is fetched once.

</details>

#### The ground round roads and rivers is graded in a blink

On Windows and Linux, easing the hills down to level ground along every road and river and round every pond and village now runs in the game's native code: over a second less laying out a standard map and two and a half on the largest, with exactly the same ground.

<details>
<summary>Explore this change</summary>

- **What was slow:** before the hills are shaped, the ground along each road and river, and round ponds and
  villages, is marked to stay level, easing into the hills over a hundred metres or so. A road is marked as a chain of
  overlapping circles, a couple of thousand on a map, each over thousands of patches of ground: 1.3 seconds of laying
  out a standard map, 2.5 on the largest.
- **Now:** on Windows and Linux it runs in the game's native extension, with the same arithmetic to the last bit, so
  a seed makes the same ground on every system. The Mac and browser builds keep the script's version.

</details>

#### The ground is laid out in a fraction of the time

On Windows and Linux, working out the slope of every metre of ground and its height at every half metre now runs in the game's native code: about half a second less on a standard map and two seconds on the largest, for the simulation and again for your own view of the battle, with exactly the same ground.

<details>
<summary>Explore this change</summary>

- **What was slow:** before a battle starts, the game works out how steep every square metre of the map is (where men
  can climb and vehicles can drive) and the ground's height at every half metre (what you see and what bullets hit):
  a million slopes and four million heights on a standard map. The simulation does it, and then your own copy of the
  game does it again for the view, which had to do it on a single processor core.
- **Now:** on Windows and Linux both run in the game's native extension, shared over every core: 0.6 s became 0.06 s
  on a 1 km map and 2.1 s became 0.18 s on a 2 km map, more on your own copy. The sums are the same to the last bit,
  so a seed makes the same ground on every system; the Mac and browser builds keep the script's version.

</details>

#### Smoother panning over a town

When the camera moves over a town, working out which buildings to show next no longer stalls a frame: about two milliseconds of every frame spent on it while panning became under one, and the stalls it caused each time the view crossed into new ground went from up to a tenth of a second to a few hundredths.

<details>
<summary>Explore this change</summary>

- **What was slow:** every time the view moved on by a block or so, the game worked out again which of the
  thousands of walls, roofs and trees in view to show, and put the ones still to be built in order, nearest first.
  It did all of them again each time, and sorted the waiting ones in a slow way: with a thousand waiting, as when the
  camera follows a squad across town, that was most of twenty milliseconds whenever the view crossed into new ground.
- **Now:** only the ground that came into view or left it is gone over, and the waiting buildings are put in order
  with the engine's own sort. The same buildings are shown and built in the same order; panning just costs less.

</details>

#### Stop signs made like the real thing

Stop signs read STOP in proper road-sign lettering on weathered reflective sheeting, a 750 mm aluminium sign with rounded corners clamped to its post, instead of blocky shapes with a dark smudge under them. Parking signs match, their plates printed with the hours.

[Watch: Fresh matched approach and close views: lettering, wear, rear clamps and parking hours. Neutral Compatibility / llvmpipe software fixture; distant signs show silhouette, not individual letters.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.1/stop-sign-lettering/sign-motion.webm))

<details>
<summary>Explore this change</summary>

- **The lettering** is the tall, upright sans-serif road signs use: a rounded O, a curved S and a P with a round
  bowl, a third of the sign's height and centred inside the white border.
- **The face** is reflective sheeting rather than paint: a deep red and a warm off-white, a little sun-faded in
  places, with the road's dirt along its bottom edge and lower corners and a darker, browner lower half. Some signs
  are gouged through to grey metal below the word. The patch of worn-through paint under the word is gone.
- **The sign** is a 750 mm aluminium blank with rounded corners and its edge folded back, clamped to a galvanised
  post on two rails across its back, the clamps strapped round the post. The bare metal is mottled with oxide and
  darker toward the bottom.
- **Parking signs** are made the same way: the P in the same lettering on a deep traffic blue, and the plate under
  it printed with the hours (MO-SA, 8-18 h) inside a thin black border, both dirtied toward their lower edges,
  instead of three black bars.
- From the battle camera the sign still reads as a white word on a red octagon, without glowing.

![A stop sign up close in the sun, its back, in its own shade, and a parking sign, before and after](changelog/v2.2.1/stop-sign-lettering/comparison.jpg)

![The same stop sign in town from the game's camera, 20 m out and at the default zoom (both enlarged), before and after](changelog/v2.2.1/stop-sign-lettering/battle-camera.jpg)

</details>

#### Woods appear without hitches

The scanned trees the woods are made of are now kept for the whole battle, instead of being loaded again, and read back from the graphics card, whenever a tree went up after the last one had been tidied away: about seven tenths of a second off loading a battle, and less stutter as woods come into view.

<details>
<summary>Explore this change</summary>

- **What was slow:** each tree in a wood is put together from a few scanned meshes, its trunk, branches and
  leaves. Nothing kept hold of them between trees, so they were often tidied away and loaded again, and each time
  the game asked the graphics card for their shape back before it could join the tree into the wood: some 250
  times while loading a battle, eight tenths of a second.
- **Now:** they're kept for the battle, and each is fetched once.

</details>

#### The battlefield in front of you is ready sooner

Joining a battle against the AI, the buildings in view are built while the rest of the battle is still arriving, several at a time, and your soldiers' distant figures are made while the map is still being laid out: the last stretch of the loading screen is about three seconds shorter, with nothing left to pop in.

<details>
<summary>Explore this change</summary>

- **What was slow:** your copy of the game builds every building, wall and tree it can see before the loading screen
  lifts, some two thousand pieces in a town battle. It only began once everything else had arrived, then built one
  piece a frame, the pace it keeps during a battle so the game never stutters. Your troops' distant figures were
  also made only once your troops had arrived.
- **Now:** the camera goes to your base as soon as it has arrived, so the buildings in view are built while the
  rest of the battle is still coming in, nearest first, and behind the loading screen several are built and joined
  up in a frame. The figures for the squads every battle starts with are made while the map is still being laid
  out. Everything in view is still built before the screen lifts.

</details>

### Fixed

#### No more attics or flashes of rain in front of the lens

Zoomed in low over a town, the camera rises over the roofs instead of passing into a house, and rain no longer flashes a bright column across the screen when a drop falls right past the lens.

![Low over a snowy street, tilted up. Before, the camera drifted into a house and filmed the inside of its roof; now it rises over it.](changelog/v2.2.1/rain-and-rooftops/rooftops.jpg)

<details>
<summary>Explore this change</summary>

- **Over the rooftops:** the camera kept only 6.5 m over the ground, lower than a two-storey house, so close in and
  tilted up it could end up inside one. It now keeps clear of the buildings under it, easing up over their roofs as
  it passes so the view glides rather than jumps.
- **Rain:** a streak that fell within a couple of metres of the camera filled a column of the screen for one frame,
  a flicker you'd catch every few seconds in a downpour. Streaks that close now fade out, and the far ones are drawn
  at least a pixel and a half wide (fading as they widen) so they no longer sparkle on and off between pixels.

![A drop falling past the lens used to light a whole column of the picture for a frame (left).](changelog/v2.2.1/rain-and-rooftops/rain.jpg)

</details>

#### A steadier picture when the camera moves

Panning, zooming and gliding no longer judder, and on Ultra and Cinematic thin edges such as wires, fences, poles and roof lines stop crawling and flickering as the camera moves.

[Watch: The same slow pan over the town on Ultra. Left, the old anti-aliasing: the wires, fences and kerbs crawl. Right, FSR 2 at full resolution: they hold still.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.1/steady-edges/before-after.webm))

<details>
<summary>Explore this change</summary>

- **The camera moves evenly.** It timed each frame in whole milliseconds, so at high frame rates every pan, zoom and
  glide stepped a little unevenly and the whole picture shimmered. The battle camera and the spectator camera now
  move by the engine's smoothed frame time.
- **Ultra and Cinematic anti-alias with AMD FSR 2 at full resolution** instead of 4x MSAA + SMAA. It smooths edges
  over several frames, so thin lines stop crawling in motion, and stays as sharp as before, even in a fast pan.
  If you play on Ultra or Cinematic you get it automatically; a custom setup keeps its own choice (Settings >
  Graphics: Upscaler AMD FSR 2 at 100% render scale, Anti-aliasing Off).
- In the browser, where FSR 2 isn't available, those presets use 4x MSAA instead.

</details>

## v2.2.0: Dynamic resolution keeps a slow graphics card at its frame rate

*3 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.2.0)

### New

#### Dynamic resolution keeps a slow graphics card at its frame rate

A new Dynamic resolution setting, on in the Low preset, draws the 3D scene at a lower render scale while the graphics card can't keep up, and back at full scale as it catches up.

<details>
<summary>Explore this change</summary>

- **Settings > Graphics > Dynamic resolution.** While the graphics card takes longer over a frame than 60 FPS (or your
  frame limit) allows, the scene is drawn at a lower render scale, down to 50%, and upscaled with your Upscaler setting;
  as the card catches up, the scale climbs back to your Render scale. The picture softens a little in the heaviest
  moments instead of the frame rate dropping, the way console games hold theirs.
- It goes by the graphics card's own time for each frame, so a busy battle that is waiting on the processor is never
  blurred for nothing. It's on in the Low preset and off in the others; `bench` holds it off while it measures.

</details>

#### Embers where a grass fire has been

Ground a grass fire has burnt over smoulders afterwards, glowing red through the ash in cracks and coals that flicker and cool over a minute or so: at night, a burnt field shows where the fire went.

![A grass fire at night: burning, 20 seconds after it has gone by, and 50 seconds after, the embers cooling to a few red coals](changelog/v2.2.0/embers/embers.jpg)

<details>
<summary>Explore this change</summary>

- **Embers**: once a grass fire's flames have passed, the ground behind them smoulders, glowing through the ash in
  thin cracks and scattered coals that flicker as the air over them stirs. The glow comes up behind the fire front as
  it spreads and dies away over about a minute and a quarter after the fire is out. It's brightest at night; by day
  the sun swamps it, as it does a real one. It comes with the scorch marks (Graphics > Decals).
- The same embers smoulder on the ground under whatever else has burnt out (a hedge, a crate stack, a car, a
  tree) for as long as its last smoke rises, a burnt-out wreck for a couple of minutes.

</details>

#### Far-off guns flash on the night skyline

After dark the distant battle's guns are seen before they're heard: a warm flash along the horizon that lights the low cloud over it, the boom a few seconds later.

![A night sky without a flash (left) and with a far gun's flash held at full strength (right)](changelog/v2.2.0/far-gun-flashes/far-gun-flash.jpg)

<details>
<summary>Explore this change</summary>

- **Far-off guns flash on the night skyline**: at night the distant battle you hear now and then shows itself too.
  Each far gun lights the haze along the horizon and the undersides of the low cloud over it for a blink, always
  from the same side of the sky, and its boom arrives a second and a half to six seconds later, fainter the
  further off it was. The flashes come and go with the far guns: rare on a quiet field, often in the thick of it.

</details>

#### Lamplight at night: windows, headlights and tail lights

By dusk and night, a lamp left on in a house lights the street outside its window in a warm pool cut to the window's shape, the nearest headlights cast shadows, and vehicles show red tail lights.

![The same night moment with the window light off and on: the brick house's window throws its frame onto the pavement, the house by the playground lights the ground beside it, and the shop's window spills over the street](changelog/v2.2.0/window-light/window-light.jpg)

<details>
<summary>Explore this change</summary>

- **Light from lit windows**: a window with a lamp on behind it no longer only glows. Its light falls out into the
  street in a warm pool, brighter in some rooms than others, and lights whoever walks through it. The windows
  nearest the camera are lit this way (up to 16 on Medium effects, 40 on High).
- With **Shadows from fire and flares** on, the nearest few windows cast real shadows, so the wall and the frame's
  bars cut the pool to the window's shape. The rest throw a soft pool.
- **Lamp-lit rooms**: when your men go into a house with a lamp on and its roof lifts away so you can see them, the
  room is lit from inside, warm, instead of sitting dark behind its glowing window (for the nearest two such houses,
  with Shadows from fire and flares on, so the light stays within the walls).
- **Firelight**: about one lit house in seven has a fire in the grate rather than a lamp, and its windows flicker,
  redder, and so does the light they throw onto the street.
- A house that's been hit, or burnt to a ruin, puts its lamps out, and its pools go with them.
- **Headlights cast shadows** too: with Shadows from fire and flares on, the nearest one or three vehicles on the move
  light the road with grass, bushes and men shading it, instead of beams that shine through everything.
- **Tail lights**: a vehicle driving with its headlights on shows a pair of red tail lights and a faint red glow on
  the ground behind it, so a column at night reads as white ahead and red behind.

![Men inside a lamp-lit house at night, its roof lifted away: before, the room was dark behind its glowing window; now the lamp lights it, and the window throws its frame onto the grass outside](changelog/v2.2.0/window-light/room-lamp.jpg)

</details>

### Improved

#### Support aircraft fly like aeroplanes

Jets, gun runs and gunships now bank into their turns, dive to aim, and climb away. They no longer slide along rails, jump in height or appear already circling.

[Watch: An A-10 gun run, old and new. The new one pushes over into a dive to aim its gun, then pulls off in a banked climb.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/aircraft-flight/gun-run.mp4))

<details>
<summary>Explore this change</summary>

- **Gun runs** (A-10C, Wipeout, Buzzard, Neophron) aim the nose cannon with the whole aircraft. They push over
  into a shallow dive on the target, fire, walk the burst through it by easing the nose up, then pull off in a
  climbing turn. Before, they fired while flying almost level just above the ground.
- **Bomb runs** hold steady and level for the drop, then break away in a hard, steeply banked climb instead of
  flying straight on and vanishing.
- **Gunships and drones** fly in wings level, roll into their orbit, and roll out to fly off climbing. The orbit's
  bank is now the 45 degrees its circle needs, down from an overbanked 59.
- Over hills, every aircraft climbs smoothly ahead of high ground instead of jumping up when it reaches it.
- They swing in onto their run along a curved approach, banking through the bend, rather than appearing on
  the line.
- Underneath it is a stick-and-throttle flight model: planes roll, pull g, gain speed in a dive, bleed it in a
  hard turn and can't hold their height below stall speed. The support pilots fly it by autopilot today; it is
  built so a player can take the stick later.
- The nose rides a little above the flight path, more so in hard turns, as a wing needs to lift.

![The same three sorties, seen from beside the run: the old flight on the left, the new on the right](changelog/v2.2.0/aircraft-flight/comparison.jpg)

</details>

#### Nearby soldiers cost far less to animate

The men near the camera are animated from tables of their motion-capture clips, worked out once, instead of running the animation system for every man every frame: the soldiers' share of a frame drops from about 21 ms to 4.

<details>
<summary>Explore this change</summary>

- **What was slow:** every soldier near the camera ran his clips through the animation system each time he was
  posed, about 2 ms a man, and a battle poses a dozen men a frame. The console's `why` showed it as *soldiers*.
- **Now:** each clip is sampled once per uniform and kept, and a man's pose is read and mixed from those tables.
  On the Low preset, in an AI battle with the camera panning (seed 3), the soldiers went from 21 to 3.9 ms a frame,
  and the battle from 21 to 54 frames a second.
- Soldiers no longer each measure their clips when they first come close, which was a hitch every time a squad
  walked up to the camera.
- The animation is the same: the new mix follows the old one to within half a centimetre at every joint.

</details>

#### Barbed-wire fences no longer slow a battle's loading

Each length of barbed wire is now made once and reused along the fences, instead of being made again for every strand: the street furniture is laid out in well under two thirds of the time.

<details>
<summary>Explore this change</summary>

- Barbed wire is modelled as it's made, two twisted wires with a barb every few centimetres, and every strand of every
  fence was made from scratch: a security fence took about sixty milliseconds a bay. Each length and sag of strand is
  now made once and laid along every run that needs it, so a security fence takes about ten, and a battlefield's
  fences, lamps, benches and gardens are laid out in 3.7 seconds instead of 6. The wire looks the same.

</details>

#### Shell bursts, fires and tracers light the smoke

At night a shell bursting among the smoke of the last ones lights the cloud from inside, burning wrecks and muzzle flashes light the smoke drifting past them, and tracers leave a faint glowing streak through the haze and dust.

[Watch: Before (top) and after (bottom): shells bursting at night while a machine gun fires across the field. Each burst lights its cloud and the smoke round it for an instant, and the tracers glow in the dust.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/battle-lights-in-smoke/night-battle-lights.webm))

<details>
<summary>Explore this change</summary>

- **Smoke lit from inside:** at night a shell bursting in or near smoke lights the cloud for an instant, warmest
  close to the flash and dimmer towards the edges and behind the thick of it, then lets it fall dark again. By day
  the sun and sky swamp the flash, so the smoke stays grey-brown.
- **Fires and lamps:** a burning wreck or house, a flare or a street lamp lights the smoke drifting past it, and a
  gun's flash lights its own smoke.
- **Tracers:** each tracer leaves a faint streak of its colour in the air it flies through, brighter through dust,
  smoke and mist.
- The browser version lights its smoke the same way. The tracers' streaks in the air need volumetric fog.

![Before and after, the same frozen moments: at night a shell lights the old smoke it bursts in, warm near the flash and dim further off (top); bursts lighting the smoke round them in a battle; by day, on an overcast morning, almost nothing changes; and the browser version at night](changelog/v2.2.0/battle-lights-in-smoke/lights-off-on.jpg)

![One burst at night, before and after, 0.07 to 3 seconds after it: the smoke catches the flash for the first fraction of a second and is dark again by 0.3 s](changelog/v2.2.0/battle-lights-in-smoke/burst-over-time.jpg)

</details>

#### Battles start sooner from the menu

A single-player battle's simulation now starts while you're still in the menu, so pressing Start no longer waits for it to load the game's code: on a test machine that was about 12 seconds of every battle's loading screen.

<details>
<summary>Explore this change</summary>

- **What was slow:** a battle against the AI runs its simulation in a second copy of the game, started when you press
  Start. Before that copy could lay out a map it had to compile all of the game's code, a fresh process every battle,
  even though the copy you're playing had already done it behind the title.
- **Now:** once the title has finished its own compile, the simulation for your next battle is started in the
  background and waits, compiled, for you to choose. Pressing Start hands it the battle, and it begins laying out the
  map at once. Back at the menu after a battle, the next one is readied the same way.
- It waits quietly, using no processor time, and closes itself if the game does.

</details>

#### Dusk: an orange sun against a blue sky

Dusk no longer turns the whole field one muddy brown: the low sun burns orange on what it reaches, the far side of the sky holds the earth's cold blue shadow, and the shade goes blue with it.

![Dusk over the town, before (left) and now (right): looking away from the sun, and down on a street](changelog/v2.2.0/blue-dusk/blue-dusk.jpg)

<details>
<summary>Explore this change</summary>

- **Dusk: an orange sun against a blue sky**: the sky now glows warm only on the sun's side. The opposite horizon
  holds the earth's shadow, a cold blue-violet band under clouds still lit pink. That half of the sky lights the
  shade, so shadows go cool blue while sunlit roofs and walls burn orange, and the scene is a little brighter
  overall. Before, a warm haze all round tinted everything the same brown.

</details>

#### An account page, and renaming done on purpose

Your insignia and name top right open your account: your callsign and your insignia in one place. Renaming is done there (or on your profile on the website), and both tell you what it does before it happens.

![The account page (left): your rank and record, your callsign as a setting, and the insignia to wear. Change opens the rename in its place (middle): what stays with you and what changes, and a go-ahead that names the new callsign. Renamed (right)](changelog/v2.2.0/callsign-rename/rename-in-game.jpg)

<details>
<summary>Explore this change</summary>

- **Your account in the game:** click your insignia or your name top right for your account page: your rank, the
  way to the next one and your battles at a glance, your callsign, and every insignia to wear, with what each one
  is and how it's unlocked shown as you point at it. Your service record and Sign out are there too.
- **Renaming:** **Change** beside your callsign opens the rename in its place. The new name is checked as you type,
  and before you go ahead it sets out what stays with you (rank, experience, insignia, record) and what changes
  (everyone sees the new name, your page on the website moves and old links stop working, and your old callsign
  is free for anyone to take). The button names the callsign you'll become. Esc or Cancel backs out.
- Signed in, the callsign on the main menu is your account's, and typing in it no longer renames you; **Change**
  beside it opens the rename.
- **On the website:** renaming from your profile asks you to confirm, with the same account of what changes.
- Signed out, the callsign field is any name you like, as before.

</details>

#### Smoother panning over towns in single-player

In single-player, houses, walls and trees now keep the shapes they were built from, so merging them for drawing no longer waits on the graphics card for each one.

<details>
<summary>Explore this change</summary>

- **What was slow:** to draw a town cheaply the game merges its houses, walls and trees into blocks, and to do that it
  read each one's shape back from the graphics card, a millisecond or more apiece with the frame waiting. In a
  single-player battle your screen builds the scenery as the camera reaches it, so panning over a town did that
  constantly.
- **Now:** scenery your screen builds keeps its shape from the start, which the merge used to end up holding anyway
  after reading it back. Following a squad through a single-player battle on the Low preset (seed 3), scenery took
  2.3 ms a frame instead of 3.3, the worst frame went from 123 to 60 ms, and memory use was unchanged.

</details>

#### Soldiers walking up to the camera cost less

Building a soldier's full-detail model no longer lists the animation folders on disk each time: riflemen, medics and fighters build in about 12 ms instead of 16 as they come close to the camera.

<details>
<summary>Explore this change</summary>

- **What was slow:** as a soldier comes close to the camera his full model is built, with the motion-captured
  animations he moves by. Each time, the game listed the nine animation folders on disk again to find the clips, though
  they never change while it runs: 3 to 4 ms of that frame, for every man.
- **Now:** the list is made once and kept. A rifleman, medic or fighter builds in about 12 ms instead of 16.

</details>

#### Contact shadows, brighter daylight and a graded picture

Grass, kerbs and kit sit on the ground with a fine shadow where they touch it, sunlit battles are a little brighter, and each time of day is graded with cool shade and warm light.

![The same moment with Contact shadows off and on: each tuft of grass now sits in its own shade where it grows out of the ground](changelog/v2.2.0/contact-shadows-and-grade/contact-shadows.jpg)

<details>
<summary>Explore this change</summary>

- **Contact shadows** (Settings > Graphics, on from High): the fine, sharp shadow where something meets the ground,
  under tufts of grass, kerbs, crates and boots, that the sun's shadow map is too coarse to draw. Small things now
  stand on the ground instead of looking pasted on it. Not in the browser version.
- **Brighter daylight:** sunlit and overcast battles are exposed about a quarter brighter, dusk a fifth, so grass
  and walls read as mid-tones rather than sitting in the shadows. Night stays as dark as it was.
- **Colour grading by the time of day:** cool shade and warm light, strongest with a low sun at golden hour, dawn
  and dusk, hardly any under cloud, and a cold blue night. It keeps every pixel's brightness, works in the browser
  too, and leaves the black-and-white look alone.

![Before and after at midday, golden hour and dusk: a little brighter, with cooler shade and warmer light the lower the sun](changelog/v2.2.0/contact-shadows-and-grade/time-of-day.jpg)

</details>

#### Reinforcements of a new kind arrive without a run of slow frames

The simplified figures the game draws for far-off soldiers are now made on spare processor cores, so the first mortar team or machine gunners to reach the battle no longer slow the next quarter of a second.

<details>
<summary>Explore this change</summary>

- **What was slow:** men far from the camera are drawn as simple baked figures, fifteen poses for each kind of
  soldier on each side. The first time a new kind came into the battle (a mortar team, machine gunners, a drone
  operator), each of its poses took 10 to 25 ms to make, one a frame: fifteen slow frames in a row, and the console's
  `why` showed them as *distant soldiers*.
- **Now:** the poses are made on other processor cores, four at a time, and until his own are ready a far-off man is
  drawn in another kind's pose (he is a few pixels tall). In an AI battle on the Low preset (seed 3), a new kind of
  soldier now costs one frame of about 20 to 40 ms where he used to cost fifteen of 10 to 25 ms each.

</details>

#### No stutter when a new kind of soldier first comes into view

The figures drawn for distant soldiers are now prepared for every kind of soldier while the battle loads, so the first mortarman, drone operator or tank crew to appear no longer costs a slow frame.

<details>
<summary>Explore this change</summary>

- **What was slow:** soldiers far from the camera are drawn as simple shared figures, one set per kind of soldier and
  side. The first time a kind came into view, the game built a full model of it to take those figures from, then read
  its parts back from the graphics card: 20 to 40 ms in one frame, a visible hitch each time a new kind of unit was
  bought or rolled up.
- **Now:** every kind of soldier is built once while the battle loads (about a quarter of a second, hidden in the
  loading screen), and its parts keep their shapes as they're made, so nothing is read back from the graphics card. In
  a single-player battle on the Low preset, the worst such frame went from 36 ms to under 5 ms.

</details>

#### Hills weather a little faster while a battle loads

The rain that carves gullies into the hills as a map is made now runs about a quarter faster, with exactly the same hills.

<details>
<summary>Explore this change</summary>

- Laying out a map lets a third of a million raindrops run down the hills, carving gullies and leaving scree. That
  took 2.6 seconds of a host's loading; it now takes about 1.9, carving the same gullies to the centimetre.

</details>

#### The ground is laid out several times faster when a battle loads

Working out the slopes and heights of the battlefield's ground while it loads now runs on all of the processor's cores in well under a second, where it took five to six.

<details>
<summary>Explore this change</summary>

- When a battle loads, the game works out how steep every square metre of the map is, and how high the ground is
  every half metre, from the shape of its hills. It did this one point at a time, five to six seconds (and the same
  again on your screen's side of a single-player battle). It now shares the work out over the processor's cores and
  takes about half a second on a host (two seconds on a 2 km map, where it took twenty-four), with exactly the same
  ground.

</details>

#### Maps finish plotting their routes sooner

Working out which ground is connected to which, for men, wheels and tracks, now takes a fraction of the time and runs for all three at once: the "Plotting the routes" step of loading is a second shorter on a standard map and five seconds shorter on the largest.

<details>
<summary>Explore this change</summary>

- **What was slow:** after the map is laid out, the game marks every stretch of ground a soldier, a truck and a tank can
  reach from every other, a million squares each on a standard map and four million on the largest. It went square by
  square, building a small list of neighbours for each, one movement class after another.
- **Now:** the neighbours are checked in place and the three movement classes are worked out side by side on separate
  processor cores. The result is the same to the last square, so routes and every seed play out exactly as before.
- Plotting the routes went from 3.8 to 2.8 seconds on a 1 km map and from 12.3 to 7.3 seconds on a 2 km map.

</details>

#### Battles load about fifteen seconds sooner

Working out where soldiers and vehicles can go, at the end of laying the map out, now takes under a second instead of about sixteen (two seconds instead of a minute on a 2 km map).

<details>
<summary>Explore this change</summary>

- After the map is laid out, the game works out every one of its million squares again for the routes men and
  vehicles take: how steep, how wet, what stands on it. It did that square by square, sixteen seconds of every
  battle's loading (in single-player, while the loading screen waits on the battle being set up). It now runs the same
  sums over the whole map at once, shared out over the processor's cores: under a second (two on a 2 km map,
  where it was a minute), with exactly the same routes.

</details>

#### Houses build faster as the camera reaches them

The stains and grime weathering every house wall are put together without working out each corner of each patch twice, so a house's upper floors and roof take a sixth less time to build as they stream in.

<details>
<summary>Explore this change</summary>

- **What was slow:** every wall of a house carries patches of weathering (grime under the eaves, rain runs, soot), each a
  small grid of shaded corners. When the house was put together, every corner of every patch was worked out again in the
  form the graphics card stores it, six times over for the triangles that share it, and a house has dozens of patches.
- **Now:** each patch is shaded once a corner, already in that form, and handed over as it is. Merged parts that share
  a colour or a face (most of them) also skip the repeats. Houses look exactly as before.
- Building a house's upper floors and roof went from 12.5 to 10.4 ms on average (60 houses of a town, timed one after
  another).

</details>

#### A burning room glows through its glass

Glass with a fire burning behind it glows orange, flames climbing it and never still, so a burning house's windows all read as on fire.

![A house on fire at night: a glazed pane that stayed dark before (left) glows with the room behind it now (right)](changelog/v2.2.0/fire-in-windows/fire-in-windows.jpg)

<details>
<summary>Explore this change</summary>

- **A burning room glows through its glass**: a window whose room is on fire glows orange, brighter tongues of flame
  climbing the pane, instead of a dark sheet of glass in a blazing house. Only a fire inside counts: one burning in the
  street just shines on the glass. It goes for a burning vehicle's windows too.

</details>

#### Smoother camera over grass and woods

The grass, bushes and forest floor ahead of the camera are now laid out alongside the game instead of in the middle of a frame, so panning over the battlefield no longer drags the frame rate down.

<details>
<summary>Explore this change</summary>

- **What was slow:** every 32 m patch of grass coming into view took about 12 ms of the frame to place, and a moving
  camera brought in two a frame. The console's `why` showed it as *grass*, 25 ms of every frame.
- **Now:** a background thread places them and the frame only adds the finished meshes. In the same AI battle with
  Dense vegetation (seed 3, a minute's play), grass went from 1.4 to 0.2 ms a frame on average, and the slowest
  5% of frames from 58 to 39 ms.
- The grass grows exactly where it did before: same clumps, same bushes, same stones.

</details>

#### No hitch when the camera first passes a headquarters

Each side's headquarters, the church and the bases' buildings are now built while the battle loads, so panning to them for the first time no longer freezes the picture for a fifth of a second.

<details>
<summary>Explore this change</summary>

- **What was slow:** scenery is built as the camera reaches it. Most pieces take a millisecond or two, but a side's
  headquarters (containers, a command post, a camouflage net, a gate) took 200 to 300 ms, and the church and a forward
  operating base 20 to 70 ms: a visible freeze the first time each came into view.
- **Now:** those few big buildings are built during loading, one a frame, and kept hidden until they come into view. In
  a single-player battle on the Low preset the worst frame went from 238 ms to 82 ms.

</details>

#### Quoined corners, tiled ridges and shaken roofs

Houses have finished corners, tiled ridges and hips, chimneys flashed in lead, shutters and guards upstairs, and roofs missing the tiles the shelling shook off.

![The same street before (left) and after (right)](changelog/v2.2.0/house-corners-and-roofs/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Corners:** house corners are closed and finished. Stone houses have dressed quoins bonded round the corner,
  most rendered houses have quoins picked out in pale paint, some brick houses have pale stone ones, and the plinth and the band under the eaves run round
  the corner. Two-storey houses carry them up both floors.
- **Roofs:** ridges and hips are rows of half-round tiles on mortar instead of a smooth pipe. Most tiled roofs have
  lost a few tiles, leaving dark gaps, sometimes with the loose tile lying askew below, and some have been patched
  with newer, brighter tiles.
- **Chimneys:** pots sit in a bed of cement and are black round the top, some are taller or have a cowl, and lead
  flashing runs round the stack where it comes through the tiles. On some cottages the chimney stands on the end
  wall, astride the ridge.
- **Neglect:** grass grows in the gutters of a house in three, and the downpipes run out over gullies.
- **Upper floors:** some houses have shutters on their upper windows, and others have iron guards across them.
- **Brick and render:** most brick houses have a row of bricks on end over their windows and doors, every rendered
  house has its window surrounds picked out in pale paint, and here and there a crack runs off a window. Old window
  glass catches the light a little differently from pane to pane.

</details>

#### Hills, woods and hedgerows on a lowland horizon

Level fields no longer run out into a flat grey band: hills, ridges and tree lines rise in layers beyond the boundary, and the far land fades into the colour of the sky.

![The same view at golden hour, dusk and midday: before on the left, after on the right](changelog/v2.2.0/lowland-horizon/horizon-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Layered distance:** beyond a level battlefield the country rolls on in low swells, then a belt of hills, then
  a ridge against the sky, each layer taller and paler than the one in front. Every map seed has its own skyline.
- **Tree lines:** woods stand back from the boundary behind a ragged edge, and broken hedgerows of trees cross the
  fields toward them, thinning into the haze.
- **Sky-coloured haze:** distant land now fades toward the colour of the sky at the horizon (gold at golden hour,
  rose at dusk, pale blue at midday) instead of grey, on mountain maps as well.
- The **Alpine distance haze** setting is now called **Distance haze** and applies on any map.
- The scenery is outside the playable map: it never blocks movement, shots or sight.

</details>

#### A brighter moon

A night battle's moon is half again as bright, so open ground, roads and men read by its light and its shadows instead of sinking into the dark.

![The same night before and after: the road, the flagpole's shadow and the grass come up out of the dark, and the lamplit windows still glow against it](changelog/v2.2.0/moonlight/moonlight.jpg)

<details>
<summary>Explore this change</summary>

- **Moonlight**: a clear night's moon lights the battlefield half again as strongly as before. The sky and the haze
  stay as dark, so the night keeps its look, but the ground under the moon reads, and so do its shadows: a wall's, a
  tree's, a man's. The middle of a moonlit frame comes up about a quarter in brightness.

</details>

#### Panning the camera costs less

Working out which parts of the map the camera can see, to stream the scenery in, now tests only the ground near the view instead of everything out to the horizon: a millisecond less of every frame the camera moves.

<details>
<summary>Explore this change</summary>

- **What was slow:** every frame the camera moved, the game checked which 128-metre squares of the map were in view, to
  build and show the scenery there. It boxed in everything out to the far edge of the view, well over two thousand
  squares, and tested each one, though only a score or so can be seen at once: about 0.9 ms of every such frame.
- **Now:** each row of squares is narrowed to the stretch the view can reach before testing, and the same squares come
  out (checked against the old way over ten thousand frames). The check takes 0.07 ms.

</details>

#### Hills weather in a fraction of the time

On Windows and Linux the rain that cuts gullies into the hills now runs in the game's native code: "Weathering the mountain ridges" is about two seconds shorter on a standard map and nearly ten on the largest, and the hills come out exactly the same.

<details>
<summary>Explore this change</summary>

- **What was slow:** laying out a map sends hundreds of thousands of raindrops down the hills, each cutting soil from
  steep ground and dropping it where the slope eases. Every drop runs on the ground the last one left, so the work can't
  be shared out between processor cores, and in the game's script it took 2 seconds on a 1 km map and 10 on a 2 km map.
- **Now:** on Windows and Linux the same rain runs in the game's native extension, with the same drops and the same
  arithmetic to the last bit, in 0.1 and 0.4 seconds. The Mac and browser builds keep the script's rain, and a seed
  makes the same hills on all of them.

</details>

#### Buildings and fences are put together faster

Merging a model's parts no longer reads each plain box back from the graphics card: a battle loads about five seconds sooner, and models built while you play cost less.

<details>
<summary>Explore this change</summary>

- Houses, walls, fences, sheds and vehicles are built of many parts that are merged into a few meshes to draw
  quickly. To merge a plain box part, the game read its shape back from the graphics card, half a millisecond with
  everything waiting, and there were ten thousand of them in a battlefield: about five seconds of loading, and a little
  of every model built as the camera reaches it in single-player. A plain box of any size is now worked out from one
  unit box instead, to exactly the same corners, faces and texture coordinates.

</details>

#### Squads walk up to the camera without a hitch

The game now builds at most one soldier's full-detail model a frame, so a squad coming close no longer doubles up the work in a single frame.

<details>
<summary>Explore this change</summary>

- When soldiers come close enough to be drawn in full detail, each gets his own animated model, about 25 ms of work.
  Up to two were built in the same frame, so a squad walking up to the camera stuttered. Now it's one a frame; the next
  man keeps his simpler distant figure for a frame or two longer, which at the edge of the detail range doesn't show.

</details>

#### A high street: parking down the main streets, street trees and marked crossings

The town's main streets are wider, with a parking lane down each side lined with worn bays, oil stains and the cars left in them, street trees in kerb build-outs, and stop lines, dropped kerbs and studded tactile paving at the crossings. Every car is cover.

[Watch: Seed 3, main versus this change: the main street by the square lined with parking bays and the cars left in them, a P sign and ticket machine on the pavement, both traffic lanes clear. Matched native camera motion at Low settings, Forward+; simulation held.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/parked-cars/parking-motion.webm))

<details>
<summary>Explore this change</summary>

- **Parking lanes**: the two main streets through the middle of town are wider than the side streets, with a parking lane down each side. A solid line marks it off from the two traffic lanes, and the dashed centre line runs between them. Side streets have no room to park.
- **Bays all along them**: bays are marked out down the parking lanes wherever a car may stand, in short runs, each with a blue P sign and, by the longer ones, a pay-and-display machine. About three in five still have a car, mostly ordinary hatchbacks and estates, facing the way the traffic ran on their side. Now and then one has burnt out in its bay. Every other car in town stands in a driveway or a car park, not in the street.
- **Bays that have been parked in**: the bays' lines are older paint than the traffic's and worn through in patches at the end by the lane, where every car has driven over them. Oil has soaked into the road down each bay, faint where the cars stood and darker drips under their engines, and grit has gathered in the gutter along the kerb.
- **Street trees**: the pavement is brought out across the parking lane at the ends of the runs, and most of these build-outs have a tree in an iron grate.
- **Marked junctions and crossings**: a stop line where each side street meets a main street, and one before each zebra at the lights. At both ends of each zebra the kerb is dropped flush with the road, with a pad of buff tactile paving behind it, its studs in neat rows.
- **Older paint**: the road markings are a duller white, chipped and worn through in places.
- **Where nobody parks**: no bay is painted in a junction's mouth, on a zebra, across a driveway, by a hydrant or at the bus stop. Both traffic lanes stay open past the parked cars, so a lorry or a tank still gets down the street.
- **For the fighting**: riflemen take cover behind the cars, and they catch fire and burn like the cars in the drives.
- Parking bays and street trees are in battles only. Missions' streets have their parking lanes and marked crossings but no parked cars.

![The town, a main street, a kerb build-out, the crossroads, a run of bays and a crossing's tactile paving from the same cameras, before and after](changelog/v2.2.0/parked-cars/comparison.jpg)

</details>

#### Tractors and vans by the roadside no longer hitch the camera

Parked vehicles that each have a look of their own, like farm tractors and vans, are now built a piece at a time as they come into view, as parked cars already were, instead of all at once.

<details>
<summary>Explore this change</summary>

- Parked cars that share a look are copied from one already built, or built over several frames if it's the first.
  Vehicles whose look is all their own (a tractor, a van) were built in a single frame instead, 40 to 95 ms, each time
  the camera came near one in a single-player battle. They now take the same few-milliseconds-a-frame route, and are
  never kept for copying, since no other vehicle looks like them.

</details>

#### Burning wrecks glow red hot

While a knocked-out tank or vehicle burns, the steel round the heart of its fire glows red hot in patches that breathe with the flames, fading as the fire dies.

![A brewed-up tank at night, 48 s after the hit: before (left) and now (right)](changelog/v2.2.0/red-hot-wrecks/red-hot-wreck.jpg)

<details>
<summary>Explore this change</summary>

- **Burning wrecks glow red hot**: while a destroyed vehicle burns, the plates round the heart of the fire glow a
  dull red that brightens to orange where it's hottest and shifts as the flames do, and the cracks in the char burn
  brighter. It all fades back to black steel as the fire goes out.

</details>

#### Rockets and missiles look like rockets in flight

RPGs, recoilless rounds, ATGMs and SAMs now fly with a small white-hot flame and a dense white smoke trail you can follow by day, glowing orange behind the motor at night and lighting the ground just under it.

[Watch: Before (top) and after (bottom): RPG rounds fired across the field at night. Each one now shows its flame, its lit smoke and a little light on the ground beneath it.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/rockets-in-flight/rocket-night-pass.webm))

<details>
<summary>Explore this change</summary>

- **The flame:** a small white-hot flame flickers at the nozzle of every rocket and missile, in place of the old
  orange ball.
- **The trail:** a dense white smoke trail that stays a continuous line instead of a row of puffs, swelling and
  thinning on the wind behind the rocket. It's easy to follow by day and from a normal battle view.
- **At night:** the motor lights its own smoke, orange close behind it and fading to grey further back, and throws a
  little harsh light on the ground only right under the rocket.
- The rocket itself is shaped like the round it is: a warhead, its nose cone and a thinner motor behind.
- The browser version leaves out the light on the ground.

![The same rocket pass before (left) and after (right): at night up close, at night from a normal battle view, and by day](changelog/v2.2.0/rockets-in-flight/rocket-before-after.jpg)

![Close up at night (top) and by day (bottom), before and after: the flame at the nozzle, the smoke lit orange near the motor and greying off behind it](changelog/v2.2.0/rockets-in-flight/rocket-close-up.jpg)

</details>

#### Woods come into view without hitches

The merged meshes the game draws a block of woods or houses with are now made in pieces of a bounded size, so no single step of merging a wood takes more than a few milliseconds.

<details>
<summary>Explore this change</summary>

- A block of trees was merged into one leaf mesh of some 300,000 corners, and its shadow into another, each made in a
  single step of 20 to 40 ms. Each is now split into meshes of at most 65,536 corners, made one a frame.
- In an AI battle on the Low preset (seed 3), panning across the town over the same stretch of play, the slowest step
  of merging scenery went from 40.5 to 7.1 ms, the slowest 1% of frames from 41 to 23 ms, and the worst frame from 115
  to 65 ms.

</details>

#### No more stutter as towns and woods come into view

Houses, walls and trees are merged into blocks for drawing a few pieces a frame instead of a whole block at once, so panning to a town or a wood no longer freezes the picture for a fifth of a second.

[Watch: Matched native fixture: houses, walls and trees stay visible while PR 318 builds the batch. Labels show the observed handoff; software Compatibility capture, not an FPS or hardware result.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/scenery-blocks-without-stutter/handoff.webm))

<details>
<summary>Explore this change</summary>

- **What was slow:** to draw a town or a wood cheaply, the game merges each 64 m block of houses, walls and trees
  into a few meshes. It merged a whole block in one frame, reading every piece back from the graphics card first,
  and a block at a town's edge has fifty pieces and more: a frame of 100 to 300 ms each time. The console's `why`
  and `hitches` showed these as *scenery construction*.
- **Now:** a block is merged a few pieces a frame, and its meshes are made one a frame, so no frame spends more than a
  couple of milliseconds on it. Crossing into a new part of the map also no longer re-sorts every building in view.
- On the Low preset, panning across the town in an AI battle (seed 3), stutters went from 40 to 11 in the same stretch
  of play, the slowest 1% of frames from 43 to 24 ms, and none of the stutters left is the scenery's.

Supplemental visibility check: the neutral fixture keeps all 18 component models covered before, during and after the handoff. Sixteen models join the batch; two roofs remain individual. Main completes at capture frame 15, this head at frame 24. The scenery is deliberately unchanged. This software-rendered fixture does not reproduce or validate the battle performance measurements above.

</details>

#### Firelight shadows fade instead of snapping

Shadows from fires, flashes and flares fade in and out as the camera moves rather than popping, and two fires side by side no longer trade a shadow back and forth.

<details>
<summary>Explore this change</summary>

- **Firelight shadows fade instead of snapping**: with Shadows from fire and flares on, the few lights near the camera
  that cast shadows change as you pan and as fires flare and die. Those shadows now fade in and out over a third of a
  second instead of popping, and a fire that has a shadow keeps it unless another is clearly brighter, so two fires
  side by side don't flick their shadows back and forth.

</details>

#### Woods load faster and stream in smoothly

Each kind of tree now comes in two dozen shapes, each tree turned and sized its own way, instead of every tree being built from scratch: battles load about fifteen seconds sooner and woods no longer slow the frame as you pan over them.

<details>
<summary>Explore this change</summary>

- **What was slow:** every tree on the map (well over a thousand) was built from its scanned trunk and leaves on its
  own, about 15 ms a tree. A host spent around 16 seconds of the loading screen on trees. In a single-player battle,
  where your screen builds the scenery as the camera reaches it, every wood you panned over cost a slow frame per tree.
- **Now:** each kind of tree (broadleaf, conifer, orchard, alpine, and their burnt snags) comes in 24 shapes built once,
  and each tree takes one of them, turned about its trunk and up to a tenth bigger or smaller. A tree still looks the
  same wherever it is seen, and a felled tree is still the one that stood.
- In an AI battle (seed 3), map generation went from 72 to 56 seconds and the game used about 330 MB less memory. In a
  single-player battle on the Low preset, building scenery went from 5.4 to 3.7 ms a frame.

</details>

#### Big battles keep their frame rate on slower computers

The game now gives the soldiers' animation a fixed share of each frame: men near the camera move every frame, and those further off take turns, so a crowded fight slows the animation of the middle distance a little instead of the whole picture.

<details>
<summary>Explore this change</summary>

- **What was slow:** every soldier near enough to be drawn in full detail was animated each frame (or every second or
  third frame further off). On a slower computer, a fight with dozens of men in view spent most of the frame on them.
- **Now:** men within 25 m of the camera are animated every frame, as before. The rest share a fixed 3 ms of each
  frame, taking turns, and a man whose turn comes later catches his animation up. On a fast computer that rarely changes
  anything; on a slow one, men in the middle distance move a little less smoothly while the frame rate holds.

</details>

#### No stutter when soldiers walk up to the camera

The infantry character is loaded once and kept, instead of being read from disk again for every soldier who comes near the camera: drawing a man in full detail now takes a fiftieth of a second, not a third.

<details>
<summary>Explore this change</summary>

- **What was slow:** each soldier who came close enough to be drawn in full detail loaded the infantry character (twice)
  and his rifle from disk again, because nothing kept them once loaded. That was about 0.3 s a man on a fast computer,
  and well over a second on a slower one: the long *soldiers* stutters the console's `hitches` showed while a squad
  moved past the camera.
- **Now:** they're loaded once and kept, so drawing another man in full takes about 25 ms. The very first load (a second
  and a half) happens behind the loading screen.
- Following a squad in a single-player battle on the Low preset (seed 3), the worst frame went from 484 to 79 ms.

</details>

#### Soldiers veer to cover they pass on the march

On the march, men now and then veer to a wall, sandbags or a car they're passing and fall back into place past it, never stopping, so a squad on the move looks alert.

<details>
<summary>Explore this change</summary>

- At most a third of a squad does it at once, and the squad leader keeps to his route, so the formation holds.
- Each man waits 9 to 15 seconds before doing it again, and slows only a little while he veers off.
- Squads arrive as quickly and as closely grouped as before.

</details>

#### Squads march in formation, vehicles turn round and drive in column

Squads march in wedges and road columns that keep up with their leader, vehicles plan how to turn round instead of grinding against walls, and vehicles sent together drive as a column.

<details>
<summary>Explore this change</summary>

- **Squads march in formation**, as in Company of Heroes. Men keep pace with their leader rather than trailing behind him: a wide wedge in the open, a tight one among houses, a staggered column on a road. They squeeze through gaps and open out again past them, and each man drifts a little about his place so it doesn't look like a drill.
- **Big orders move at once.** Men no longer stand waiting for a route when many squads are given orders together: in a 400-man march, idle time went from about 16 seconds a man to almost none.
- **Vehicles plan how to turn round.** A spot close behind is backed into. Further off, a tank pivots, a car or APC comes round on full lock if there's room, makes a three-point turn if there isn't, and backs out of a lane or along a bridge too narrow to turn on. Before, they turned straight into the wall and had to back off.
- **Smoother corners.** Vehicles start a turn before the corner instead of overshooting it, and no longer circle a spot that sits inside their turning circle.
- **Columns.** Vehicles sent together on a long drive form a column: they join the leader's route, keep their distance, go through gaps one after another and fan out at the end.

</details>

#### A town centre: terraces of shops along the main streets

The middle of town is built up like a real high street: rows of shops with flats over them, two and three storeys, shoulder to shoulder on the back of the pavement, where there used to be scattered houses in big gardens.

[Watch: Current target aba2ccf3 versus town-centre 2d6f60b7: matched seed-3 neutral fixture, high view then street glide. Software llvmpipe Compatibility; no actors or simulation.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/town-centre/town-centre-motion.webm))

<details>
<summary>Explore this change</summary>

- **A high street**: along both main streets, from the crossroads out to the side streets, shops and the odd house stand wall to wall on narrow plots, their fronts on the back of the pavement, with shopfronts, awnings and their wares outside. Most are two storeys, many three, now and then a single-storey shop.
- **Party walls**: the wall between two neighbours has no window or door in it, on the ground floor or the floors above, and the roofs meet in gables, not hips.
- **Passages and yards**: every few houses a paved passage leads through to the concrete back yards, walled in brick at the back with a gate, fenced from each other.
- **The street furniture moves with them**: the street lamps there stand by the kerb, clear of the awnings, and no telegraph poles run down the middle of town. The bus stop is on the way out of town.
- **The suburbs stay suburbs**: the playground, park, car park, allotments and bombed-out lot are further out, among the detached houses and their gardens. The square is where it was.
- **For the fighting**: the main streets near the middle are now walled in. Every shop and house has its door on the street, men fight from the windows, and the passages are the quick way through to the backs.

The supplemental clip compares the current target `aba2ccf3` with `2d6f60b7`; the original still above remains the historical `37464cbb` → `0677bc22` comparison. The clip uses identical cameras and light on flat fixture ground to show shopfront continuity and the open square, not gameplay or performance. Parked-car panel stippling appears on both sides. All capture frames completed, with renderer resource-leak warnings at shutdown.

![Seed 3, before and after: the town from the battle camera, and down a main street](changelog/v2.2.0/town-centre/comparison.jpg)

</details>

#### No freeze when supply trucks and new vehicles roll out

The models of the vehicles a battle keeps sending are built ahead, a little each frame, so a supply convoy leaving its depot or a new tank arriving no longer freezes the picture.

<details>
<summary>Explore this change</summary>

- **What was slow:** a side's vehicles each carry their own markings and kit, so every truck, tank or helicopter that
  arrived built its model in the frame it appeared: a tenth of a second for a truck, and half a second for the
  convoy that leaves the depots every minute. On a slower computer that was the long freeze you saw once a minute.
- **Now:** the game keeps spare models of the vehicles it is sending (three supply trucks a side, and one more of any
  kind that has just arrived), built a couple of milliseconds a frame, and the first convoy's are built while the
  battle loads. A new vehicle takes a finished one. Its kit is the same standard kit, packed a little differently.
- In an AI battle on the Low preset (seed 3), the frame the first convoy leaves went from 290 to 130 ms, and each
  convoy after it from 340 ms to about 55 ms, the one frame in which the replacement spares are assembled.

</details>

#### Vehicles come into view with fewer slow frames

When a vehicle model is built as it comes into view, its far-off version is now made from the triangles the game already has in hand instead of reading them back from the graphics card, which removes most of the slow frames that came with it.

<details>
<summary>Explore this change</summary>

- **What was slow:** every vehicle model gets a simplified version for drawing it far away. It was made from the
  finished model's meshes, read back from the graphics card piece by piece, which held up the frame 5 to 30 ms each
  time, several times for one vehicle (hull, turret, wheels).
- **Now:** the model's pieces keep their triangles while it's being put together, its far-off version is made from
  those, and they're let go straight after. Vehicles look exactly as before.
- In a single-player battle on the Low preset, the frames this work held up past 4 ms went from 25 (262 ms in all, the
  worst 30 ms) to 5 (63 ms, the worst 18 ms).

</details>

#### Birds, fish and dolphins move like the real thing

Flocks swirl and ripple instead of moving as one rigid block, shoals scatter and regroup, and buzzards ride the rising air in company.

[Watch: The same starlings frightened off the same field, before and after. Before, the flock lifts and flies as one rigid block. After, it rises in a wave and spreads into a loose cloud that shifts as each bird keeps its own place.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/wildlife-moves-and-flocks/flock.webm))

<details>
<summary>Explore this change</summary>

- **Flocks in the air** have no leader. Each bird keeps its own place in a loose cloud and catches up a moment
  late, so the flock stretches, bunches and ripples as it turns, with every bird banking into the turn.
  Sparrows dip and rise as they fly. Wings bend through each beat, birds beat harder climbing away and mostly
  glide on the way down, and each one flares its wings to brake as it lands. Before, the whole flock turned
  as one rigid shape.
- **Taking off and landing**: frightened, the birds nearest the danger go up first and the rest follow in a
  wave. Coming down, the front of the flock lands first, and each bird lands about where it was flying instead
  of crossing over the others.
- **Feeding on the ground**, a flock works slowly across the field in one direction. Starlings and pigeons left
  at the back fly over the others to the front, and birds look up now and then.
- **Ducks** fly in a line or a ragged V and paddle about in file.
- **Fish** come in tight shoals of small fish, or two to four big fish together. Each one swims in flicks of the
  tail and glides. A fright scatters the shoal outward, and a few seconds later it closes up again.
- **Buzzards and gulls** circle up in rising air, then glide off in a straight, sinking line to the next.
  Crows go about in twos and threes. Birds in company share a circle and leave it one after another, and when
  one is frightened the others go with it.
- **Dolphins** weave in and out of the pod and change places, and a calf stays close.

</details>

#### Houses with damp, patched render and dressed windows

House walls show their age: damp creeping up from the ground, render patched where it fell off, and windows and doors set in proper surrounds.

![The same street before (left) and after (right)](changelog/v2.2.0/worn-house-walls/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Damp at the foot of the walls:** a dark, blotchy tide line that wanders along each wall, pale with dried
  salts along its edge and green in places.
- **Patched render:** here and there the render has been made good, some patches left bare grey cement and
  some painted over in a fresher shade, with a hairline crack round each.
- **Window and door surrounds:** stone houses have dressed stone up the sides of their windows and doors, and
  most rendered houses a smooth render band, so the openings look set into the wall.
- **Tiled gables** have their edge tiles running out past the barge boards on a pale line of mortar.
- Every house wears the same way every time, for every player.

</details>

### Fixed

#### Shell bursts no longer fill the view with glowing haze

A shell burst no longer hangs a huge glowing ball of haze over the field: by day it's a blink, at night a soft glow round the smoke it lights. Dust and smoke at night now read moonlit grey instead of black, headlight beams show more in dust and mist than in clear air, and tail lights glow softly.

[Watch: Before (top) and after (bottom): shells bursting at night while a machine gun fires across the field. Before, each burst washed the view in orange haze. Now the burst lights its own smoke and the air close round it, then fades.](https://web-production-5a4c1.up.railway.app/changelog/#v2.2.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.2.0/burst-glow-and-night-smoke/night-bursts.webm))

<details>
<summary>Explore this change</summary>

- **Shell bursts:** a burst's flash used to light the haze for 20 metres round it, so for a third of a second the
  field disappeared behind a glowing ball. That happened by day too. Now, by day, the flash is a blink the daylight
  swamps. At night it puts a soft glow in the air close round it, and the smoke over it is lit hot near the flash and
  dims towards the edges. Muzzle flashes are toned down the same way.
- **Smoke at night:** dust and smoke clouds were near black against the moonlit field. Now they read moonlit grey,
  a little darker than the ground round them, as they do by day.
- **Headlights:** beams show softly in clear night air and brightly through mist, dust and smoke.
- **Tail lights** throw a soft red glow on the ground behind a vehicle, not hard red patches.

![Before and after, matched seed and camera: a shell burst at night and on an overcast day, 0.1 s after it went off; a battle at night (moonlit smoke, softer tail lights); and the browser version at night](changelog/v2.2.0/burst-glow-and-night-smoke/before-after.jpg)

![One burst, before and after, at night and by day, from the instant it goes off to 3 seconds later](changelog/v2.2.0/burst-glow-and-night-smoke/burst-over-time.jpg)

</details>

#### Click a building anywhere on it

Clicking a building's walls or roof now selects it. Before, only its footprint on the ground counted, so tall buildings and works built inside others were often hard to select.

<details>
<summary>Explore this change</summary>

- **Tall buildings:** clicking a watchtower, barracks or factory anywhere on it selects it. Before, a click high on the
  walls often missed, because only the ground under the cursor was tested.
- **Works inside works:** an MG nest inside a FOB's perimeter, or sandbags at a watchtower's foot, can be picked out.
  Before, the bigger building took the click.
- **The fallen** no longer get in the way: a body lying beside a building doesn't take a click meant for the building.

</details>

#### No lens ring round a big fire

With Lens flare on, a burning tree or house close to the camera no longer throws a huge orange ring across the frame; the sun still flares as it did.

![Top: a burning tree at dawn before and after, the ring gone. Bottom: looking into the dawn sun before and after, its flare unchanged](changelog/v2.2.0/fire-halo/fire-halo.jpg)

<details>
<summary>Explore this change</summary>

- The lens's halo, a ring a real lens throws round the very brightest lights, now comes only from light far past
  white, as its streaks already did. The sun still throws it; a fire filling part of the frame, which is bright but
  nowhere near the sun, no longer draws an orange ring across half the screen.

</details>

#### No sun glare under a cloudy sky

In rain, overcast and snow the wet cars and streets no longer catch a hidden sun as a white-hot spot that flared rainbows across the screen.

![The same rainy moment before and after: the parked car's windscreen no longer flares the lens, and the street shows the grey sky instead of a sun that isn't there](changelog/v2.2.0/no-sun-under-cloud/rain-glare.jpg)

<details>
<summary>Explore this change</summary>

- Under a lid of cloud (rain, overcast, snow) there's no sun's disc to see, so the sky no longer paints one and the
  sunlight no longer throws a mirror highlight. Before, a wet windscreen or bumper caught it as a blinding spot, and
  the lens flared streaks and rainbow ghosts across the frame from it. Wet glass and streets now show the cloud.
  In haze the sun's glint is halved; clear skies are unchanged.

</details>

#### Soldiers move the way they lie, kneel and dive

A man throwing himself flat now goes down in one movement and stays down, instead of sliding along like a plank and then lying down a second time. Prone men crawl the way they move, and men rising to move off get up in step.

![Before (left) and after (right), the same moment a third of a second apart: a squad diving behind a wall. Before, they slide flat as boards and then kneel and lie down again; now they drop straight into the prone position they keep.](changelog/v2.2.0/prone-animations-match/squad-dive-before-after.jpg)

<details>
<summary>Explore this change</summary>

- **Diving for cover:** a soldier who throws himself to the ground goes down through the real lie-down movement,
  timed to the dive, and lands in the prone position he keeps.
- **Moving while prone:** backing off a crest, flinching under fire and crawling along a low wall all keep the
  prone crawl instead of switching to a stiff stand-in pose. Lying still behind a wall still uses the
  propped-up firing pose.
- **Crawling to a flank:** a prone man moving off to his side swings his body round to crawl that way, and turns
  back to face the enemy when he stops, instead of sliding sideways while crawling forward.
- **Getting up to move:** a man rising from prone to walk or run gets to his feet within a step or two instead of
  dragging the slow get-up along the ground behind him.

![The pose gallery: the man on the right is crawling off to his left, so he has swung his body round to crawl that way instead of sliding sideways on his belly](changelog/v2.2.0/prone-animations-match/crawl-to-flank.jpg)

</details>

#### No more surf and droning rumble under every battle

The wind no longer swells like waves on a beach under everything, and the distant battle is now the odd far-off gun, more often as the fighting heats up, instead of a low drone and the same five thumps every eight seconds.

<details>
<summary>Explore this change</summary>

- **The wind** sits lower under the battle and gusts more gently. Before, its broad rush swelled up and down every few
  seconds, loudest zoomed out where the commander spends most of the battle, and it sounded like the sea.
- **The distant battle** used to be one eight-second loop, always on: a low murmur that also read as surf, and the same
  five artillery thumps in the same order, round and round. Now it's single far-off guns, a pair or a ripple at a time,
  in five variants at random pitches and times, plus far machine-gun bursts once the fighting is hot. A quiet field
  hears only the odd one, every half a minute or so; the thick of a battle, one every few seconds.
- Before the first shot, the background is about 5 dB quieter, and the constant low murmur under it is gone.

</details>

#### Same seed, different map size

A battle on a new map size after one on the same seed could break the ground's grids and fill the game with errors. Each map size now gets its own.

<details>
<summary>Explore this change</summary>

- Playing a second battle with the same seed on a bigger or smaller map now lays its ground out afresh, instead of
  reusing the last map's mud and leaving the new map with grids of the wrong size.

</details>

#### Soldiers keep moving smoothly after vaulting a wall in single-player

In a single-player battle, a soldier walking on after vaulting a low wall no longer freezes in place on screen for as long as he keeps walking.

<details>
<summary>Explore this change</summary>

- In single-player the battle runs in a separate background process and your screen draws what it sends. That side
  has no map of the walls, and checking whether a man was still over one failed every frame. While he walked on after
  a vault his animation stopped updating, and on a development build every such frame also stalled for a moment.

</details>

#### Squads and vehicles stop getting stuck on corners

Men and vehicles no longer stall at the corners of buildings, the shoulders of hills and the ends of bridges: they get round them and carry on to where they were sent.

<details>
<summary>Explore this change</summary>

- **Squads:** about one route in four had a leg that cut a corner the men then refused to walk, so a squad could stand at a house corner or a hillside re-planning the same route for the rest of the battle. Every leg of a route is now one they can walk.
- **Vehicles** steer for the corner and turn at it, instead of aiming at the road beyond it and grinding along the wall until wedged.
- **Bridges:** tanks and IFVs nosed against the end of a parapet can still pivot or back clear of it, instead of freezing there.
- **Getting unstuck:** a hung-up vehicle backs off swinging its nose towards its route, tries the other way if that got it nowhere, and pulls forward if it was reversing in.

</details>

## v2.1.0: Command the battle, not the screen

*1 December 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.1.0)

### New

#### Working farms

Barns are fitted out inside: hay stacked in a corner, stalls with their mangers, a cart, a workbench, tools on the walls. Farmyards have a parked tractor, a water trough, a plough and a harrow, a churn stand at the gate, a hen house with its hens.

![Two barns with the roof off, and a farmstead, before and after](changelog/v2.1.0/farm-life/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **In the barn**: small bales stacked in a back corner with a few pulled down, stalls along the back wall with their mangers and hay racks, a cart in the middle loaded with bales or sacks, a workbench, a barrow and milk churns along one end, feed sacks along the other. Tools hang on the walls: a scythe, rakes and forks, a horse collar, rope, a lantern. It all keeps clear of the barn's door.
- **Round the yard**: a tractor parked on most farms, a water trough by the barn, a plough and a harrow put away beside it, a churn stand at the gate, a hen house with its run and its hens, a wheelbarrow.
- The tractor gives cover like a parked car. The rest is scenery: tanks and blasts knock it over, and what's in the barn doesn't block your men.

- Intact fitted barns no longer receive an extra random solid cover crate through their hay stacks or equipment. Ruins keep their scattered cover.

![What a farm keeps round its yard](changelog/v2.1.0/farm-life/farm-kit.jpg)

</details>

#### Illumination flares: fight by flarelight at night

At night men see only a short way. Mortars now fire star shells: magnesium flares that drift down under parachutes, light the ground and everyone on it, and throw shadows that swing as they fall. The AI lights up night attacks too.

[Watch: A flare's last ten seconds over a line of walls at night: the charge swings under its chute, the cold white light pools beyond the wall and fades to dark, and the shadows of the men and bushes swing with it until it gutters out.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/illumination-flares/flare-night.webm))

<details>
<summary>Explore this change</summary>

- **Night is dark now.** In a night battle a Coalition soldier spots an enemy about 34 m off with his night sights,
  a Rebel only about 25 m. Vehicles see 80% of their usual range through thermal sights; aircraft and drones are
  unaffected.
- **What's lit is seen.** Anyone under a burning flare is seen as far as by day, on either side. Firing gives a man
  away for a moment too: his muzzle flash shows in the dark.
- **Star shells:** select a mortar team or a mortar pit and fire **Illum** (two shells, the second going up as the
  first burns down), or call the cheap **Illumination** fire support, ready from the start. Each flare bursts about
  70 m up, burns for 35 to 45 seconds, drifts on the wind and swings under its chute.
- **The AI fights by flarelight:** where its men hear fire they can't see, it puts a star shell up, aimed a little
  upwind so the flare drifts over the spot.
- The flare burns a cold, bluish white. Its light falls off as real light does, a bright pool under it fading to
  dark a hundred metres out, glows in the night haze, and the two nearest flares cast moving shadows.

![The same moment without the flare (left) and with it (right): moonlight, then a hot pool of cold white light beyond the wall, bushes and men casting shadows toward the camera, and the dark again past it](changelog/v2.1.0/illumination-flares/with-and-without.jpg)

![Two seconds apart, the charge at either end of its swing: the bushes' shadows lean one way, then the other](changelog/v2.1.0/illumination-flares/swing.jpg)

</details>

#### A parish church on the edge of town

Skirmish towns now have a stone parish church in a walled churchyard where a road comes in: a place to fight over, with a west door under its tower and a south porch, windows to fire from, and a spire you can see across the map.

![The church from its road; its west door and south porch, and men fighting their way in with its roofs lifted; inside, and from behind](changelog/v2.1.0/parish-church/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The church** stands back from one of the roads into the town, its tower to the road: a nave of coursed stone with dressed quoins and buttresses, tall traceried windows with a hint of stained glass, a lower chancel, a steep slate roof, and a west tower with a clock, louvred belfry, battlements, pinnacles and a slate spire with a cross.
- **Two ways in**: the west door, through the open archway at the foot of the tower, and the south door in a timber porch on low stone walls (cover for whoever holds it). Both open like a house's door, and men clearing the church stack on both.
- **A place to fight**: the windows are chest high to fire from, the roofs lift off when your men are inside, over the pews, the pulpit, the lectern, the font, the choir stalls and the altar, and a squad told to hold the church takes its places inside, at the windows and doors. Its slate roof rarely catches fire; its walls give cover and come down to rubble like a house's.
- **The churchyard** round it has a low stone wall with a gate, paths up to the west door and round to the porch, rows of graves either side and behind, and a dark conifer at each front corner.
- Missions' towns are unchanged; a skirmish map with no room by its roads has no church.

- A broader path through the gate and a small west-door landing make the entrance readable from command height. The linked path to the south porch is wider too.

</details>

#### Snow

A new weather: snow falls past the camera, lies white over the battlefield and gathers on roofs, hulls and trees; every shell hole and track churns it into dark mud and slush, and fires and engines melt it back to wet earth.

[Watch: A tank drives in through untouched powder, leaving its tracks, then idles: its engine's warmth clears the deck from the grilles over the engine forward, to bare, wet metal, while the rest of the hull gathers snow. When it drives off, only a small patch of slush behind the exhaust is left on the ground. Actual gameplay, Forward+ (left) and Compatibility (right), Medium: driving at 2× speed, idling at 50× time lapse.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/snow/track-engine-thaw.webm))

<details>
<summary>Explore this change</summary>

- **Pick it** under Settings > Lighting & Look > Time of day & weather, in the menu's Time and weather row, or in photo mode. A random battle snows now and then, about one in twenty.
- **The light** is flat and cold: a weak sun with barely any shadow, a pale blue-grey sky, and haze closing in.
- **Snowflakes** drift down with the wind and flutter as they fall, staying put in the world as you pan through them.
- **The ground** never lies evenly. The wind strips it thin off the rises that face it and the ridges, scours long streaks along its line and carves the packed snow into low ridges, and drops it deep and smooth in the hollows, the gullies and the lee of the hills; slopes facing the sun thin first. Where it's thin the winter grass, tussocks and stones poke through in clumps, and where it's deep the open ground is clean. Under the trees it lies thinner, with a bare well of needles round every trunk. Shell holes and the earth they throw up show as dark mud and grey slush, and tracks leave dark lines through it. Dirt roads become slush lanes between white verges; town streets are ploughed, with low banks of snow along the kerbs and black, wet slush in the wheel lines, and the pavements, paths and the square are trodden grey along the ways people take, with paths worn through the gardens.
- **Everything standing in it** gathers snow on its upper faces: roofs, window ledges, fence tops, sandbags, camouflage nets, trench spoil, trees, bushes and grass, and walls stay bare but for a crust plastered on the side facing the wind. Trees hold it in lumps on their boughs. Under the trees the leaf litter is buried, and the ferns go winter brown with snow in clumps on their fronds.
- **Roofs** each hold their own. The wind loads the slope in its lee and scours the one facing it, and the sunny slope thins first. Steep sheet roofs shed most of it in streaks; flat roofs keep a full coat with drifts banked against the parapets. The snow curls over the eaves in a rounded lip that shows how thick it lies. Barns are cold and keep a thick coat; most houses are lived in and warm, so their roofs thaw round the chimney and over the rooms, the snow going thin, then to grey slush, then to bare tile dark and glossy with meltwater, with icicles hanging from the eaves.
- **Vehicles** keep snow only on their flat tops (the deck, turret roof, fenders and stowage), in patches of their own; it slides off the glacis and sides, and the warm engine deck stays bare and wet. A vehicle standing still gathers a full load, and driving or swinging its turret shakes most of it off, so a parked or wrecked tank is far whiter than one in the fight.
- **Drifts.** The wind heaps the snow against walls, houses, hedges, fences and wrecks: banked against the side away from the wind, rising to a rounded crest a little way out and tailing off a few metres beyond, tapering round the ends of the wall, deeper along some stretches than others, longer behind a tall wall or a hedge, with a smaller bank on the windward side standing off a scoop the wind scours at the wall's foot. The thin outer edge meets the ground instead of floating above it. The grass in a drift is buried; knock the wall down and its drift goes with it, even while nearby drifts are still being built. Where roofs overlap, the remaining roof keeps the ground sheltered after one is destroyed.
- Opening a snow battle no longer leaves an unexplained thaw patch beneath the starting camera.
- **Heat melts it.** A fire thaws the snow round it, the ground to bare, wet earth with a rim of grey slush, the bushes to bare, wet twigs, and the streets, yards and neighbouring roofs to wet stone and tile, and it melts the snow off whatever is burning: a roof, a wreck, a tree. A vehicle that stands with its engine running clears its own engine deck, the grilles first, to bare, wet metal, the bare stretch creeping forward along the deck the longer it runs; on the ground its exhaust leaves only a small patch of slush. A gun that has fired sheds the snow off its barrel until it cools. Thawed ground stays bare after the fire is out and only whitens again slowly while the snow keeps falling.
- Snow that starts mid-battle settles over a few minutes and thaws slowly when it stops. The deep snow muffles the wind and the distant battle.
- It's looks only: nothing sees, moves or burns any differently in snow. It works in the browser too.

![A town in falling snow. The snow lies unevenly with the land: the rises facing the wind are scoured to pale straw, the hollows and lee slopes are deep and white, and the roofs differ house by house.](changelog/v2.1.0/snow/town-in-snow.jpg)

![The town square: streets ploughed with low banks along the kerbs and black slush in the wheel lines, the square trodden grey along the ways people take, dead grass showing through the thin snow on the open lot, and a warm house thawing round its chimney through slush to wet tile.](changelog/v2.1.0/snow/street-in-snow.jpg)

![A house's roof under a full fall: the snow follows the tile courses in faint ribs and curls over the eaves in a rounded lip. The wall stays bare.](changelog/v2.1.0/snow/roofs-in-snow.jpg)

![A tank that has been fighting carries snow only in patches on its flat tops: it has slid off the glacis and sides, the warm engine deck is bare and wet, and the shrubs round it have browned for the winter.](changelog/v2.1.0/snow/tank-in-snow.jpg)

![Heat melts it: a burning wreck has thawed the ground round it to dark, wet earth, a burning hedgerow has left a band of flattened winter grass, and the tank idling beside them has cleared its own engine deck, leaving only a small patch of slush behind its exhaust.](changelog/v2.1.0/snow/melt-in-snow.jpg)

![The wind (blowing left to right here) heaps the snow against a hedgerow and a stone wall: a rounded crest in the lee, tailing off a few metres beyond and meeting the ground with no edge, with a smaller bank on the windward side. The wall's faces stay bare.](changelog/v2.1.0/snow/drifts-in-snow.jpg)

![The same town and the same tank battle under an overcast sky and in snow: white roofs and fields, slushy streets with white gutters, patchy snow on the tanks that have been fighting, tread marks through it and mud round the burning wreck.](changelog/v2.1.0/snow/comparison.jpg)

![Dry grass, current main above and the snow branch below: the grass and shrubs retain the same appearance. Same seed, camera, time and Medium settings in Compatibility; the background fires can differ.](changelog/v2.1.0/snow/dry-grass-comparison.jpg)

[Watch: Earlier close view of snow along a burning hedgerow, before the bank-edge correction below. Four seconds at normal speed, Medium settings, Compatibility renderer.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/snow/hedge-motion.webm))

[Watch: Bank edge before (left) and after (right), first at gameplay zoom and then from a low camera. The raised, jagged rim now meets the terrain; the pale shading contrast remains. Matched seed, camera, timing and Medium settings, Compatibility renderer.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/snow/bank-edge-comparison.webm))

</details>

### Improved

#### Command the battle, not the screen

A quieter battle screen: orders show as you give them and then step aside, rest the cursor on a squad to see how it's doing, radio traffic comes over a command net, and a doctrine tree takes you from light vehicles to tanks, gunships and a patrol ship.

![Before: every squad's order drawn on the ground and written in the order of battle](changelog/v2.1.0/battlefield-command/quiet-before.jpg)

<details>
<summary>Explore this change</summary>

- **Orders step aside.** A new order shows its route for a moment as you give it, the squad answers, and then it's
  out of sight. Select a unit or rest the cursor on it (on the ground, its map symbol or its line in the order of
  battle) to see its orders again; the tactical map (Tab) shows everyone's.
- **Hover a squad** for its card: callsign and type, how many are fit to fight, their nerve, their ammunition, what
  they were told and what they're doing, and the man under the cursor. Vehicles show their role, damage and who's
  aboard.
- **The command net.** Radio traffic - your XO, the mission, other commanders - is heard one transmission at a time
  as a subtitle low in the middle of the screen, with a burst of squelch, instead of piling up in the corner.
  Squads answer your orders on it, and vehicles in their own words: a crew moves, a helicopter is inbound, a boat
  gets under way.
- **Fewer notifications.** Three lines at most; the same news again counts up on one line instead of stacking, and
  routine news (a squad trained, a building finished) passes quickly.
- **The order of battle** is grouped into infantry, support, and land, air and sea vehicles, and stays quiet until
  a unit needs you: routing, pinned, low on ammunition, in contact. Click a heading to select every unit under it.
  It, and the fire missions below it, step back while you watch the battle and come up as your cursor goes to them
  (Settings > Interface > Quiet side panels).
- **Finished objectives** fold into one line after a few seconds, so the list holds what's still to do.
- **The doctrine tree** (Y, or the Research Post) replaces the two big research tiers: steps in four branches -
  land, air, sea and the infantry's kit - from mechanised infantry to armour, air defence, artillery and robots,
  from army aviation to attack helicopters and drones, from riverine boats to a patrol ship. Every vehicle in the
  game is on it, and each locked vehicle says which step it needs. Click a lit step to research it.

![After: the same moment, with only the battle and what needs you](changelog/v2.1.0/battlefield-command/quiet-after.jpg)

![The hand on Charlie 1: its route and order come back on the ground, and its card shows strength, nerve, ammunition and the man under the cursor](changelog/v2.1.0/battlefield-command/squad-hover.jpg)

![The doctrine tree: land, air, sea and the infantry's kit, with what each step costs, needs and unlocks](changelog/v2.1.0/battlefield-command/doctrine-tree.jpg)

![A squad answering its order on the command net](changelog/v2.1.0/battlefield-command/command-net.jpg)

</details>

#### Planes bank through flyovers

Jets and reconnaissance planes lean into curved approaches and departures. The A-10 eases into its climb as it pulls out of the pass.

![At the same point in the flyover, the A-10 previously held its wings level. Now it banks into the curve.](changelog/v2.1.0/banked-flyovers/comparison.jpg)

#### Bounce light: in the shade, behind smoke, round fires

Bounce light now lifts what stands in shade, such as a tank's shaded side and the ground in its shadow, and leaves sunlit grass and decks as they were. It stays hidden behind smoke and dust, and goes round a room more than once.

[Watch: Golden hour, panning and zooming out over the town at 60 frames a second, bounce light on.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/bounce-light-shade/golden-pan.webm))

<details>
<summary>Explore this change</summary>

- **Where it belongs:** sunlit grass, roads, roofs and hulls no longer take a yellowish lift. The light lands in the
  shade beside them, where bounce light really shows. Men and vehicles take only a faint fill from the ground round
  them, so camouflage keeps its colours, and the shadows on open ground keep their depth.
- **Behind smoke and dust:** a dust cloud in front of a hull or a wall hides its bounce light, as it hides the hull,
  instead of the light showing through.
- **Coloured walls tint their surroundings:** a red-brick house faintly reddens the shade at its foot, even from
  the command height.
- **Rooms lit through their doors:** with a house's roof lifted, sunlight on its floor lights the shaded floor and
  walls round it.
- **Light goes round more than once:** what one wall throws onto the floor is thrown on again, into the corners of
  a room, and settles in a second or two.
- **Fires and lamps throw it too:** a burning car lights the wall and ground beside it in its colour.
- **Steady at the frame's edges.** Wet roads and smooth surfaces in shade also pick up a faint sheen of the colours
  round them.

### Light on newly revealed surfaces

Moving the camera or a vehicle no longer lets multi-bounce feedback borrow the
previous frame's light from a different surface. Each interpolated history sample
must agree in depth and facing before it can light the next bounce. This leaves the
existing shade strength, sunlight restraint and exposure unchanged.

The device regression is `godot --path . --rendering-method forward_plus --script
tests/fixtures/ssgi-feedback.gd`. It checks a stable surface, newly revealed ground,
a different-facing neighbour and an interpolation footprint crossing their edges.

The matched clip is a software-Vulkan capture at 30 fixed simulation frames per
second. It demonstrates the in-game view, not hardware speed. Source revisions,
camera settings and renderer setup are recorded in `bounce-light-shade/surface-history-capture.json`.

![A tank on sunlit grass: its shaded side and skirts lift a little with the grass's light (off above, on below)](changelog/v2.1.0/bounce-light-shade/tank.jpg)

![The same, bounce light only (four times brighter): a faint, even fill on the shaded hull side; the sunlit deck and lawn stay as they were](changelog/v2.1.0/bounce-light-shade/tank-light.jpg)

![A squad on grass by a road at midday: their camouflage and the shadows under them keep their depth](changelog/v2.1.0/bounce-light-shade/squad-grass.jpg)

![The same, bounce light only (four times brighter): a faint fill on the men, and nothing on the sunlit grass and road](changelog/v2.1.0/bounce-light-shade/squad-grass-light.jpg)

![Dust in front of a tank: laid over the dust, the hull's bounce light showed through it; now the dust hides it as it hides the hull](changelog/v2.1.0/bounce-light-shade/dust.jpg)

![From the 55 m command height: a red-brick house's shaded front and the ground at its foot take a faint red](changelog/v2.1.0/bounce-light-shade/red55.jpg)

![The same, bounce light only (four times brighter)](changelog/v2.1.0/bounce-light-shade/red55-light.jpg)

![A house with its roof lifted: the shaded floor along its walls, and the walls, lit by the sunlit floor](changelog/v2.1.0/bounce-light-shade/room.jpg)

![The same, bounce light only (four times brighter): the sunlit floor itself stays as it was](changelog/v2.1.0/bounce-light-shade/room-light.jpg)

![Golden hour, from 30 m: the shaded side of a ruin lifts with light off its sunlit walls](changelog/v2.1.0/bounce-light-shade/golden.jpg)

![Golden hour, bounce light only (four times brighter)](changelog/v2.1.0/bounce-light-shade/golden-light.jpg)

![Night: a burning car's light thrown onto the wall and ground beside it](changelog/v2.1.0/bounce-light-shade/fire-night.jpg)

![The same, bounce light only (four times brighter)](changelog/v2.1.0/bounce-light-shade/fire-night-light.jpg)

[Watch: The same pan, the bounce light alone (brightened): it stays on what it lights as the view moves, with no shimmer or crawl.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/bounce-light-shade/golden-pan-light.webm))

[Watch: Golden hour, a squad crossing the field to clear a house at 60 frames a second, camera still, bounce light on.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/bounce-light-shade/squad.webm))

[Watch: The same, the bounce light alone (brightened): it moves with the men and holds steady on the ground and walls round them.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/bounce-light-shade/squad-light.webm))

[Watch: The bounce light alone (brightened) while the camera pans: it stays on what it lights, with no smears or trails.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/bounce-light-shade/pan.webm))

[Watch: Surface-history correction, before and after: the same close and command camera motion, seed and exposure. Subtle correction; no grading. Historical 5aac3f1 versus 959238e, before later renderer changes.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/bounce-light-shade/surface-history.webm))

</details>

#### Real camouflage on soldiers and nets

Uniforms are printed in proper camouflage patterns, and camouflage nets look like cut garnish on a cord mesh.

[Watch: Before (left) and after (right): native posed soldier fixture, matched camera distance and lighting. Compatibility on llvmpipe software; no combat or performance claim.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/camouflage/material-sweep.webm))

<details>
<summary>Explore this change</summary>

- **Uniforms:** hard-edged prints at their real size that run on round sleeves and helmets: woodland, leaf,
  three-colour desert, fleck dots, square-pixel digital, tiger stripe, rain dashes and multi-terrain.
- **The Coalition** wear a tonal slate camouflage, with matching helmet covers. **The Rebels** wear surplus from
  every army: jacket and trousers are often two different patterns, or plain.
- **Detailed riflemen and fighters** have their uniforms reprinted in their side's patterns, with their webbing in
  the colour of their chest rigs instead of black.
- **The Coalition's concrete bunker** is painted over in big green, brown and black blotches that run across its
  walls and roof, bleached on top and worn through low down. The base's buildings keep their own paint.
- **Camouflage nets** are cut into leaves on a diamond cord mesh, printed woodland for the Coalition and desert for
  the Rebels. The FOB's net now drapes over the block instead of floating flat above it.
- From the usual camera height, fine detail fades to the colour the pattern averages to, so nothing shimmers.

Digital camouflage now softens continuously as the camera pulls back. Distant patterns retain the brightness of their printed colours instead of darkening as their fine detail disappears.

![Rebel fighters before and after: surplus woodland, tiger stripe, fleck, rain, digital and desert, often mismatched](changelog/v2.1.0/camouflage/soldiers.jpg)

![The FOB's net pitched over the block, and a Rebel desert net, before and after](changelog/v2.1.0/camouflage/nets.jpg)

</details>

#### Country roads worn into the land

Gravel roads and supply tracks are worn into the ground itself instead of laid on it as a strip, with compacted wheel paths, loose stone and edges the meadow takes back stone by stone.

[Watch: Before 5656124 (left) and current f14770c (right), same track and command camera. Native world, simulation held; Low Compatibility on llvmpipe software.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/country-road-tracks/motion-comparison.webm))

<details>
<summary>Explore this change</summary>

- **Drawn by the ground itself**: gravel roads and supply tracks are part of the terrain now, lit and shaded like the meadow round them, so they sit in the land instead of on top of it.
- **Gravel roads**: traffic keeps to the middle of the road, pressing two smooth wheel paths into the fines; loose stone banks up between the wheels and out on the shoulders. The surface changes tone along the road where it was laid and patched, and potholes cluster in the wheel paths where drainage is worst.
- **Edges by height**: the grass comes back in tufts between the stones over a metre of spilled gravel and soil, then thickens into the meadow, instead of stopping at a line.
- **Supply tracks** are bare earth: their wheel ruts wander, widen and fade along the track, with a crown of grass between them in places and shoulders that roll off into the turf.
- **In the rain** water stands in the ruts and the potholes.
- **At the edge of town** the asphalt breaks up into the gravel in ragged bays, its crumbling rim packed with grit.
- **In the rain** streets go dark and glossy with standing water in the dips, the same across every junction.
- **Junctions** no longer show faint outlines or gutter lines where their paving meets the road.
- **Gutters** collect dead leaves against the kerb in some stretches.
- **Sidewalk joints** hold grit, and moss where they stay damp.
- **Car parks** are kerbed on their three open sides instead of a bare slab dropped on the grass.
- **Cracks in town asphalt** run along and across the streets, sealed with tar, instead of curly lines.

Wheel-rut lighting now follows the depressed surface: the sides shade into the rut, and the shoulders slope back into the meadow.

![A country road from afar and close up, the edge of town and a town street, from the same cameras before and after](changelog/v2.1.0/country-road-tracks/comparison.jpg)

[Watch: Current native material-lighting fixture: opposing grazing light with directional shadows disabled, fixed sky and exposure. Low Compatibility on llvmpipe; not combat or performance evidence.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/country-road-tracks/rut-lighting.webm))

[Watch: Current native road under opposing grazing light, with scene shadows retained. High Forward+ on Mesa llvmpipe software rendering; simulation held, not a performance measurement.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/country-road-tracks/forward-lighting.webm))

</details>

#### Crate stacks are real stores on pallets

The crates soldiers take cover behind are now stacked like real stores: framed shipping crates with braces, steel bands and stencilled lot numbers, and olive ammunition boxes with rope handles and hasps, each load on its pallet.

![A crate stack and a long stack, before and after](changelog/v2.1.0/crate-stacks/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Shipping crates** have their boards in a frame of battens, a diagonal brace across each long face, cleats over the lid and two steel bands round them. Their ends are stencilled with a lot number and the this-way-up arrows. Most are bare pine and about a third are painted olive drab.
- **Ammunition boxes** are olive boards with a lighter lid, hasps at the front, rope handles through cleats at the ends, and a yellow high-explosive band and lot number on the front.
- **Each load stands on a pallet**: a low crate with two boxes on it, three layers of boxes with the top layer laid across, or a tall crate. On a long stack, a box is sometimes left lying on top of the pile.
- The stacks give the same cover as before.

![No two stacks are loaded quite alike](changelog/v2.1.0/crate-stacks/loads.jpg)

</details>

#### The medic tent is a field hospital

The medic tent is a proper field hospital now: a frame tent with windows down its sides, its door open, red crosses on its roof, stretchers and medical stores outside. The Rebels' is older canvas, faded and patched.

![Both sides' medic tents, before and after](changelog/v2.1.0/field-hospital/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **A frame tent** with canvas walls under a pitched roof, its frame's arches showing through as seams. Clear windows run down both sides with their blinds rolled up.
- **The door** at one end is open, with the flap rolled up over it and boards laid for a step.
- **Red crosses** on white mark both slopes of the roof and the door, and a flag with the cross flies beside the tent.
- **Guy ropes** run out to pegs. By the door are stretchers on trestles and crates of medical stores, with oxygen cylinders at the far end.
- The Coalition's tent is new olive drab. The Rebels' is old khaki, faded and patched. It works as before.

</details>

#### Stone walls are built of field stone

The stone walls round gardens and along the fields are random rubble now: rounded field stones of every size, pointed with darker mortar and topped with stones set on edge, instead of even blocks under a smooth lid.

[Watch: Native field-wall fixture, close to distant under grazing light, the stones along its top throwing a ragged shadow. Compatibility renderer; not gameplay or a performance measurement.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/fieldstone-walls/fieldstone-sweep.webm))

<details>
<summary>Explore this change</summary>

- **Field stones** of every size, laid longer than tall, make up the stone walls round gardens and along the fields.
- **Each stone is rounded** and its own shade of grey or brown, with now and then a warmer one, and is pointed in darker mortar that wanders and thickens at the corners.
- **Along the top**, field stones of the same kind are set on edge across the wall, a tall one and a short one in turn, leaning a little and bedded in mortar, so the wall ends in a ragged line of stones rather than a smooth stone lid.
- They give the same cover as before.
- Fieldstone uses its own material pattern so it can coexist with the playground's poured rubber surface.

![Stone walls along a field, and a stone garden wall up close, before and after: field stones pointed in mortar, stones on edge along the top](changelog/v2.1.0/fieldstone-walls/comparison.jpg)

</details>

#### The FOB's command post is built of HESCO

The block at the middle of a FOB is now a command post walled in tall HESCO cells, with its way in behind a baffle of bags and a roof of sheets under a burst layer of bags.

![A FOB from the front and from the back, before and after](changelog/v2.1.0/fob-command-post/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The walls** are tall HESCO cells, four to a side. One cell is left out at the back as the way in.
- **A baffle of bags** stands outside the way in, so nothing fired at it goes straight through.
- **The roof** is corrugated sheets on timber bearers, under a burst layer of sandbags.
- The net, the mast, the sandbag walls and the stores are as before, and the FOB gives the same cover.

</details>

#### Each side's HQ is a compound, not three boxes

A side's HQ is a working compound: a wall facing the enemy, a yard under a camouflage net between two shipping containers, a sandbagged command post, and a guarded gate and vehicle park on the road side, facing your own lines.

[Watch: The current roadside entrance in the generated battlefield: both variants at command height and close, with matching camera motion.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/hq-compound/roadside-entry-motion.webm))

<details>
<summary>Explore this change</summary>

- **It faces the right way.** The wall and the command post's slits face the enemy. The gate, the vehicle park, the command post's door and the flag face your own lines and the road up from the rear, so the battle opens on its working side.
- **The front:** a HESCO wall runs across it and back along both sides. The Rebels' is sandbags with oil drums between them.
- **The yard** behind the wall lies under a camouflage net draped down onto it, with the map table and a board of maps, the radio desk, crated stores, rations and water.
- **Two shipping containers** frame the yard. One is the signals office, with a window, an air conditioner and aerials; the other is the stores. The Coalition's are olive, tan or grey. The Rebels' are rusty, faded ones off the docks.
- **The command post** behind them is precast concrete, sandbagged round its roof, with a mast and a satellite dish on top and its door at the back behind a sandbag blast wall.
- **Power and signals:** two generators with their fuel and cables, and a tall long-range aerial.
- **The gate** off the road has a barrier, a sandbagged guard booth and a stop board. Inside it are the vehicle park, a water trailer and a light tower.
- The HQ plays exactly as before. Only how it looks has changed.

![The Coalition's HQ before and after: from your own lines as the battle opens, closer from the same side, and from the enemy's side; then the Rebels' from their side](changelog/v2.1.0/hq-compound/comparison.jpg)

</details>

#### Infantry step through their turns

Soldiers finish their stride when they change direction. In close-up, a stationary rifleman lifts and replants one boot at a time as he turns.

[Watch: The same running reversal and standing turn at normal speed, followed by the squad crossing the village road.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/infantry-turns/movement.mp4))

#### Street lamps, lanterns, hydrants and signs built properly

Town street lamps are steel columns with an outreach arm and lantern, villages' hang off wooden poles, the square has cast lantern posts, and hydrants, stop signs, mailboxes and the electricity cabinet are built in their parts.

[Watch: Before and after the detail repair: STOP stays in front of the sign at an angle, and the lamp arm joins its head. Matched native component fixture, Forward+ software rendering; existing street-view stills above show context.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/kerbside/detail-motion.webm))

<details>
<summary>Explore this change</summary>

- **Town street lamps** are steel columns with a service door at the base and an arm sweeping out to a cast lantern, with a socket joining the two. **Village lamps** hang an enamelled shade from a bracket on a wooden pole.
- **The square's lanterns** are fluted cast posts, each with a ladder bar and a glazed lantern under its roof and finial.
- **Hydrants** have their bolted flange, bonnet, and outlet caps on chains.
- **Stop signs** keep their lettering in front of the face at oblique angles and read STOP in a white border. They stand off their posts on brackets, with bare galvanised backs.
- **Mailboxes** sit on their posts with the flag up or down, and **the electricity cabinet** has louvres, doors and a danger plate.

![A town's street lamp, a village's, the square's lantern, a hydrant, a stop sign, a mailbox and the electricity cabinet](changelog/v2.1.0/kerbside/pieces.jpg)

![By the square, before and after](changelog/v2.1.0/kerbside/comparison.jpg)

</details>

#### Mist in the hollows, smoke that drifts, light under the water

The air over the battlefield lies in layers now: ground mist in the low ground, a sunlit haze above, smoke plumes that drift off downwind, and weather that varies across the map. A net of sunlight plays over shallow beds and flickers on hulls and piers.

[Watch: Dawn approach, before and after the coastal mist correction: matching camera, seed, exposure and full High settings. Three seconds of actual Forward+ output with a static naval fixture and advancing camera and weather, at normal simulation speed; software Vulkan capture, not a performance measurement.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/dawn-approach.webm))

<details>
<summary>Explore this change</summary>

- **Ground mist** lies level in the valley, the hollows and along the water, a pale sheet at dawn with the hills
  rising out of it, and rises off wet ground after rain, torn into wisps by the wind. A **haze** lies higher
  up; the sun lights it, so clouds throw shafts of shadow through it.
- **Smoke that hangs**: a barrage or a burning building leaves a plume, dense where it rose, drawn out downwind,
  lit on top and grey underneath, breaking up and thinning away. Over a burning house or wreck the billows nearest the
  flames glow a dull orange, darkening to grey as they climb, and each shell burst flashes the smoke hanging round it.
- **Low sun**: at dawn, golden hour and dusk the air throws the sun's light forward, so it glows close around a low
  sun while looking across or away from it stays clear, and the air in the shadow of houses, woods and ridges stays dark.
- **The weather varies across the map**: rain comes over in heavier and lighter bands, and shells and vehicles raise
  dust from dry ground.
- **Dust behind a column**: vehicles on a dirt road or bare earth leave a pale bank of dust along their route that
  drifts off downwind and settles over half a minute or so. A paved street gives little, and grass, mud, water and rain
  give none.
- **Lights in the night air**: after dark a damp haze lies low over the field, so street lamps glow with soft halos,
  vehicles driving near you show their headlight beams, and flares, muzzle flashes and shell bursts bloom in it.
- **Rain far off**: under rain, distant showers hang as soft grey veils from the clouds, slanted by the wind, and
  drift across the valley, instead of the distance just turning to haze.
- It all eases off as you zoom out, so it never hides the fighting you're watching. It's scenery only: it doesn't
  change who can see whom.
- **Caustics**: a fine, even net of thin, sun-tinted lines of light, brightest where they meet, slowly re-forms
  across the sand and mud in the shallows, crisp in the first metre or so and softening deeper down (from Medium water quality, finer from High).
  From High it's also thrown back up onto hulls, piers and banks just above the water.
- The browser version gets a lighter version of the mist and smoke through its distance fog, and the simpler caustics.

### Weather drift at cell boundaries

The weather texture now shifts in the same frame as its sampling offset when the
air crosses a grid cell. Previously the old texture could stay in place until the
next row sweep finished, briefly moving the fog or smoke back by a whole cell.
The change keeps the existing densities, cloud lighting and caustic strengths.

### Clearer coastal sightlines

Open water no longer receives the same extra pooling weight as an enclosed
terrain hollow. The weather grid already makes the shore humid; stacking both
weights had turned dawn mist into an opaque band over nearby boats. The terrain-hollow
weighting, cloud lighting, caustic strength and exposure stay unchanged.

The matched clip is a software-Vulkan capture at 30 fixed simulation frames per
second. It demonstrates the in-game view, not hardware speed. Source revisions,
camera settings and renderer setup are recorded in `layered-air-and-caustics/weather-boundary-capture.json`.

The matched motion capture and its source revisions are recorded in `layered-air-and-caustics/dawn-approach-capture.json`.

![Off and on: pale dawn mist lying level in the valley, the hills rising out of it](changelog/v2.1.0/layered-air-and-caustics/mist-off-on.jpg)

![Off and on at dawn, looking toward the sun: the air glows close around the sun, with softer shadowed air below the ridges, while the town stays clear](changelog/v2.1.0/layered-air-and-caustics/shafts-off-on.jpg)

![Off and on: a burning house at dusk, the billows nearest its flames lit dull orange](changelog/v2.1.0/layered-air-and-caustics/glow-off-on.jpg)

![Off and on at night: the street lamps glow softly in the damp air over the town](changelog/v2.1.0/layered-air-and-caustics/night-off-on.jpg)

![Off and on under rain at the command view: far showers hang as soft grey veils below the clouds](changelog/v2.1.0/layered-air-and-caustics/rain-off-on.jpg)

![Off and on: the grey pall a barrage leaves, drifting off downwind](changelog/v2.1.0/layered-air-and-caustics/plume-off-on.jpg)

![Off and on: the net of sunlight on the sand under the shallows](changelog/v2.1.0/layered-air-and-caustics/net-off-on.jpg)

![Off and on: sunlight thrown up off the water onto the pier's shaded side](changelog/v2.1.0/layered-air-and-caustics/piles-off-on.jpg)

![The shallows at the usual command view: the net is an even shimmer, with no pattern repeating](changelog/v2.1.0/layered-air-and-caustics/caustics-command-view.jpg)

![Off and on at the usual command view: the mist stays light, so the battle stays clear](changelog/v2.1.0/layered-air-and-caustics/mist-command-view-off-on.jpg)

![The browser version's simpler caustics](changelog/v2.1.0/layered-air-and-caustics/browser-shallows.jpg)

[Watch: The same frozen dawn moment, mist off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/mist-flicker.webm))

[Watch: The same frozen dawn moment, the layered air off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/shafts-flicker.webm))

[Watch: A burning house at dusk, the fire's light in its smoke off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/glow-flicker.webm))

[Watch: Shells bursting at dusk flash the smoke hanging round them.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/burst-flash.webm))

[Watch: The same frozen night moment, the air off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/night-flicker.webm))

[Watch: A column on a dirt road: its dust hangs along the route, drifts off downwind and settles.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/convoy-dust.webm))

[Watch: The same column at night, side-on: each vehicle's pair of headlight beams in its dust and the damp air.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/headlights.webm))

[Watch: Under rain at the command view, the far showers off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/rain-flicker.webm))

[Watch: The same frozen moment after a barrage, plume off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/plume-flicker.webm))

[Watch: The shallows, caustics off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/net-flicker.webm))

[Watch: The pier's shaded side, light off the water off and on every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/piles-flicker.webm))

[Watch: The caustic net re-forming across the sand as the ripples run (Ultra water).](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/caustics.webm))

[Watch: A barrage's plume drifting off downwind and breaking up.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/barrage-drift.webm))

[Watch: Coastal mist and weather-cell boundary, before and after: the actual dawn shoreline with the same camera and exposure. The weather starts near a cell boundary; the battle is frozen while the weather advances. Forward+ diagnostic: 2048-pixel shadows, AA off.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/layered-air-and-caustics/weather-boundary.webm))

</details>

#### Mounted guns built like the real ones

Forty-odd passes over every vehicle's mounted guns: each army carries its real weapons, remote stations elevate whole with their sights and ammunition, armoured glass looks a hand thick, and guns get their real muzzles, sights, stocks and feeds.

![Before and now: the Humvee's turret glass, a hand thick; the Abrams loader's armoured gun shield; the Hunter's remote station, sight, box and chute riding the gun; the Panther's .50 and Mk 19 on one cradle; the Ifrit's Kord station; the T-55's DShK with its ring sight.](changelog/v2.1.0/mounted-guns-up-close/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Each army's own guns:**
  - NATO's remote stations carry the .50 and the Mk 19.
  - CSAT's carry the Kord and the AGS-17 with its finned barrel.
  - The DShK has its anti-aircraft ring sight.
  - The 7.62s are slim like the real M240, with a folded bipod. The PK has its skeleton stock.
  - The .50 is the real width, with proper spade grips.
- **Remote weapon stations** elevate as one: the gun, its sight head (thermal, camera and laser windows under an armoured door) and its ammunition box move together, and a chute of links arches into the gun's feed.
- **Armoured glass** looks a hand thick: dark green blocks set deep behind the steel, in the Humvee's turret, the Abrams loader's gun shield and the armed speedboat's after gun.
- **Muzzles** match the real guns: flash hiders on the ZU-23, KPVT and 40 mm Bofors, a plain muzzle on the Bradley-pattern 25 mm, and the Gepard-pattern velocity sensor on the twin 35 mm.
- **Gun mounts**:
  - Ammunition feeds from the side each gun really feeds from.
  - Tank roof guns sit at a loader's chest height, with their ammunition.
  - Cannon housings and coaxial guns rise with the gun instead of letting it poke through.
  - Boat guns stand on braced pedestals behind shields.
  - Aircraft fire through port plugs and rubber boots.
  - The Ghost Hawk's door guns swing out on arms, fed from inside the cabin.
- **The Panther's grenades** now leave its grenade launcher, not the machine gun beside it.

</details>

#### The concrete bunker is cast like a real pillbox

The Coalition's bunker looks like poured concrete now: chamfered corners, a thick roof slab with moss on it and a steel observation cupola, splayed embrasures at every slit, and its steel doors standing open at the back.

![The Coalition's bunker from the front, from the door side and from the command camera, before and after](changelog/v2.1.0/pillbox/before-after.jpg)

<details>
<summary>Explore this change</summary>

- **The walls** are one pour of weathered concrete with the marks of the plank formwork on them, their corners cut back. The old flat blue-grey boxes are gone.
- **The roof** is a slab half a metre thick with a chamfered edge, its top falling away to every side, moss grown in patches where the rain stands. On it are a steel observation cupola with vision slits, the escape hatch and a vent. The loose rows of sandbags are gone.
- **Every firing slit** sits in a concrete frame that splays out from it, with steel angle on its lips. The slits and the doorway look into a dark room, not lit concrete.
- **At the back** the steel doors stand open, folded against the wall, with step irons up to the roof and weeds at the foot.
- **A season in the line:** grime under the slab's edge and bullet strikes round the slits.
- The bunker gives the same protection as before. The Rebels' log dugout is unchanged.

</details>

#### Playgrounds surfaced in poured rubber

Playgrounds have a proper safety surface now: poured rubber crumb in red, green or blue, faded by the sun and worn by feet, instead of a flat grey slab.

![The same playground before and after](changelog/v2.1.0/playground-rubber/comparison.jpg)

<details>
<summary>Explore this change</summary>

- The surface is **rubber crumb**, flecked and faintly grained up close, in one of the colours councils buy it in.
- The sun **fades** it in broad patches, and feet **pack it darker** where they land.

</details>

#### Reflections in the shade lose the sky; soldiers take the light where they stand

Glossy hulls, glass and wet cobbles in alleys and under eaves no longer mirror a sky they can't see, and every soldier, not just the riflemen, takes the dim, tinted light of the room, alley or wood he's in instead of standing in open-sky light.

[Watch: Same rain pan with probes enabled in both: v2.0.2 renderer (66fcc404, same alley fixture backported) and #263 (f885d98). The sheltered car window reflects less sky and the crew takes the shade. Both already include #253: covered floors stay dry. Matching camera, sky, seed and High settings; normal-speed Forward+ software-Vulkan capture, without grading.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/probe-reflections-and-soldiers/alley-rain-pan.webm))

<details>
<summary>Explore this change</summary>

- **Reflections know what's overhead, now for real:** hulls under the eaves, windows across an alley and wet
  cobbles between houses stop mirroring the open sky. (The light probes' first try at this was painted over by the
  battlefield's reflections; it now works through Godot's own specular occlusion.)
- **Every soldier sits in the scene:** machine gunners, officers, medics and the rest (not only the riflemen),
  and the distant men too, take the dim, tinted light of the room, alley or wood they stand in, and the sun is cut
  for them indoors as it is for the walls round them.
- **A new test scene,** `--scenario=alley`: two houses across a narrow alley with a car parked in it.

The matched motion capture and its source revisions are recorded in `probe-reflections-and-soldiers/alley-rain-pan-capture.json`.
The v2.0.2 comparison already includes rain shelter (#253): floors under roofs stay dry in both builds. This pass corrects specular probe occlusion and soldier lighting, not indoor floor wetness.

![Rain, an alley between two houses with a car parked under the eaves, probes off over on. With them the car's roof and windscreen (close up, right) and the wet alley floor mirror the walls round them, not the bright sky: about a third darker on the car, a tenth on the open roofs.](changelog/v2.1.0/probe-reflections-and-soldiers/reflections.jpg)

![Three men, probes off over on: a gunner in a room takes its dim, warm light (about half as bright), a man in the narrow alley its shade and the brick's warmth (a fifth darker), and a man out in the sun is unchanged.](changelog/v2.1.0/probe-reflections-and-soldiers/soldiers.jpg)

![One wall of a house knocked down, before and after, the game and what the probes see. The probes are laid again on the frame it goes; with the roof still on, what comes in is the sun through the gap and its bounce, not the open sky.](changelog/v2.1.0/probe-reflections-and-soldiers/wall-down.jpg)

</details>

#### Round bales of straw and silage on the farms

The bright yellow cylinders by the farms are round bales now: straw with the spiral of the roll on its ends and net wrap round it, and some silage sealed in black or green film.

![A farm's bales by the barn, before and after](changelog/v2.1.0/round-bales/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Straw bales** are settled a little flat, the straw wound round the roll, with a faint net wrap and the spiral of the roll on their ends.
- **About a third are silage**, sealed in black, dark green or now and then white film, the ends puckered where the film was drawn tight.

![Silage in film, and stacks of straw bales](changelog/v2.1.0/round-bales/bales.jpg)

</details>

#### Kerbs that turn the corner

At every crossroads the kerb now sweeps round the corner on a curve, with the road filling the bend, instead of meeting it at a sharp right angle.

![The same crossroads before and after](changelog/v2.1.0/rounded-kerbs/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Corners** curve round on kerbstones laid in an arc, the sidewalk following them and the asphalt filling the bend.
- The corners still follow the lie of the land, and grass still keeps off them.
- The line along the middle of the road no longer shows a **thin dark stripe** at zebra crossings, which was plainest under street lights at night.

</details>

#### Shops fitted out inside

When your men go into a shop, it looks like one: shelving down the middle and along the walls stocked with goods (or picked half empty), a cooler of drinks, a greengrocer's crates, the counter with its till and scales.

![Two shops with the roof off, before and after](changelog/v2.1.0/shop-interiors/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Shelving** runs back from the door in rows, stocked with tins, packets and bottles; some shops have been picked half empty.
- **Along the walls**, where a house has its wardrobe and settee, shelving packed with goods, a cooler of drinks, or crates of fruit and vegetables under a chalked price board. The windows have a blind or nothing.
- **The counter** stands across the back with its till and scales, sacks and boxes of stock at its end.
- As with the houses' furniture, it's scenery: it doesn't block your men or give them cover.

- Shelving and the counter now face the actual entrance, including doors in an end wall. The entrance stays clear, and random solid cover crates no longer overlap the shop fittings.

</details>

#### Shop windows, and walls that show their years

Town shops have real display windows with their stock behind the glass, and house walls are dirty under the eaves and damp at the foot instead of clean, evenly coloured panels.

![Before (left) and after (right): a shop from the far kerb, a rendered house wall in the sun, and a parade of three shops](changelog/v2.1.0/shop-windows-and-weathered-walls/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Shops** have display windows across their fronts, under the fascia: a painted stall riser and pilasters, a slim
  frame with a transom light, and boxes, tins and jars set out behind the glass. Some panes are taped or shot out,
  and some shops are lit at night. The joinery and the fascia over it share one paint, in the bottle green, navy,
  oxblood, charcoal and teal that shopfronts are painted.
- **Walls** gather grime under the eaves, where the overhang keeps the rain off, and are damp just above the
  plinth. Here and there a dark run comes down from a gutter. This covers the storeys over the ground floor too.
- The joints between the panels a wall was built from no longer show as lines every few metres, so a rendered
  wall reads as one surface.
- House windows by day are old glass catching a little of the sky, not black holes.
- Men fight from a shop window as from any other, and its riser is cover for a man kneeling.

</details>

#### Smoke and dust cast shadows

A smoke screen now shades the ground, the soldiers and vehicles under it and the sunlit haze, on the side away from the sun. Dust clouds, burning houses, strike plumes and drifting palls do the same.

[Watch: Smoke screens rolling out and drifting downwind in the town square at golden hour: their shade grows and moves with them, soft and steady.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/smoke-shadows/golden-hour-drift.webm))

<details>
<summary>Explore this change</summary>

- **Smoke screens** shade what's under them and on their far side from the sun: the ground, the soldiers and vehicles
  in the smoke, the trees and houses beside it. The shade is as thick as the smoke drawn there: under the thick end
  of a full screen the ground loses about half its sunlight, under its thin tail much less.
- **The haze stops at the smoke**: in the sunlit air at dawn, golden hour and dusk, the light shafts stop at a smoke
  screen, leaving darker air on its far side.
- **Dust and fire smoke too**: a shell's dust cloud briefly shades the ground round the crater, a burning house or
  wreck throws a dark band downwind, a strike's pillar of black smoke and a barrage's drifting pall shade the ground
  beneath them, and a column's road dust leaves a faint strip. The higher the smoke, the further from it its shade
  falls, and the lower the sun, the longer.
- It shades only what's below the smoke: a hilltop or the air above it stays in the sun, and the smoke itself isn't
  darkened.
- It costs very little: about 0.03 ms a frame. Light only: who can see whom is unchanged. Not in the browser version.

- Zooming through the shadow map’s detail boundaries now changes its resolution gradually, avoiding a sudden brightness step in stationary shade.

![Golden hour, the same frozen frame with the shadow off and on, and the difference four times over (dark is shade): the screens in the town square shade the paving, the grass and the haze on their far side from the sun](changelog/v2.1.0/smoke-shadows/golden-hour-off-on-diff.jpg)

![Midday, the same: with the sun high the shade lies close under the smoke](changelog/v2.1.0/smoke-shadows/midday-off-on-diff.jpg)

![Golden hour from straight above, the screens left undrawn so the ground under them shows: the shade falls the same way as the statue's and the benches' own shadows](changelog/v2.1.0/smoke-shadows/golden-hour-top-down-diff.jpg)

[Watch: Renderer diagnostic, before and after: fixed scene and lighting while the zoom input crosses 70 m and 180 m. Map resolution now changes gradually. Inert fixture, not gameplay; no grading or amplified differences.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/smoke-shadows/zoom-threshold.webm))

</details>

#### Smoke screens drift downwind and rotor dust spreads low

Smoke screens billow from their source and thin downwind on high native effects settings. Helicopter downdraft spreads dust low across dry ground, and successive blasts have different silhouettes.

![Left is before, right is after. Each row uses the same camera and effect timing on both builds.](changelog/v2.1.0/smoke-variation/comparison.jpg)

#### Squads turn together on the move

When a long move changes direction, soldiers pick nearby places along the leader’s new route. They spend less time doubling back across the group.

[Watch: The same five soldiers change direction on the village road, shown at normal speed.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/squad-turns/crossing.mp4))

#### Supply dumps and FOBs stack the new crates

The town supply dumps and the FOBs' stores now use the same framed crates and olive ammunition boxes as the crate stacks.

![A town's supply dump and a FOB's stores, before and after](changelog/v2.1.0/stores-cargo/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **A town's supply dump** stacks two pallet loads: boxes of rounds on one, and a crate with boxes on it or a tall crate on the other, with the rest under the tarp on top.
- **A FOB's stores** by the door are a row of olive ammunition boxes three high, with the odd top box already taken.

</details>

#### A real fountain, bus shelters, planters, bins and town signs

The square's fountain has stone bowls and water, bus shelters are glazed steel with a bench and timetable, planters hold flowers round clipped box, litter bins are slatted, and each road into town has a proper yellow name board.

![The bus stop on the square, and a town's name board, before and after](changelog/v2.1.0/street-pieces/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The square's fountain** is a basin of dressed stone with a moulded lip, with water in it and in two bowls on a pedestal and stem, weed at their foot.
- **Bus shelters** have a steel frame, glazed back and ends (now and then a pane shot out), a curved roof, a slatted bench, a timetable case and the stop's flag.
- **Planters** on the square are concrete troughs of bedding flowers round a clipped box ball.
- **Litter bins** are slatted drums on posts.
- **Each road into town** has a yellow name board with the town's name and its district under it.

![The fountain, a bus shelter, planters, a litter bin and a name board](changelog/v2.1.0/street-pieces/pieces.jpg)

</details>

#### A war memorial and market stalls for the town square

The town square's statue is now a war memorial: a bronze soldier resting on his arms reversed on a granite pedestal, with plaques of names and poppy wreaths at its foot. The market's stalls stand under striped canopies over crates of produce.

![The town square, before and after](changelog/v2.1.0/town-square/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The war memorial** stands on three granite steps. Its pedestal carries a bronze plaque of names on each face, and on top a bronze soldier, larger than life, rests on his arms reversed: his rifle upside down before him, his hands folded on its butt, his head bowed under his helmet, in his greatcoat and pack. The bronze has gone green with weather.
- **Poppy wreaths** stand on the top step, leaning against the foot of the pedestal.
- **The park's memorial** is an obelisk with its capstone and a bronze laurel wreath, on the same steps.
- **Market stalls** have a timber frame under a pitched canopy of striped canvas, scalloped at the eaves, over a trestle of crates heaped with produce and a set of scales.

![The war memorial with the market's stalls, and the park's obelisk](changelog/v2.1.0/town-square/memorial.jpg)

</details>

#### Tanks break through village houses

Tracked armour breaks house walls as the hull reaches them. The roof comes down, leaving rubble and a passable floor. Bridge parapets stop the hull.

![After the same tank crosses the house, the roof used to remain over the missing walls. Now the opening and rubble show where the tank went through.](changelog/v2.1.0/tracked-building-contact/comparison.jpg)

#### Tunnel entrances dug like the real thing

A Rebel tunnel entrance is a shaft dug down and shored with timber, a ladder into it, sandbags round its mouth, a corrugated sheet propped over its back and the spoil heaped behind.

![A tunnel entrance, before and after](changelog/v2.1.0/tunnel-entrance/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The shaft** goes down dark, shored round its mouth with timber frames and boards, with a ladder into it.
- **Sandbags** ring the mouth, with a gap where men climb in.
- **A sheet of corrugated iron** is propped over the back on two poles, against eyes overhead, and the spoil is heaped behind.

</details>

#### Utility poles carry their fittings

The poles along the roads now have braced crossarms, steps, number and danger plates and an earth wire. The ones carrying a transformer show its finned tank, its platform, fuses and the cable down to the ground.

[Watch: Seed 3, main versus this branch: the standalone farm transformer has no pole-to-pole line connection; the last section shows a separate real connected roadside span. Matched camera motion, with an identical detail crop for the span. Low settings, native Forward+ software rendering; simulation held.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/utility-poles/utility-motion.webm))

<details>
<summary>Explore this change</summary>

- **The pole** is creosoted timber, darker where it stands in the ground, with a weather cap on top. Two steel braces hold up its crossarm.
- **Steps** are staggered up the pole, starting out of a child's reach. The pole's number and a yellow danger plate are at eye height, and a thin earth wire is stapled flat down one side.
- **Transformers** have cooling fins on the tank, a platform of steel channels under it, bushings on top and a fuse for each on the crossarm. Their cable is clipped flat down the pole into the ground.
- The wires still hang from the same insulators.

![A stretch of overhead line, before and after](changelog/v2.1.0/utility-poles/comparison.jpg)

![A pole carrying the street's transformer](changelog/v2.1.0/utility-poles/transformer.jpg)

</details>

#### Gun boots, no crew foliage and steel that stops shining

Tank guns wear canvas boots; crews no longer heap cut branches and camouflage nets on their vehicles; helicopter fairings sit down on the hull; the Merkava gets its arrowhead turret; dark steel and ID panels stop shining; truck cabs get rounded roofs; boats get moulded motors and rust that fades.

![Matched studio views: before on the left, after on the right. The Ghost Hawk, the Gryphon, the Slammer, a Hunter's weapon station, the Angara, a Varsuk and a Leopard 2 without their crews' branches and nets, a Zamak, a HEMTT's tyre, a RHIB and the gun trawler.](changelog/v2.1.0/vehicle-boots-branches-and-cars/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Tank guns wear a pleated canvas boot where they leave the turret. On the Abrams and the T-55 it rises and
  falls with the gun.
- Crews no longer dress their vehicles in cut branches or throw camouflage nets over the load: a vehicle
  carries the kit it's issued. Nets that stow rolled and strapped on the roof stay.
- Helicopter engine fairings sit down on the fuselage instead of hovering over it, and the Mohawk's and Ghost
  Hawk's cowlings are rounded. The Taru's pod roof has panels and vents.
- Jets carry a small exhaust glow instead of a big orange lamp. Their canopies sit in frames, and ailerons and
  flaps stand out from the wing. Drone wings show their panels.
- The Slammer's turret has the Merkava's arrowhead nose. The Rhino's turret sides carry bolted armour.
- Weapon stations, armour bolts, rails and machine guns no longer show bright metal from above. Dark steel
  reads as steel, and the blue ID panels are matte.
- More hulls carry spare track links, and tactical numbers are bigger.
- Road wheels have rounded rubber, and truck tyres carry their maker's lettering. Truck cab roofs are rounded,
  with rain gutters.
- The water scooter and outboard motors are moulded rather than faceted. Speedboats carry hull numbers. Rust
  and soot on the ships fade into the paint.

</details>

#### Canvas over loads, dark buckles and perforated engine decks

Tarps over loads look like canvas pulled over boxes, kit no longer carries pale buckle tags, NATO tanks' engine decks are finely perforated plates, covered trucks are shaded inside, and the M35's wheels are painted.

![Matched studio views: before on the left, after on the right. The Slammer and Panther from above, the HEMTT's ammunition and load, the Tempest's ammunition, a Zamak's loose load, the Slammer's bustle, the Prowler's seats, the HEMTT's and Zamak's tails and the M35.](changelog/v2.1.0/vehicle-canvas-buckles-and-decks/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Tarps over truck loads look like canvas pulled over the boxes: they dip between them, belly at the sides and
  hang loose at the hem, with straps you can see. A tarp over a loose load drapes soft over it.
- Bags, rucksacks, bedrolls and buggy harnesses have dark plastic buckles, so stowed kit no longer shows a pale
  tag on every lid.
- Sandbags are pressed flat and matt, and white sacks are grey with the earth they were filled with. Bedrolls on
  tank bustles are dull tan nylon instead of terracotta.
- The engine-deck covers on NATO tanks are punched all over with small holes, instead of two rows of large dots.
- The floor under a truck's tilt is in shade, the HEMTT and Tempest vary their roof recognition panels by body,
  and the M35's wheels are painted with the truck.
- Spare wheels cost fewer vertices: the face nobody sees is built plainly.

</details>

#### Pilots in their cockpits, bellows on the guns and cabs you can see into

Jets and the Kajman show their pilots under clear canopies; aircraft carry red and green position lights and red beacons; gun boots are strapped bellows; military wheels are pierced steel; bolts stop glinting and soot fades into the paint; truck cabs have interiors, frames and stacks.

![Matched studio views: before on the left, after on the right. The Buzzard, the F-16, the Kajman, a Little Bird's rocket pod, the T-55's and Leopard 2's guns, the Marshall's wheels, the Leopard 2's and Centauro UP's slat cages, a BTR's roof, a HEMTT's load, the M35 and the HEMTT's cab.](changelog/v2.1.0/vehicle-cockpits-bellows-and-cabs/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Jets and the Kajman have clear, smoked canopies with the cockpit inside: the seat and its headrest, the
  pilot's helmet and shoulders, the coaming and, in a fighter, the head-up display.
- Aircraft carry bright red and green position lights at their wingtips and red anti-collision beacons that
  you can pick out from above. Each jet carries its own number, rocket pods are loaded, jet nozzles are bare
  heat-tinted metal, and helicopter windscreens have wipers.
- Tank guns grow out of a pleated canvas bellows, strapped at the turret, its canvas faded differently from
  crew to crew. The muzzle end is bare, blast-burnt steel, the thermal sleeve shows its clamped joints and
  staggered seams, and the fume extractor its weld.
- Military truck and carrier wheels are pierced steel. Tracks show their bolt heads and pin ends and rest on
  their return rollers, sagging between them; some crews have mended a track with a run of new links, and now
  and then a road wheel is a replacement in another colour.
- Bolt heads and hatch hinges no longer glint from the battle camera, sights and vision blocks are coated
  glass, and autocannon muzzles are burnt black.
- Exhaust soot fades into the camouflage on more hulls. Slat cages are painted whole, frames and all, built in
  bolted panels and set closer; some armour modules are depot replacements in plain paint, and walkways read
  as gritty paint.
- The M35 and the FIA truck have cabs you can see into, ladder frames under them and, on the M35, an exhaust
  stack. The HEMTT's rolled cab roof shows, battery boxes are lidded bins, tarps are lashed down and drums
  come in mixed paint.
- Cars have moulded mirrors, and now and then a parked hatchback wears a bonnet from another car.

</details>

#### Helicopter crews behind glass, wheel arches and tarps over boxes

Helicopters show their crews through clear cockpits and a faint rotor disc in flight; 8x8s turn their wheels in proper arches; roofs and cabs carry crew kit and rolled tarps; tarps take the shape of the boxes under them; car panels are seamless; and the vehicles cost fewer vertices than before.

![Matched studio views: before on the left, after on the right. The Little Bird, Ghost Hawk and Huron cockpits, a Buzzard from above, the Marshall and BTR wheel arches, a Leopard 2 and a Strider from above, a Leopard 2's slat cages, an SUV, a tractor, a technical, a HEMTT from above, a Prowler from above, a HEMTT's load, a RHIB, the Xi'an, a Marshall from above, a Prowler's seats, a pickup, a Bobcat and a Kamysh from above, a T-55, a Ghost Hawk in flight, a Tempest's load, an SUV, a Namer from above, a HEMTT's cab and a quad bike.](changelog/v2.1.0/vehicle-crews-arches-and-tarps/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Every helicopter shows its crew through clear cockpit glass, in helicopter seats with an instrument panel
  across the cockpit, and the Xi'an's stepped cockpits show their two crew. In flight a faint dark rotor disc
  shows the blades turning, in both renderers.
- Aircraft carry their side's colour as a band across each wingtip, clear of the national roundel or star.
- Wheeled carriers (the BTR, Marshall, Centauro, Gorgon and Marid) turn their wheels in proper wheel arches
  instead of hanging them under a flat side.
- Tank turrets, carrier roofs and truck cabs carry their crews' kit: bundles, rolled tarps, ammunition cans and
  tow cables, different from vehicle to vehicle. Engine decks have fine louvres, perforated covers or mesh by
  army, and slat cages are dense flat bar.
- Tarps over loads take the shape of the boxes under them and are tied down to the bed, crates carry lettering
  instead of a painted bar, and truck tilts show their bows and panels from the battle camera.
- Car and carrier body panels are smooth pressed sheets with no seam lines, their arch trims are moulded, and
  tyres are black rubber. Clear cab glass is faintly tinted, sun shades fold properly, and buggy seats have
  harness belts.
- The SUV stands tall with dark cladding and wraparound lights, the MB 4WD wears a hardtop or a top that suits
  its paint, the quad bike and kart are moulded, and the ambulance has blinds behind its rear windows.
- Cockpits, cab interiors and many fittings cost fewer vertices: the roster is lighter than before these
  changes.

</details>

#### Canvas that drapes, kit that bulges, seats and covers

Truck tilts drape over their hoops with laced hems and rolled curtains; bags, rucksacks and bedrolls look packed and strapped; webbing, nylon, vinyl and rope each look their own; cockpits and cabs have real seats; helicopter doors open on troop seats; recognition panels, spare-wheel covers and fixes.

![Matched studio views: before on the left, after on the right. A HEMTT from above and its side, a Zamak, an M35, a HEMTT's load, a Warrior's bedrolls, an M-ATV's kit, a technical, a quad bike, a Ghost Hawk's rotor head, a motorboat, the submersible, a Tempest, a Ghost Hawk's cabin door, an F-16's cockpit, an M-ATV's roof, an MB 4WD, a hatchback and an SUV.](changelog/v2.1.0/vehicle-fabrics-seats-and-covers/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Truck tilts are one canvas cover pulled over the hoops instead of rigid panels: it sags between the bows, is
  laced to the bed along its hem, and is sun-faded on the roof. Some crews roll a side curtain up over the
  benches, some have a patched panel, and the rear flaps are rolled or laced shut. Tarps over loads take the
  shape of the boxes under them.
- Bags bulge and show their seams; rucksacks have lids and front straps, duffels are gathered by a drawstring,
  and a crew's kit mixes cotton, nylon and rubberised bags. Bedrolls are pinched by their straps and show the
  wound roll at their ends.
- Webbing straps, nylon kit, vinyl and PVC, and rope each look their own. Ratchet straps wrap the crates they
  hold down, civilian loads are roped with a trucker's hitch, and gun boots are rubberised cloth tied with
  webbing.
- Jet cockpits have an ejection seat with its cushion and harness, a pilot with an oxygen mask, and side
  consoles. Truck cabs have vinyl seats, a steering wheel and a gear lever; cars have their dash and seats
  where they belong and a back seat, in seat cloth that varies from car to car.
- Helicopter cabin doors slide open on troop seats in the Ghost Hawk, Mohawk and Orca, and the Huron's crew
  door shows its red bench; now and then a door is shut.
- Some NATO and independent vehicles carry a fluorescent orange or pink air-recognition panel on the roof.
  Off-roaders wear vinyl spare-wheel covers, and some parked cars have bed covers, sun shades or a tarp-roped
  load.
- Car trim is plastic instead of wet paint, technicals and rebel trucks are sun-baked and worn, and car bonnets
  and roofs catch the sun as a soft glint instead of a white stripe. The SUV stands like an SUV, and steps that
  floated under doors are hung on brackets.
- Outboard motors are moulded, the trawler's nets stay inside the boat, the submersible's duct is smooth, life
  jackets lie in the motorboat, rotor heads no longer glint white, and the patrol ship's roofs read as deck.

</details>

#### Bolted plate, painted team marks and cabs you can see into

Some rebel pickups bolt on plate; team marks are painted chevrons and bands; tyres stay rubber; armoured glass is dark and thick; tilts open on their benches; rotors shimmer; vans, tractors and the Blackfoot show their crews; boats fly slack flags under biminis.

![Matched studio views: before on the left, after on the right. A technical, a motorboat, a patrol ship's stern, a BTR and the Varsuk's glacis, a Marid and a Buzzard from above, a HEMTT, a Tempest, a HEMTT's ammunition, a Mohawk, the Blackfoot, a van, a tractor, a technical, the Slammer's deck, an Ifrit, the T-55's gun, an M-ATV, a Kamysh and a RHIB.](changelog/v2.1.0/vehicle-sandbags-marks-and-glass/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Some rebel technicals and armed pickups bolt steel plate over their doors and bed walls, spares and jerrycans
  are roped on, and the Zamak's load carries tied grain sacks.
- Team marks are painted on in a pale service blue or brick, a chevron on one side's vehicles and a band on the
  other's, and gather dust with the hull instead of reading as dark holes. Wing marks are painted on the wing.
- Tyres stay dusty rubber in a dusty battle instead of taking the hull's colour. Recognition panels are duller
  and much rarer. Armoured windows, vision blocks and sights are
  thick dark glass instead of sky-blue tiles.
- The backs of tilted trucks are open on their benches, the Tempest's back flap is canvas, tilts are a canvas
  colour of their own with bows you can see from above, and loads of crates vary in their boxes and stencils.
- Helicopter rotors show as a soft shimmer that doesn't hide the airframe, round fuselages are smooth, drone
  propellers are shaped, and the Blackfoot's crew show through its canopy.
- Vans and tractors have clear cab glass with seats, dash and wheel inside. Technicals' camouflage is brushed
  on, running boards are black plastic, and the kart, quad bike, hatchback and SUV look more like the real
  things.
- Ships and boats fly slack cloth ensigns; the motorboat has a bimini, the inflatables Hypalon tubes and vinyl
  seats, and lines, life rings and liferafts are fitted properly.
- Roof hatches no longer carry a painted cross, engine decks read as louvres instead of stripes, gun boots are
  pleated canvas, the Ifrit has framed armoured glass, hinges and bins, the BTR's
  engine deck has its intakes and hatch, and the T-100's glacis carries a V of reactive armour. Exhausts are
  louvred outlets, side skirts are painted, logs are banded logs, and some crews have lost a fuel drum.

</details>

#### The factory looks like a working vehicle shed

The factory has a brick dado under its sheeting, glazing high along its sides and back, gutters and downpipes, bollards either side of the shutter, a personnel door with a canopy, and gas bottles and drums against its walls. Its chimney is now a guyed steel boiler stack.

![The factory from the front and from the back, before and after](changelog/v2.1.0/vehicle-works/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The walls** have a brick dado to knee height under a concrete coping. The sheeting above it has corner flashings.
- **Glazing** runs in a band high along the sides and back to light the shop floor.
- **Rainwater** runs off the roof into gutters along the side eaves and down a downpipe at each corner.
- **At the front**, hazard-yellow bollards guard the roller shutter's jambs. Beside it is a personnel door with a sheeted canopy.
- **Gas bottles** for the welders are chained to the back wall, and drums stand down one side.
- **The chimney** was a brick mill stack standing on the sheet roof, straight through one of the roof lights. It is now the boiler's steel stack: it rises beside the roof lights from a kerb, guyed to the roof and under a rain cap. Its top is black with soot, and rust runs from its joints.
- **On the roof**, the extract cowls stand on the slopes instead of lying on them. The pipes along the side come out of the wall and go back into it.

![The chimney before and after: the brick stack that stood through a roof light, and the steel boiler stack on the roof](changelog/v2.1.0/vehicle-works/chimney.jpg)

</details>

#### Cook-off turrets and replayable wrecks

Cook-offs throw turrets clear of the hull and settle them on the ground; wrecks restore correctly when you rewind or reopen a recorded battle.

[Watch: Main, then the new cook-off close up and at gameplay distance: the turret lifts, tumbles and settles beside the hull. Actual destruction at normal speed (Compatibility); replay reliability is tested separately.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/vehicle-wreck-cookoffs/cookoff-motion.webm))

<details>
<summary>Explore this change</summary>

- **Burnt out, end to end:** every wreck, from tanks and APCs to trucks, technicals and helicopters, burns out from
  where the fire took hold. Over the best part of a minute the burn creeps across the hull, gun barrel and all,
  leaving charred black steel, the paint burnt to a pale grey film where it was hottest, rust running down the sides,
  soot streaks and ash on the tops, with a few islands of blistered paint.
- **Embers:** while it burns, embers glow in the seams around the heart of the fire.
- **Brewed up:** when a tank or IFV's ammunition goes up (more likely the harder it was hit), the turret is blown
  clean off. It lies a few metres away, upside down, on its side or dug in, its gun bent, and there's a black hole
  where it sat.
- **What burns away:** tyres burn off and wheeled vehicles sit down on their rims, canvas covers are gone, the grass
  is burnt to black stubble and the ground blackened a few metres out all round the wreck (the grass in the heart of
  a shell hole's scorch is black now too), and torn-off pieces lie round it.
- **Crashed helicopters:** the blades shatter as they hit the ground: stubs at the hub, others snapped and bent into
  the dirt, some flung clear, and the tail rotor is usually gone. A helicopter that spun in lies rolled onto its side
  with its nose dug in; one that autorotated to a heavy landing sits slumped on its belly.

The original battle tank and old tank now participate in cannon-ammunition cook-offs too. Cook-offs now lift the turret through a short arc before a low rebound and settling beside the hull. Turrets land on the dirt instead of hovering above it. Radio whips snap in the blast rather than propping up an upside-down turret. The pose follows recorded battle time, so seeking or reopening a battle restores the same stage of the motion. Wreck paint and detached-turret properties are explicitly accepted and checked by the replay reader.

The comparison sheets above are retained from the original follow-up on `0f8520d3`, against the older `1c6e13a7` baseline. They show settled appearance, not this new motion or replay compatibility. The video shows the new motion against current main at a matched close camera, followed by the new behavior at gameplay distance. It uses the Compatibility renderer; it does not establish replay compatibility or hardware performance.

![The same tank, technical and helicopter, two minutes after they were knocked out, before (top) and after (bottom): the tank's ammunition went up and blew its turret off.](changelog/v2.1.0/vehicle-wreck-cookoffs/burnt-out.jpg)

![The same two shoot-downs before (top) and after (bottom): a spin-in and a heavy landing, close up and from the commander's camera.](changelog/v2.1.0/vehicle-wreck-cookoffs/helicopter-crash.jpg)

</details>

#### Debris and broken glass round damaged houses

A ruined or shelled house now has debris at the foot of its walls (brick, render, roof tiles, splintered timber, glass), and broken glass lies under shot-out windows.

![A ruined house before and after](changelog/v2.1.0/war-debris/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Debris** spills from the walls of a house that's a ruin, or that has just been shelled, set on fire or lost a wall: lumps of brick and render, flakes of plaster, shards of roof tile, a splintered beam, glass. It's thickest by the wall and thins out over a metre and a half.
- **Broken glass** lies on the ground under most windows whose panes have been shot out.
- It all lies flat: men walk over it and it gives no cover.

</details>

#### Water that mirrors the battlefield, and rivers that flow

Rivers, ponds and the sea now reflect the banks, trees, bridges and boats around them, and rivers visibly run downstream round their bends.

[Watch: Matched shoreline pan before and after the hit-validation fix. Compatibility, High water, reduced shadows and AA off; software capture, not a GPU benchmark.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/water-reflections-and-currents/shore-pan-comparison.webm))

<details>
<summary>Explore this change</summary>

- **Reflections:** on High and Ultra water quality, whatever stands above the water shows in it: the banks and
  trees along a river, a bridge over it, landing craft on the beach, most of all when you look low across it.
  Where there's nothing to mirror, the sky shows as before.
- **Rivers flow:** the ripples run down the river and follow its bends, quick in mid-stream and slack under the
  banks, with long lanes of glassy water and strings of bubbles drifting down the current. Ponds lie still
  instead of drifting one way.
- **The sea:** the sun shines green through the thin tops of the waves when it's behind them, the wind's chop
  runs downwind, and the far sea mirrors the sky evenly instead of breaking into dark blotches.
- Medium keeps the flowing rivers and their lanes without the reflections; on Low the ripples still follow
  the current.

Reflections now require a front-to-back depth crossing and fade out when the refined hit is too far behind the visible surface. This guards against foreground silhouettes being accepted as reflected surfaces while the camera moves. Off-screen rays continue to use the sky fallback.

The stills show the original reflection pass, before this hit-validation follow-up. The matched clip compares 92e3102 with 1778b864 in the real naval scenario (seed 3): a low camera pans across the shore as boats move and the dock leaves the screen. The visible difference is subtle in this scene. Compatibility rendering completed without resource or shader errors; this does not establish Forward+ quality, horizon stability, or GPU cost. An uncontended same-scene hardware GPU comparison remains pending.

The higher-camera river clip shows the current build only. The channel stays darker than the banks, but the flow lanes are faint at this viewing height; stronger claims about normal-play readability need further review.

![A river now: the current's lanes run down the stream, the channel goes dark and the bridge shows in the water](changelog/v2.1.0/water-reflections-and-currents/river-after.jpg)

![The same river before](changelog/v2.1.0/water-reflections-and-currents/river-before.jpg)

![Landing craft on the beach mirrored in the sea, and the far sea reflecting the sky evenly](changelog/v2.1.0/water-reflections-and-currents/beach-after.jpg)

![The same beach before](changelog/v2.1.0/water-reflections-and-currents/beach-before.jpg)

[Watch: Current build, higher river camera. Compatibility with the same reduced shadow and AA settings; channel depth is visible, but flow lanes are faint at this height.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/water-reflections-and-currents/river-pan-compatibility.webm))

</details>

#### The town's water tower is built properly

The water tower over the town has braced legs on concrete piers, a catwalk and railing round its tank, riveted bands with rust weeping from the seams, a cone roof and a ladder up in its safety cage.

![The town's water tower, before and after](changelog/v2.1.0/water-tower/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The legs** are round columns splayed out to concrete piers, with two tiers of struts and crossed tension rods between them.
- **A catwalk** with a railing runs round the tank's foot.
- **The tank's plates** are in riveted bands, with rust weeping from the top seam, under a cone roof with a hatch, a vent and a finial.
- **A ladder** climbs a leg in its safety cage to the catwalk, and another goes up the tank to the roof.

![The water tower up close](changelog/v2.1.0/water-tower/tower.jpg)

</details>

#### Weathered roofs, old brick and coursed stone in the towns

Town roofs come in weathered clay, concrete tile and slate instead of one bright terracotta, brick houses are old red-brown rather than orange, and stone houses are built of coursed rubble in pale lime mortar.

[Watch: Before (left) and after (right): native town close and command views with simulation held, then a stone-component grazing-light fixture. Forward+ on llvmpipe software; no performance claim.](https://web-production-5a4c1.up.railway.app/changelog/#v2.1.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.1.0/weathered-town-materials/material-review.webm))

<details>
<summary>Explore this change</summary>

- **Roofs:** each tiled roof is one of five weathered clays and concrete tiles or three slates and grey tiles, so a
  street reads as houses built at different times. Barn roofs are dull galvanised or rusted sheet, not near white, over boards in an old oxblood, grey or green.
- **Brick** is the red-brown of old brick, with the photograph's own dark and pale bricks showing through.
- **Stone** houses are coursed rubble: courses of different heights, stones of their own lengths and shades, set
  in pale lime mortar, warm buff and honey rather than grey.
- Moss and lichen on the tiles grow in uneven patches instead of four-pointed stars.
- **Paint:** rendered houses come in nine old colours (cream, ochre, warm white, beige, faded pink, grey, off-white,
  sage and pale yellow) instead of three near-identical beiges, and brick and stone houses in three shades each.
- **Flat roofs** are covered house to house in black or green-grey felt, bare concrete or old asphalt, instead of
  all being the same pale grey.

Stone pointing is narrower, with shallow recessed joints and a matte lime finish. Fine stone grain and mortar soften at a distance to keep the walls steady as the command camera moves.

![Before (left) and after (right): the town from the battle camera, a brick bungalow from the street, and four house plans](changelog/v2.1.0/weathered-town-materials/comparison.jpg)

</details>

### Fixed

#### Houses get cleared to the end

Men who storm a building now call it clear once they've looked round, a clearing cut short is tried again (through a blown-out wall if the doors are gone), and a man pressed into a corner by a wall no longer freezes there.

<details>
<summary>Explore this change</summary>

- **The call:** whoever goes in calls "Clear!" if nobody's left on his feet inside, whether he went in after a man
  seen in there or just to check it. An enemy he can see out of a window, running off across the field, no longer
  stops him.
- **Clearing again:** if the pair sent to clear a building never gets in (the point man hit at the door, or called
  away to drag in a wounded mate), the squad doesn't leave it unchecked for ten minutes: another pair goes, or if
  its men are inside by then, one of them looks round and calls it.
- **Through the gap:** a stretch of wall blown down to rubble is a way in as good as a door. A house whose doors
  were both blown out in the fight used to be left uncleared.
- **Stuck by a wall:** a soldier thrown into the corner of a wall by a blast, or standing tight against one at a
  window, could be sent the long way round from the far side of it and stand frozen trying to take the first step.
  He now sets off on his own side. In one of twelve test battles for the parish church, a fighter stood frozen in
  the chancel arch to the end.

</details>

#### No stray glow in the middle of the map on OpenGL

On computers that draw the game with OpenGL, a small white shape no longer glows on the ground in the middle of the map.

![Current-build check at the map centre, with fires nearby. Stock Godot 4.7.2 Compatibility, Medium, software OpenGL, revision 217199e. The stray glow did not reproduce in the matching pre-fix capture on this renderer; this is not a before/after demonstration.](changelog/v2.1.0/opengl-stray-glow/compatibility-origin.jpg)

<details>
<summary>Explore this change</summary>

- Muzzle flashes, tracers, smoke and flying debris waiting to be used could draw from leftover graphics memory as a
  bright shape at the centre of the map. They now start out empty, as they always did with Vulkan and Direct3D.

**Visual check:** the current build renders the map centre without the stray white shape in this capture. The memory-dependent fault did not appear in the matching pre-fix run on this cloud renderer, so the affected hardware still needs a before/after check.

For context, the [released impact close-up](https://github.com/Dynasty9/Frontline/blob/217199eff3950b2873a27cac00c17d216f001755/changelog/v1.0.13/realistic-armament-effects/impacts-close.webm?raw=true) shows the intended dust, debris and sparks when rounds hit dirt, stone and metal. This is historical Forward+ footage from v1.0.13, not evidence of the OpenGL glow correction.

</details>

#### Supply-dump fences have room for their supports

The bench beside the town's supply dump sits farther from the temporary fence, leaving room for its diagonal supports and concrete feet.

<details>
<summary>Explore this change</summary>

The other square benches keep their positions. Mission squares without a town
supply dump are unchanged.

</details>

#### Trenches dig in properly for joined players

In multiplayer, a trench being dug or shelled no longer stalls the battlefield for players who joined someone else's battle. Its depth, cover and fighting positions now keep up with the host's.

<details>
<summary>Explore this change</summary>

- While a trench was being dug or shelled, players who had joined a battle could see units and vehicles
  hitch: each update that changed the trench's depth stopped part-way through.
- The trench itself now deepens, fills in under shellfire and offers its cover for them as it does for the host.

</details>

#### Quieter markings, glass that reads as glass, and vehicle fixes

Side markings are faded tactical paint instead of glowing blue, truck cabs drop their orange panels, canopies, armoured glass and vision blocks read as glass, rotor discs show again, and a review of every vehicle against the morning's fixed what had come out worse.

![Matched studio views at seed 3, before this change on the left and after on the right: a pickup, an MB 4WD and an SUV, an Ifrit, a Gryphon and a Sochor from above, a HEMTT cab, an M35, a HEMTT ammunition truck, a T-55, a Centauro's roof, a drone, a Little Bird, the Xi'an and Mohawk noses, a Hunter, an Orca's door, a technical, a Zamak's grille, a Scorcher's roof, a tractor and a Panther's bags.](changelog/v2.1.0/vehicle-markings-glass-and-fixes/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Each side's markings (roof and hull chevrons, wingtip bands) are a faded, matt tactical paint near the hull's
  own shade: still blue or red, no longer the brightest thing on the vehicle. The Little Bird's and Buzzard's are
  painted on the skin instead of standing off it.
- Truck cabs no longer carry an orange or pink recognition panel, and the panels other vehicles carry are folded
  and faded.
- Canopies show the sky on their glass while still showing the crew, armoured windscreens and vision blocks read
  as dark glass instead of black holes, and helicopter and drone rotor discs show again from above.
- The pickup's tonneau is dark matt vinyl, the MB 4WD's soft top is dark vinyl again, the SUV's windscreen
  shows its dash, the tractor's cab doors are glazed, and the MB 4WD's bonnet and the van's roof lose their
  hot white spots.
- Truck beds under their tilts are in shade, sun-faded tilt widths stay khaki, the HEMTT's ammunition load is
  stacked boxes again, and the technical's door plate is steel, not a hole.
- Fixes: the T-55's drum brackets no longer hang in the air without their drum, cable coils lie flat and dark,
  the Zamak's grille has its bold slats back, the Scorcher's roof kit sits in rails, the Panther's bags are
  strapped, and the Tempest's crane no longer sinks into its load.

</details>

## v2.0.2: Rooms and narrow spaces take their skylight from the world round them

*18 November 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.0.2)

### New

#### Rooms and narrow spaces take their skylight from the world round them

Light probes work out how much sky every room, wall foot, wood and street can see. Rooms stay dim indoors with their roof lifted, wet floors under a roof stop mirroring the sky, woods sit in a green shade, fires glow on the ground round them, and open ground looks as before.

[Watch: The same frame with the probes switched off and on every second: the room goes indoors, its shade lifted by warm bounce.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.2/light-probes/room-flicker.webm))

<details>
<summary>Explore this change</summary>

- **Shade from the sky:** the foot of walls and the ground between houses see less of the sky than open ground,
  so they take less skylight and less of the cool fill light. Open fields and roof tops look as before.
- **Bounced light:** a sunlit patch on a floor or wall throws warm light into the shade round it, so a room's
  dark corners are dim, not black.
- **Reflections know what's overhead:** wet floors indoors, under eaves and in trenches no longer mirror the bright
  sky they can't see; they reflect the room round them instead.
- **Woods:** under the trees the ground, the grass and ferns on it and the soldiers sit in a dimmer, green-tinted shade.
- **Fires and street lamps** throw a little warm light on the walls and ground round them, past where their own
  light reaches, but not through walls. In the browser, which has no fire lights, this is the glow fires give.
- **No light through walls:** the floor along a wall indoors and the top of a wall no longer pick up light from
  the other side.
- **It keeps up with the battle:** houses blown down, trees felled or burnt, doors flung open, trenches dug and
  new craters change the probes round them within a moment. A fresh crater's bowl sits in a little shade of its own.
- **Follows the time of day:** with Time passes on, the light bounced round rooms and streets dims and reddens with
  the evening and follows the sun across the sky, smoothly, with no visible steps. Rooms at dusk stay dim, not black.
- **Vehicles and soldiers shade the ground:** a parked tank or truck sits in a soft dark pool of its own, and a
  standing soldier in a faint one.
- **Rooms read as indoors:** when soldiers go in and the roof lifts away, the room no longer stands in full
  sunlight. The probes know it's a room and keep it dim, lit by its windows, door and the light bouncing in.
- **Light probes** in Settings › Graphics: **High** (from the High preset up), **Low** (only the shade from the
  sky; the Medium preset and the browser) or **Off** (the Low preset).

![Midday, a room seen through its lifted roof. Left, without and with the probes: with them the room reads as indoors, and its sunlit patch bounces warm light into the shade. Right, what the probes see (the share of sky each surface sees; dark is shut in) and the difference they make, four times over (darker where they take light, warmer where the bounce adds it).](changelog/v2.0.2/light-probes/room-under-roof.jpg)

![The same room in the rain. Without the probes its wet tiles mirror the grey sky over the roof; with them a reflection shows the sky only where the sky can be seen, so the floor indoors goes dark and wet.](changelog/v2.0.2/light-probes/wet-room-rain.jpg)

![The edge of a wood at midday, time frozen so only the light changes. Under the trees the ground, the ferns and the men sit in a dimmer, greener shade; the open meadow beside them is unchanged.](changelog/v2.0.2/light-probes/wood-edge.jpg)

![Fires at night: a burning hedge and a grass fire. With the probes their light reaches past their own glow, warming the ground several metres round them (about half as bright again round the grass fire); walls keep it in.](changelog/v2.0.2/light-probes/fire-glow-night.jpg)

![Parked vehicles on an overcast day. With the probes each sits in a soft contact shadow, darkest under its tracks and wheels and fading out a metre or so round it; the deck and roof still see the sky.](changelog/v2.0.2/light-probes/tank-shade.jpg)

![A fresh shell crater: its bowl sees a little less of the sky than the field round it, so it reads as a hollow.](changelog/v2.0.2/light-probes/crater.jpg)

![The same room at golden hour: the low sun across the far wall is cut back, the shaded walls and floor warm with its bounce, and the grass in the house's shade by its walls darkens a little. The difference panel, four times over around mid grey (grey is no change), shows all three.](changelog/v2.0.2/light-probes/room-golden-hour.jpg)

[Watch: With Time passes on, a room and a street from late afternoon into dusk, the clock run sixty times over: the light bounced into the room dims and reddens with the evening, smoothly, with no steps as the probes follow the sun.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.2/light-probes/dusk-timelapse.webm))

[Watch: A house blown down, the game beside the probe term: within a second the probes are traced again, and the open floor gets its sky and sun back.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.2/light-probes/destroyed-house.webm))

</details>

### Improved

#### Machine guns fed from open cans

A mounted machine gun's ammunition can is open now, and its belt of brass rounds runs out of it and into the gun, instead of three rounds floating over a shut lid.

![Before and now, close up: a technical's heavy machine gun, an Offroad's .50 and the MB 4WD's light machine gun. The can was shut with a few rounds hovering over its lid; now its lid is off and the belt lies in it, rising over the lip into the gun's side.](changelog/v2.0.2/gun-belts/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Belts:** every machine gun with a can beside it, from the .50s and DShKs to the 7.62s, is fed by a belt of brass rounds in blackened links. The belt lies folded in the can's mouth, then rises over the lip into the feedway in the gun's side.
- **Cans:** the can on a gun has its lid off, as gunners leave it so the belt runs freely. Cans stowed in a truck bed stay shut.
- **DShK:** its rear sight stands on the feed cover instead of floating above the gun, and its wooden spade grips are shaped to the hand rather than ending flat like pegs.

</details>

#### Gravel roads, dirt tracks and weathered bridge decks

Country gravel, earth supply tracks and paved bridge decks have distinct surfaces, with worn wheel paths, natural shoulders and cleaner joins.

![Country gravel up close: photographed aggregate, wheel wear, dirt shoulders and roadside markers.](changelog/v2.0.2/roadside-verges/gravel.jpg)

<details>
<summary>Explore this change</summary>

- Photographed worn road and coarse gravel surfaces replace the smooth sand strip. Compacted wheel tracks contrast with loose aggregate, while narrow patches of grass survive between them.
- Irregular road edges expose darker soil before meeting the grass. Rain darkens the fines and collects in the wheel tracks.
- Sparse reflector posts and small loose stone deposits frame country routes while keeping junctions, buildings and water clear.
- Road surfaces follow the ground in shorter panels, with a shallow crown on unpaved routes. Town kerbs and the driving width stay the same.
- Supply tracks have darker earth and two compacted wheel ruts, with a wider, broken strip of grass between them.
- Bridge decks use weathered asphalt and worn road paint, with expansion joints. Gravel no longer overlaps the deck in jagged wedges, and the bridge surface responds to rain.
- Dust trails onto town paving at gravel entrances; concrete driveways are divided by fine slab joints.

![The original gravel upgrade, now at full width: matched before and after views of the road surface.](changelog/v2.0.2/roadside-verges/comparison.jpg)

![Supply tracks before and after this pass: compacted earth, two wheel ruts and a broken grassy centre.](changelog/v2.0.2/roadside-verges/supply-track.jpg)

![Bridge before and after: weathered asphalt, worn edge lines, expansion joints and gravel ending cleanly at the deck.](changelog/v2.0.2/roadside-verges/bridge.jpg)

![Loose fines trail from the gravel onto town asphalt; kerbs, drains, repairs and worn markings frame the street.](changelog/v2.0.2/roadside-verges/town-entrance.jpg)

</details>

#### Trenches fitted out, with dugouts to shelter in

Finished trenches are sandbagged and revetted, with ladders and dugout entrances. Squads shelter in their dugouts under shellfire and stand to when it lifts.

[Watch: Rebel fighters on the fire step come under mortar fire, run along the trench to their dugout leaving a sentry, then stand to when the barrage lifts. Played at 1.5x speed; the mortar barrage is a controlled demonstration.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.2) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.2/trench-fittings/dugout.webm))

<details>
<summary>Explore this change</summary>

- **Parapets:** the front of every fire bay is faced with a low wall of sandbags, two bags high, in the same earth-caked hessian as the ground around them.
- **Revetment:** walls are held up with planks behind posts, or on some sections corrugated iron on pickets.
- **Along the bays:** scaling ladders against the front wall, ammunition boxes on the fire step and the field telephone line along the back wall.
- **Dugouts:** some rear bays lead down to a dugout through a timber door frame in the back wall, with a gas blanket rolled over the door. Shelled squads go below, leaving a sentry on the parapet, and are back on the fire step when the barrage lifts, the enemy comes within 90 m, or you give them an order. A shell that brings the section down buries the entrance, and the men dig themselves out hurt. Right-click a dugout's doorway to send a squad below yourself; it stays there until you order it out or the enemy comes on.
- **Manning the line:** a squad told to defend a trench line spreads along the fire steps of the bays facing the enemy, and moving along a trench no longer cuts corners over the parapet.

![The same trench before and after, same seed and camera: a low sandbag parapet along the front of each fire bay, plank and corrugated-iron revetment, ladders and ammunition on the fire step.](changelog/v2.0.2/trench-fittings/comparison.jpg)

![Close up: a dugout entrance with its gas blanket, a machine-gun bay on the trench's front lip, corrugated-iron revetment, and the fire bays from above.](changelog/v2.0.2/trench-fittings/details.jpg)

</details>

#### Camouflage nets, bolted armour and weather you can see

Crews carry camouflage nets and branches; armour gets welded edges, bolted modules, stowage baskets and gun covers; paint varies plate to plate and gathers dust and grime you can see from the battle camera; car roofs stop flashing white; helicopters get shaped tails; boats get wet waterlines and rust.

![Matched studio views: before on the left, after on the right. A pickup, the T-55, a BTR, the Centauro, a HEMTT workshop, the Leopard 2, the T-100, the Mohawk, a Warrior whose crew has camouflaged it, a HEMTT's tyres and the gun trawler.](changelog/v2.0.2/vehicle-nets-armour-and-weathering/comparison.jpg)

<details>
<summary>Explore this change</summary>

- About half the tanks, carriers and trucks carry their crew's camouflage: a net bundled into a basket or
  thrown over a bin, and cut branches laid along the loads, in green or sand to match the paint. Which
  vehicles, and how heavily, changes from vehicle to vehicle.
- Armour edges are chamfered and welded on NATO, CSAT and independent tanks and carriers, so their roofs
  catch a line of light instead of ending in a knife edge. The Leopard 2's add-on armour is separate bolted
  modules, and the T-100's roof bricks sit on the turret instead of hanging off its edge. Here and there a
  brick is a mismatched replacement.
- Turrets carry open stowage baskets with kit inside, decks have dark non-slip walkways, and main guns wear
  a canvas cover where they leave the turret. The T-55's fuel tanks are painted and its loader's hatch is
  open. BTR window shutters are hinged visors, and some crews drive with them closed. The Bradley's exhaust
  is a grille.
- Paint varies from plate to plate. Dust gathers on decks and roofs, and grime streaks the sides, at a size
  you can see from the battle camera. Rounded edges show worn highlights.
- Car and pickup roofs show their paint instead of a white flash. HEMTT workshop and ambulance roofs show
  panels, lifting eyes and air-conditioning units.
- Military trucks roll on mud tyres with chunky lugs. Spare track links hang in short runs. Mudflaps hang
  their own way, and some are torn. Crates carry stencils. Canvas tilts sag between their bows.
- Helicopter tails and stub wings are shaped like wings instead of planks. Cowlings have chamfered edges and
  access panels, with a patchwork of refitted panels that differs from airframe to airframe. Oil and exhaust
  streak the fuselages, and serial numbers vary.
- Boats are dark and wet at the waterline. Rust runs from the trawler's scuppers and portholes, its funnel is
  sooty, and boats carry registration numbers.

</details>

## v2.0.1: Choose how good the AI is

*17 November 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.0.1)

### New

#### Choose how good the AI is

Play vs AI and the lobby now set the AI commander's level: Recruit, Regular, Veteran, or Adaptive, which eases off when you're losing badly and presses harder when you're cruising.

![The opponent's level in Play vs AI, with what it means](changelog/v2.0.1/ai-difficulty/opponent.jpg)

<details>
<summary>Explore this change</summary>

- **Recruit** is slow to react and slow to push out new bases, attacks piecemeal and straight at you, never lays ambushes, scouts or calls for
  help, fires only on big targets and leaves battered squads in the fight. Its lorries carry 15% less.
- **Regular** is the AI as it has been: it flanks, ambushes your roads, calls in fire and pulls out battered squads.
- **Veteran** reacts quickly, gathers bigger attacks, fires on smaller groups, scouts more and saves its squads
  sooner. Its lorries carry 15% more.
- **Adaptive** starts as a Regular and, every minute, weighs the battle: well ahead, it eases off; well behind,
  it presses harder.
- The level applies to every AI in the battle, including one fighting beside you in co-op. Supply only changes
  for a side no player commands, so an AI ally never costs you anything.
- The loading brief and the status line show the AI's level.

</details>

#### Bounce light: sunlit walls and streets light each other

Sunlight thrown back off walls, roofs and roads now lights what faces them, in their colours: a sunlit wall warms the pavement, a plaza lights the statue in it, the floor of a roofless ruin picks up its walls. A new Bounce light setting, on from High.

[Watch: Off and on in turn, a second each, on the same frozen frames: midday, golden hour and overcast (the last view, from the usual command height, shows how faint it is from up there).](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/bounce-light/flicker.webm))

<details>
<summary>Explore this change</summary>

- **What you'll see:** shaded walls facing a sunlit street glow with its colour, plinths, benches and kerbs
  standing on sunlit paving catch its warmth from below, and rooms open to the sky fill with light off their
  own walls, and light carries on from there, so shadows beside furniture and rubble are lifted rather than
  black. Sunlit floors light the foot of the walls above them, fading up the wall, and a coloured wall tints
  what lies beside it. Open ground, lit by the sky alone, looks as before, and sunlit surfaces aren't veiled.
- **It holds still while you pan and zoom:** the light is kept from frame to frame and moves with the world,
  and nothing moving drags a smear behind it.
- **Settings > Graphics > Lighting > Bounce light:** Off, Medium or High (High casts more rays, for less grain).
  It's on Medium in the High preset and on High in Ultra and Cinematic, and costs well under a millisecond a frame
  on a fast graphics card (at 1600x900 on an RTX 3090, about a third of a millisecond on High; Medium less).
- The browser version draws without it.

![Midday, inside a roofless ruin: the foot of the shaded wall glows warm with light off the sunlit floor, fading up the wall (off above, on below)](changelog/v2.0.1/bounce-light/midday.jpg)

![The same, bounce light only (on minus off, four times brighter): it climbs the walls from the floor](changelog/v2.0.1/bounce-light/midday-light.jpg)

![Golden hour, from 30 m: the shaded floor and the far wall of a ruin lift](changelog/v2.0.1/bounce-light/golden.jpg)

![Golden hour, bounce light only (four times brighter)](changelog/v2.0.1/bounce-light/golden-light.jpg)

![Overcast, from 30 m: the floor and the walls' feet lift, lit by the paler ground round them](changelog/v2.0.1/bounce-light/overcast.jpg)

![Overcast, bounce light only (four times brighter)](changelog/v2.0.1/bounce-light/overcast-light.jpg)

[Watch: The bounce light alone (brightened) while the camera pans fast: it stays on what it lights, with no smears or trails.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/bounce-light/pan.webm))

</details>

#### Furnished houses

When your men go into a house and the roof lifts, the rooms are lived in: wardrobes, bookcases, kitchens, settees, desks, and a table with its chairs.

![Three houses with the roof off, before and after, then each room closer](changelog/v2.0.1/furnished-houses/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Against the walls** without a window or door: a wardrobe (a suitcase on top of some), a bookcase full of books, a dresser with the television or a lamp on it, a settee, a kitchen with its sink, cooker and wall cupboards, or a desk with its chair pushed in. Pictures and shelves hang over the low pieces.
- **In the middle** of a big enough room: a table with its chairs, a cloth and plates on some, a chair knocked over now and then.
- Furniture is scenery: it doesn't block your men or give them cover.

</details>

#### Bigger houses, on two floors, with wings

Towns and farms have houses of more shapes and sizes: many of the bigger ones and most shops near the middle are on two floors, some have a wing out of the back, and farmhouses are big again.

![The same houses before and after, from the front and from behind, and the town from above](changelog/v2.0.1/house-plans/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Two floors**: many of the bigger houses, most shops near the middle of town (with flats over them) and most farmhouses have a floor above, with its own windows, curtains and a lamp on in some rooms.
- **Wings**: a wide house with a long garden may have a wing out of the back, at one end (an L) or in the middle (a T), its roof matching the house's.
- **The fighting is on the ground floor**: the floor above lifts off with the roof when your men go in, and if a wall under it is blown in, the floor above comes down with its roof.
- Streets and lots are laid out as before; gardens keep clear of the wings.

</details>

#### Motion blur, and rain that soaks everything

Rotor blades, flung bodies and flying debris smear as they would through a camera's shutter, while your pans stay sharp. In the rain, vehicles, buildings and gear turn dark and glossy with water.

![A helicopter's tail rotor with motion blur off and on; a tank and its sandbags in the rain before and now: the paint darker with a film of water, the canvas soaked.](changelog/v2.0.1/motion-blur-and-rain/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Motion blur** (Settings > Lighting & Look > Camera and lens): Off, Objects, or Objects + camera. Objects blurs what moves fast but keeps the map sharp while you pan; Objects + camera blurs a quick pan too, and Reduce motion keeps pans sharp regardless. The Cinematic preset uses Objects. Not in the browser version.
- **Rain on everything**, on every preset: in the rain, vehicles, buildings, sandbags and kit take on water as the ground and streets already did. Cloth, timber and concrete darken as they soak; paint and metal take a glossy film; tops get wettest, undersides stay drier, and water runs down walls and hulls in streaks. Rain that starts mid-battle soaks things over half a minute, and they dry over three once it stops.
- Vehicles, cab windows, small street stones and distant explosion clouds now dissolve smoothly between their near and far versions as you zoom, instead of popping.

</details>

#### Streets with their furniture

The town's streets have traffic lights (dark, with the power off), a telephone box, post boxes, an advertising column, hoardings, street names, and belongings dropped by people fleeing the fighting.

![The crossroads, the square and a street corner, before and after, and the new pieces close up](changelog/v2.0.1/street-furniture/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The crossroads** has traffic lights on all four corners, dark now the power's off; now and then one hangs askew or its pole leans where something hit it.
- **The main street** has a telephone box (a pane or two shot out) and pillar post boxes; **the square** an advertising column pasted round with posters.
- **Hoardings** stand over car parks and bombed-out lots, their posters half torn away on some.
- **Street names** stand on posts at the junctions.
- **On the pavements**, what people running from the fighting dropped: suitcases, a holdall, a bundle, now and then a pram or a bike on its side, papers blown about.
- Tanks and blasts knock them down like the rest of the street furniture.

</details>

#### Time passes: the sun moves and dusk turns to night

A new Time passes setting lets a battle's light move on as it's fought. The sun crosses the sky and golden hour fades through dusk into a moonlit night in about forty minutes. Everyone who has it on sees the same sky.

[Watch: Forty minutes of battle in fifteen seconds: golden hour, sunset, a blue dusk with the street lights coming on, and moonlit night over the town.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/time-passes/time-passes.webm))

<details>
<summary>Explore this change</summary>

- **Settings > Lighting & Look > Time passes.** It's off by default and on in the Cinematic preset. With it off,
  nothing changes.
- A battle opens at its time of day and the clock runs on from there, six times as fast as life. Dawn brightens
  into midday, midday turns to golden hour, and golden hour goes on through sunset and dusk into night. A night
  battle sees the sky pale towards dawn after about an hour and a half.
- The sun moves steadily and shadows lengthen and swing round. After sunset the sky glows on, the blue deepens and
  the stars come out. The moonlight takes over only once the sun has gone.
- Lamps come on in windows and street lights light up at dusk. The night's flares go up once it's dark. The hills'
  long shadows, the water, smoke, fire light and the clouds over the mountains all follow the light.
- Rain, overcast and haze are weather, not a time of day, so they hold.
- The light comes from the battle's own clock. Every player who has the setting on sees the same sky at the same
  moment, and a replay shows it again exactly. Night still only changes how the battle looks: soldiers see as far
  as they did.

![The same view as the clock runs: golden hour, sunset, blue hour and night.](changelog/v2.0.1/time-passes/golden-to-night.jpg)

</details>

### Improved

#### Follow the battlefield as it loads

Desktop battles now show map-generation stages instead of waiting silently for the host. Joining also skips a redundant vehicle pathfinding grid.

<details>
<summary>Explore this change</summary>

The loading bar follows generation, building your view, and final rendering in order. Ground preparation reports completed rows instead of advancing on a four-second timer and then stopping. Starting a battle while scripts are still compiling keeps the loading screen responsive. Progress represents completed stages, not an estimate of seconds remaining.

Clients still build the same ground heights and slopes; vehicle pathfinding preparation stays with the host that runs the battle.

</details>

#### Hold until Lancer arrives

Bridgehead gives you time to reorganise, warns of armour and mortars, and ends when the relief tanks actually reach your cleared position.

[Watch: Lancer's tanks cover the crossing as the counterattack gives way to the handover. Silent gameplay excerpt, 14 seconds.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/bridgehead-relief/relief.webm))

<details>
<summary>Explore this change</summary>

- After taking the bridge, use twenty seconds to position your AT team and cover the ford.
- Radio warnings precede the BTR and mortar attack, so you can reposition before contact.
- Scouts mark an optional observer-and-radio pair on the near-bank flank after you clear the village. Clear their position before taking the bridge, or keep your force together and endure their fire. Neutralising the pair stops future salvos, even if a casualty is later revived.
- Lancer drives up from the village during the defence. Keep troops at the bridgehead and clear the enemy out before handing over. If both tanks are destroyed or immobilised short of the bridgehead, the relief fails instead of leaving you waiting forever.
- The handover holds for six seconds before the report, giving you time to see the relief arrive.
- The briefing explains your two artillery missions and their three-minute cooldown. It no longer threatens a bridge demolition that never happens.

</details>

#### Barns that look like barns

A farmstead's barn is no longer just a big house: it's weatherboarded in barn red, grey or green under a corrugated sheet roof, with a braced loft door in each gable and straw on its floor.

![A farm's barn and a farmstead in the game, before and after](changelog/v2.0.1/farm-barns/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Weatherboarded walls** in barn red, weathered grey or dark green, white-trimmed.
- **Corrugated sheet roof**, rusted, galvanised or painted red, a little steeper than a house's, with no chimney or aerial.
- **A loft door** high in each gable end, framed and braced in white, under a hoist beam.
- **Ledged board doors**, no curtains or lamps in the windows, no paint or pictures inside, and straw strewn over a bare concrete floor.
- **Houses on sloping ground** stand level on a concrete foundation, so their walls no longer poke up through the roof on the uphill side.
- Barns stand where they did and give the same cover as before.

</details>

#### Earthworks with character

Trenches mix exposed soil, torn turf, damp ground and patched timber, with rougher banks and a more complete defensive position.

[Watch: A six-second camera orbit over the new earth and timber materials; simulation held for inspection.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/field-fortifications/earthworks.webm))

<details>
<summary>Explore this change</summary>

- Dark topsoil gives way to lighter subsoil and stony pockets, with roots, damp patches and leaf litter. Scanned dirt has close-up grain and relief; rain darkens it and spreads puddles.
- Ragged spoil, worn firing-step edges and physical retaining boards break up the cuts. Weathered duckboards rest on bearers above the mud, and timber roofs shelter the resting bays. Joined cuts clear unsupported boards and bags from the passage.
- Bunkers have continuous earth banks that meet the hillside and uneven soil over their roof logs. Newly placed banks clear existing grass and shrubs. The trench assault scenario now includes a rear communication route, ammunition under cord-backed camouflage netting, sandbags and anti-tank obstacles, using the existing buildable defenses.

![Before and after: layered earth, broken-up timber lining and uneven spoil. Same trench, seed and camera.](changelog/v2.0.1/field-fortifications/comparison.jpg)

![At trench height: dark topsoil over lighter subsoil, retaining boards and raised duckboards.](changelog/v2.0.1/field-fortifications/inside.jpg)

![The trench scenario's log bunker, rear communication trench and covered ammunition position.](changelog/v2.0.1/field-fortifications/bunker.jpg)

</details>

#### Sheds and trampolines in the back gardens

Many town gardens now have a timber shed at the bottom, and some lawns a trampoline.

![The same garden from behind the house, before and after](changelog/v2.0.1/garden-sheds/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Garden sheds**: about two in five gardens deep enough for one have a boarded shed at the bottom under a felted roof, its door facing the house, in one of four colours.
- **Trampolines** stand on some lawns with room for them.
- Like the rest of the garden, they're scenery: a shell or a passing truck knocks them over.

</details>

#### What each graphics setting costs

A benchmark now measures what each graphics setting costs the graphics card. On an RTX 3090 at 1080p, shadows, anti-aliasing and fire shadows are what cost; the Cinematic camera and lens effects, heat haze and cloud shadows hardly register.

<details>
<summary>Explore this change</summary>

Measured on an RTX 3090 at 1920 x 1080, Cinematic settings, a tank battle at golden hour seen from the command camera, the battle held still. Each setting was switched off and on ten times in a row. The figures are from two separate runs:

| Setting | Costs the graphics card |
|---|---|
| Shadow quality Ultra (against Off) | 7 to 9 ms a frame |
| Render scale 100% (against 50%) | 7 ms |
| Anti-aliasing MSAA 4x + SMAA (against Off) | 3 ms |
| Shadows from fire and flares (nearest 6) | about 3 ms |
| Texture filtering 16x | about 1.7 ms |
| View distance Far (against Near) | about 1.4 ms |
| Global illumination | 1.1 ms |
| Ambient occlusion, depth of field | about 0.5 ms each |
| Lens flare, sun shafts, local exposure, eye adaptation, film look, heat haze, physical sky, cloud shadows, adaptive shadows | too little to measure (under about half a millisecond each) |

The whole frame took about 16 ms. A slower card pays more, in roughly the same order. The physical sky costs more when the camera is tilted up and a lot of sky is in view.

</details>

#### Gunners on the guns, and guns that look real up close

Technicals, Humvees, light strike vehicles, armed boats and Ghost Hawks now have a gunner on the gun, hands on its grips. Pickup guns stand tall over the cab, the Humvee has a real gunner's turret that turns with its .50, and mounted guns get a phosphated finish, their real details and barrels that smoke after a burst.

[Watch: The firing line before (top) and now (bottom): the technical's and the Humvee's gunners work their guns as they're laid, the Humvee's turret turning whole, and the hot barrels smoke after each burst.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/gun-crews/gun-crews.webm))

<details>
<summary>Explore this change</summary>

- **Gunners:** every crew-served gun has its gunner now: a technical's DShK or .50, a Humvee's .50, the Prowler's .50 on its roof ring, the MB 4WD's light machine gun, the armed motorboat's PKM and a Ghost Hawk's two door guns. Remote weapon stations and turret guns are worked from inside, as before.
  - In a pickup he stands on the bed floor behind the gun, the grips at his chest. As it swings he walks round the pedestal to stay behind them, and never steps off the bed.
  - In a Humvee he stands in the hatch, chest and head inside the turret's shields.
  - In the Prowler he stands in the roof ring; at a boat's bow he kneels, and in a helicopter's door he crouches.
- **The Humvee's turret** is an O-GPK, and the whole turret turns with the gun.
  - Steel shields in facets round the hatch, each with a thick ballistic window at the gunner's eye level, open at the back.
  - The .50 sits on its cradle at the front of the ring, its ammo can on a tray at its side, and its barrel runs out through the front shield's slot.
- **Pickup guns stand tall:** the technical's DShK and the Offroad's .50 sit on tall pedestals with their bores half a metre over the cab roof, so they fire forward over the cab. Their shields are smaller and cleaner.
- **Door guns** rest pointing out of their doors, the gunner inside behind them, and swing out to what they shoot at.
- **Up close:** the guns are phosphated steel, near black and matte, worn where hands and belts rub them.
  - The .50 has the cooling holes through its barrel support, its trunnion block, rivets and a flaring flash hider.
  - The 7.62s have a slotted flash hider and front sight.
  - The DShK has its belt rising out of its box, its rear sight, charging handle and trigger.
- **Barrel smoke:** a gun hot from a burst goes on smoking when it stops. Thin wisps curl off the muzzle and drift away, thicker after a long burst and from a cannon.

![Before and now: a technical side-on, its DShK now on a tall pedestal and firing over the cab, its gunner on the bed floor behind it; the same gun close up; the Humvee's turret, now an O-GPK with the .50 out through its front slot, from the front and from behind with the gunner in the hatch; and the technical's gun swung to the left, its gunner gone round the pedestal with it.](changelog/v2.0.1/gun-crews/comparison.jpg)

</details>

#### A cleaner battle display

The observer's controls, the minimap's edge, the fire mission key, the pause menu and the end of a watched battle all match the rest of the battle display.

![Before and after: the observer's controls, the fire missions and minimap, the end of a watched battle, and the pause menu](changelog/v2.0.1/hud-finish/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Observer controls** sit on the edge of the screen as a single ruled strip instead of a row of boxed buttons. The ones that are on light up with an underline.
- **The minimap** has a hairline edge instead of a thick black border.
- **The fire mission key** sits in a key box like every other key on screen.
- **The pause menu** fits its options, with no empty space under the last one.
- **Watching a battle**, the end says "Coalition victory" rather than "Coalition win".
- The radio mark over a squad leader flickers once when an order arrives, then holds steady, instead of pulsing.

</details>

#### Gardens and yards that people live in

Town houses have what their people keep round them: bins at the corner, pots by the door, a bicycle against the wall, and out the back a woodpile, a table and chairs and now and then a kennel.

![The same house from the street and from the garden, before and after](changelog/v2.0.1/lived-in-yards/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Wheelie bins** stand at a front corner of most houses, away from the door.
- **Pots of flowers** sit by some front doors, and **a bicycle** leans on a side wall here and there.
- **Out the back**: a **woodpile** against the wall with its chopping block and the axe left in it, a **table and chairs** on the grass, some under a parasol, and the odd **kennel** in a corner of the garden.
- They're set dressing: they give no cover, and a shell or a passing truck knocks them over.

</details>

#### Operations with a stronger finish

Beachhead's defence starts when you take the harbour, Sky Hook requires the full airlift and column fight, Ambush Alley reacts to first contact, and Kingpin helps you pursue a fleeing target.

<details>
<summary>Explore this change</summary>

- **Beachhead:** take the harbour, turn inland and prepare for the counterattack. Its two waves now follow your capture of the quay instead of running down while you are still fighting the AA guns. Reserves wait inland and advance into battle; scouting ahead can weaken them before they attack. Hold for ninety seconds and clear the remaining attackers to win. Keeping Neptune afloat is an optional objective. Landing boats and their passengers stay under one commander, giving both players infantry to lead in two-player co-op.
- **Sky Hook:** watch the vanguard countdown, deliver the Nyx and defeat the technical and both BTRs. Radio calls recognise a successful delivery and prompt a new firing position if the fight drags on; keeping the Mohawk flying is an optional objective.
- **Ambush Alley:** the reaction-force clock begins when the convoy takes damage, with a visible forty-five-second warning. Further hits never reset it. Its Hunter enters on the village road instead of getting stuck beyond it. Three convoy vehicles are enough to withdraw; destroying all four is an optional challenge.
- **Kingpin:** sightings move Kassem's last-known-position marker when he flees. Searching his reported position prompts a street search if he has left, without revealing him through fog of war. Escape warnings count down the final ninety and thirty seconds; keeping an extraction Hunter intact is optional.
- Grounded vehicles and delivered sling cargo now count correctly on elevated terrain. Passengers flying overhead cannot capture or contest a ground objective.
- The mission report now records completed optional objectives; hover over the count to see each result.
- The after-action summary waits for its initial layout before drawing, avoiding invalid hit areas as the report opens.

</details>

#### Ground vehicles share the group’s travel pace

Select a squad on foot and a ground vehicle together and give them a Move order. The driver uses the squad’s selected pace for that trip. A separate move order lets the vehicle drive at normal speed again.

#### Mounted guns that aim, kick and look the part

Vehicle machine guns, autocannon and AA guns now elevate onto what they're shooting at, door gunners swing their guns out of the door, every round kicks the gun back on its mount, and 25 and 30 mm cannon fire like cannon.

[Watch: The same moments before (top) and now (bottom), on the battlefield: the Bradley's 25 mm and the Marshall's 40 mm firing at trucks, a technical's ZU-23 after a helicopter, the armed motorboat, and a Ghost Hawk's door gun firing at a truck off to its side.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/mounted-guns/mounted-guns.webm))

<details>
<summary>Explore this change</summary>

- **Laid on the target:** machine guns, autocannon and twin AA guns elevate onto what they're firing at. A ZU-23 or an AA tank climbs after a helicopter, a remote weapon station tilts up, a helicopter's guns depress onto the ground below. Until now only tank main guns moved.
- **Door gunners:** a Ghost Hawk's door gun swings out of its own door to whatever it's shooting at, instead of firing from its stowed position along the fuselage. Pintle guns on hulls swing the same way.
- **Recoil:** each round runs the gun back on its mount with a little jump at the muzzle, a 40 mm far more than a machine gun. An IFV's cannon no longer jolts its whole turret.
- **Cannon fire:** the Bradley's 25 mm Bushmaster, the attack helicopters' 30 mm chain guns and the ZU-23 now flash and bark like the cannon they are, not like a .50.
- **Brass and links** fly from the gun's receiver, not from beside the muzzle; a coaxial gun keeps its cases inside the turret.
- **Details:** autocannon barrels step down from a thick chamber end and carry a clamp and a ported muzzle brake; ammunition belts show their rounds; the .50 has its feed-cover latch and charging handle. The armed motorboat finally carries the PKM it fires.
- **In solo play and multiplayer** guns now lay on their targets on your screen too, tank main guns included: before, only the host's view moved them.

- **Older recordings:** battles recorded in v2.0.0 remain playable. They use their original gun direction because those recordings did not include an aim target.

![Before and now, the same moments: a technical's ZU-23 firing at a helicopter overhead, a Ghost Hawk's door gun firing at a truck off to its side, a Bradley's 25 mm, and the armed motorboat, which had no gun on it at all.](changelog/v2.0.1/mounted-guns/comparison.jpg)

</details>

#### Rain you can see falling, and lightning you can see

In the rain, drops ring the puddles and burst on roofs, decks and helmets, while walls under a roof stay dry. Lightning now strikes visibly on the horizon, lights the clouds and the field from its side, and its thunder arrives as late as the bolt is far.

[Watch: Rings in a puddle, drops on a tank's deck, a hut dry under its eaves, then two strikes seen from low down: one 1.1 km away, its thunder 3.4 s later; one 550 m away, its thunder 1.6 s later (the clip is silent).](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/rain-and-lightning/rain-and-lightning.webm))

<details>
<summary>Explore this change</summary>

- **Rings in the puddles**: while the rain is falling, every drop that lands in a puddle, rut or gutter sends a ring out across it; wet soil and asphalt ring faintly too.
- **Drops on everything standing in it**: roofs, vehicle decks and helmets near the camera spark with tiny bursts of spray, and on High effects the odd rivulet runs down a hull's side or a wall out in the open.
- **Dry under a roof**: the walls of houses, huts and sheds stay dry up to the eaves, all but a ragged band at the foot that the drops splash back onto, and nothing inside gets rained on. A ruin with its roof fallen in takes the rain like the street.
- From the usual command camera height these settle into a softer, rain-roughened sheen instead of flickering. Effects Low has none of it, Medium the rings and drops, High all of it. The browser version has the drops on surfaces.
- **Lightning you can see**: every half a minute or so a forked bolt strikes somewhere ahead of you, a few hundred metres to a couple of kilometres off, flickering for a moment. The clouds around it light up and the field flashes from its side; a near strike lights it far more than a distant one. Some flashes stay inside the cloud.
- **Thunder by its distance**: the thunder now comes as late as the bolt is far, about three seconds per kilometre, from its direction: a sharp crack close by, a low rumble from far off.
- **Rain on the lens** (Cinematic, or with Lens flare on): when the camera looks out across the field rather than down at it, drops gather on the glass, sit and dry, and now and then one runs down, each showing the scene behind it upside down.

![Rain rings running out across a puddle beside a tank, each drop's ring its own size](changelog/v2.0.1/rain-and-lightning/rings.jpg)

![Drops bursting on a tank's deck, the puddles round it ringed by the rain](changelog/v2.0.1/rain-and-lightning/deck.jpg)

![A house in the rain: its roof running wet, its walls and gables dry under it](changelog/v2.0.1/rain-and-lightning/house.jpg)

![A strike half a kilometre off, forking as it comes down, with rain on the lens (Cinematic)](changelog/v2.0.1/rain-and-lightning/lightning.jpg)

</details>

#### Fences built the way they really are

Gardens, farms, playgrounds and the armies' compounds are fenced with real kinds of fence, from white pickets and featheredge boards to chain-link, and barbed wire comes new, rusted or in the armies' dull issue finish.

![A street now: bow-top railings round the playground, chestnut paling next door, iron railings on a brick wall opposite](changelog/v2.0.1/realistic-fences/street-fences.jpg)

<details>
<summary>Explore this change</summary>

- **Gardens:** painted picket fences with pointed tops, iron railings with spear heads on a low brick wall,
  chestnut paling woven into wire, and tall featheredge privacy fences down the sides of back gardens. Each house
  keeps one look, and most front gardens have a gate, shut or left swinging.
- **Farms and allotments:** weathered post-and-rail along the farm roads (the odd rail split and hanging) and
  chain-link round the allotments. Playgrounds get bow-top railings.
- **The military:** a 2.4 m security fence runs along the back of the Coalition's HQ. The Rebels' HQ is fenced
  with what they had: crooked stakes, slack rusty wire, roofing sheets and pallets wired into the gaps, a rusty coil
  dragged along the outside. The town's supply dump is screened with mesh panels in concrete feet, some hung with
  scrim and weighted with sandbags.
- **Barbed wire** is made as the real thing is: two strands twisted tight, and every 11 cm a barb of two short
  wires coiled round them, their four cut ends standing out as sharp points at odd angles.
  It comes bright and new along compound walls, rusted brown and slack on farms and the Rebels' wire, and in the
  Coalition's dull issue finish. Concertina obstacles are pulled out so their loops cross, as clipped coils do.
- Fences have grass growing up through their feet, paint gone chalky, a picket missing here, a board kicked out
  there, and they follow the ground where it slopes.
- Chain-link and mesh are see-through and fade to a grey veil at a distance, as the real thing does.

![The same street before](changelog/v2.0.1/realistic-fences/street-fences-before.jpg)

![The security fence behind an HQ: chain-link on posts set in concrete, barbed wire and a razor coil on Y-arms, floodlights](changelog/v2.0.1/realistic-fences/hq-perimeter.jpg)

![Barbed wire up close (four times life size): the armies' issue wire, rusted wire, new galvanised](changelog/v2.0.1/realistic-fences/barbed-wire.jpg)

![The three wire finishes, strung on posts and along a farm's rails; the Rebels' improvised HQ fence; concertina obstacles, the Coalition's and the Rebels'](changelog/v2.0.1/realistic-fences/wire-and-military.jpg)

![Mesh panels hung with olive scrim screen the town's supply dump](changelog/v2.0.1/realistic-fences/supply-dump-screen.jpg)

![Six of the garden and field fences, each with its gate](changelog/v2.0.1/realistic-fences/fence-kinds.jpg)

</details>

#### Roofs that differ like a real town's

House roofs are no longer all the same gable: they're pitched differently, about a third are hipped (pyramids over square houses), and some are mended with a tarp, holed, or have a skylight.

![Four houses from the street, from behind and after dark, a tarp close up, a ruin after dark, and the town from above, before and after](changelog/v2.0.1/roofscapes/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Pitch**: roofs rise anywhere from shallow to steep instead of all at one angle.
- **Hipped roofs**: about a third slope down on all four sides, with tiles over the hips and gutters all round; over a square house they make a pyramid.
- **Mending and damage**: here and there a roof has a tarpaulin pulled over it, heaped over the broken tiles and creased where old tyres and a sandbag weigh it down, its corners tied to the gutter; or a hole with the battens showing.
- **Skylights** are let into some roofs, and a few of them are lit after dark.
- **Lamplight after dark** is softer: a lit window or skylight gleams instead of flaring.
- **Lamps go out** in a ruined house, and in a house once it's shelled, loses a wall or its roof catches fire.
- Chimneys sit properly on whatever slope is under them. Roofs are still scenery only, so cover and movement are unchanged.

</details>

#### Rubble that looks like rubble

Where a wall has come down, the rubble is a heap of broken masonry with bricks, plaster slabs, a charred joist and bent rods sticking out, instead of grey blocks.

![Rubble heaps and a ruined house, before and after](changelog/v2.0.1/rubble-heaps/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **A heap, not blocks**: rubble is a rough mound of broken masonry, highest to one side.
- **On it**: lumps of brick (some still mortared together), slabs of painted plaster, a joist or two run up out of it, charred or bare, and reinforcing rods bent out of the concrete.
- It gives the same cover as before, whether the map put it there or a wall was just brought down.

</details>

#### Shop fronts on the town's main streets

The shops by the town square look like shops: a painted fascia with the shop's name, a striped awning, a hanging sign, and their wares out on the pavement.

![A parade of shops and a shop in town, before and after](changelog/v2.0.1/shop-fronts/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Fascias**: each shop has a painted board over its windows with its name in raised letters, and about half have a sign standing out from the wall on a bracket.
- **Awnings**: striped canvas on metal arms with a scalloped edge, in the shop's colours, high enough to walk under.
- **On the pavement**, clear of the door: a **greengrocer's** crates of fruit and vegetables on a stand, a **cafe's** tables and chairs, a **baker's** sandwich board and tubs of flowers, a **hardware shop's** sacks, gas bottles and buckets, a **newsagent's** paper rack and board.
- The wares are scenery: no cover, and a shell or a passing truck knocks them over.

</details>

#### No more stutter when parked cars and wrecks come into view

Panning across a town froze the picture for a tenth to a quarter of a second each time a parked car or a burnt-out tank came into view. Now a car is put together over a few frames, and wrecks and cars that look alike are copied.

<details>
<summary>Explore this change</summary>

- A car coming into view costs at most a few hundredths of a second spread over a few frames, where it used to cost 100-290 ms in one. It appears a fraction of a second later instead.
- Burnt-out tanks are all the same hulk, so every one after the first is copied in about 5 ms instead of built in about 190. Cars of the same model and paint are copied the same way.
- Battles load a little faster too: the map's hulks used to take nearly two seconds of the load.
- Cars and wrecks look exactly as before.

</details>

#### Smoother frame rate over towns, fewer stutters

Looking over the town draws about a third as much as before, so the frame rate there roughly doubles, and panning or jumping the camera seldom stalls while scenery and grass are built.

![The same town views before and after: the picture is unchanged, drawn in well under half the draws](changelog/v2.0.1/smoother-towns/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Towns draw far less.** Houses, garden walls and trees are merged block by block as soon as a block is built (in a town that used to wait for the whole neighbourhood, so it hardly ever happened), and each model casts its shadow from one shape instead of one per material. Over the town, the draws a frame fell from about 8,000 to about 2,000, and the time the processor spends preparing the picture from 17 ms to under 6.
- **Far fewer freezes on camera moves.** Scenery and grass coming into view are built nearest first, a few milliseconds' worth each frame, instead of all in one frame (up to most of a second over a street of houses). A parked car or wreck seen for the first time still costs a short hitch.
- **Vehicles appear faster.** Their distant-view meshes are made once for each kind and shared, so a tank's model builds in about a third of the time.
- **Solo battles' connection readout** (in the console's `why` and `net`) now says that the host is your own computer and its round trip follows your frame rate, instead of blaming the network.

</details>

#### Town streets that look lived in

Town roads, sidewalks and the square look like real, used streets now: worn asphalt with patched repairs and sealed cracks, drain grates and manholes, faded markings, and paving laid slab by slab.

![The town's central crossroads and square from the same cameras, before and after](changelog/v2.0.1/town-streets/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Asphalt** wears the way traffic wears it: tyres polish the wheel paths, oil drips down the middle of each lane, and grit and damp gather in the gutters along the kerb.
- **Repairs** show as saw-cut patches of newer asphalt edged with sealant, instead of flat black boxes, and cracks are filled with tar.
- **Drain grates** sit in the gutters and **manhole covers** in the lanes.
- **Zebra crossings and parking bays** are painted on the road, so they pick up its grain and wear through in places. The centre line stops short of each crossing.
- **Sidewalks** shade each slab along its real joints, not a grid laid across them, and lose the pink cast. The odd slab has been relaid or stained.
- **The square** is paved in large stone slabs instead of a pink checkerboard of tiles.
- **Kerbs** are a quieter grey instead of a bright white strip.
- **In the rain** the junctions, crossings and car parks get as wet as the road round them.

</details>

#### A steadier step across trench edges

Soldiers use separate takeoff and landing poses as they cross a trench lip. Close up, Rebel fighters and their medics use the animated infantry model with faction colors and their own equipment.

[Watch: Same cameras and seed. The first pair compares the previous trench fix with the directional animation. The second pair compares the original and skinned infantry. Watch the soldier beside the vehicle step into the trench, then compare the Rebel fighters and medic.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/trench-infantry/comparison.webm))

<details>
<summary>Explore this change</summary>

The existing clip preserves the original framing and playback speed. Foliage partly hides foot placement, and the dark character view does not establish close-up animation or equipment quality.

</details>

#### Better-built decks, truck bodies, launchers, lamps and aircraft stores

Twenty more vehicle parts now share one detailed design across the roster: engine grilles, track running gear, truck beds and box bodies, missile launchers, lamps, gun mounts, missiles, pods and engine intakes.

![Matched close-ups: before on the left, after on the right. The A-10's engine fan, the T-55's glacis, the Bradley's TOW launcher, HEMTT and Zamak repair bodies, the Humvee's front, an offroad gun mount and an F-16's underwing stores.](changelog/v2.0.1/vehicle-construction-pass-2/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Engine decks, radiators and exhausts have recessed grilles with proper slats; tank tracks have rubber-tyred
  return rollers and hinged, raked skirt panels; smoke dischargers sit on bolted brackets with their firing
  cables.
- Truck beds have rails, stake posts, hinged dropsides and tailgates. Workshop and medical bodies have framed
  doors, roller shutters and ladders. Pickup gun mounts stand on braced posts behind proper shields, with
  welded roll cages and bull bars.
- Missile launch boxes show their tube mouths. Lamps sit in housings with guards and indicators.
- Missiles have real noses, seekers and thin fins, and pods carry their lugs and seams. The A-10's engine fans
  are finally visible in its intakes, and helicopters gain detailed hub caps, pylons and sensor mounts.
- The T-55's splash board and the BTR-80's window frames, which were hidden inside the hull, now show.
- Every gun still fires from exactly the same point.

</details>

#### Better-built running gear, crew fittings, cranes and aircraft details

Forty more vehicle parts now share one detailed design: track guards, tow cables, suspension, exhausts, searchlights, light bars, benches, tanker walkways, cranes, gun mounts, muzzle brakes, aircraft landing gear, bombs and more.

![Matched close-ups: before on the left, after on the right.](changelog/v2.0.1/vehicle-construction-pass-3/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Tanks have bolted track guards with brackets and hinged mudguards, spare track links on retaining bars,
  stowed tow cables with thimble eyes, muzzle brakes, muzzle sensors and proper pintle mounts for their
  machine guns. Self-propelled guns rest on travel locks and recoil on real hydraulic cylinders.
- Wheeled vehicles have suspension arms with coil-over dampers, routed exhausts with silencers, air-cleaner
  stacks, searchlights, light bars and beacons, number plates, and lever handles on armoured doors.
- Trucks gain benches, tanker walkways with manholes and handrails, pump cabinets, gas bottle racks, roof
  racks, stacked and strapped crates, and cranes with slewing rings, rams and hook blocks.
- Helicopters stand on trailing-arm gear and tail wheels with real struts; aircraft carry detailed bombs,
  flare dispensers, formation lights, refuelling receptacles and chin-gun housings. Boats have bow eyes and
  hung fenders.
- Seat backs lean back rather than toward the people sitting in them, and the Merkava loader's machine gun
  stands on its mount instead of floating above the roof.
- Every gun still fires from exactly the same point.

</details>

#### Oil drums, spare-wheel carriers and fitted windows, doors and hatches

Vehicles carry proper 200-litre drums and hang their spare wheels on real carriers, and hundreds of windows, doors, hatches, sights, fuel tanks and gun mounts that were drawn by hand now use the shared, detailed versions.

![Matched close-ups: before on the left, after on the right.](changelog/v2.0.1/vehicle-construction-pass-4/comparison.jpg)

<details>
<summary>Explore this change</summary>

- 200-litre drums on the T-55's rear plate and in the trucks' cargo loads have rolled rims, rolling hoops,
  filler bungs and steel straps.
- Spare wheels hang on real carriers: hub plates on doors and cab backs, the Hunter's swing-out arm, cradles
  with U-bolts behind cabs and on platforms, and a ratchet strap in the technical's bed. No spare floats any more.
- Vision blocks and door windows sit in rubber seals; doors, gear doors and hatches have hinges and handles;
  sights, radar panels, fuel tanks, bumpers, gun pintles and cannon barrels match across every army.
- Fixed along the way: the HEMTT repair truck's tool lockers no longer sit inside its rear wheels, and door
  seams on the Xian and Caesar lie on the skin instead of standing off it.

</details>

#### Vehicles get ready faster

Every vehicle model now has about 45% less geometry and builds about 38% faster, and looks the same.

<details>
<summary>Explore this change</summary>

- The parts every vehicle shares (tyres, bolts, hinges, lamps, shackles, smoke dischargers, lockers and dozens
  more) were rebuilt to draw only what can be seen: hidden caps and inner faces are gone, small parts use fewer
  segments, and bends no longer carry a ball at every joint. Side-by-side renders of every vehicle family differ
  on at most 0.03% of pixels.
- Measured across all 135 vehicle models on one machine (Godot 4.7.2, team 0, seed 3, two runs each): geometry
  fell from 33.1 million to 18.5 million vertices, and building every model from cold took 16.3 seconds instead
  of 26.4. GPU time per frame on the vehicle roster scenario barely moved (13.8 to 13.1 ms at the median, within
  run-to-run noise), so expect smoother vehicle spawns rather than a higher frame rate on that scene.
- Searchlights show their lens: a solid collar used to hide it.

</details>

#### Tactical numbers, insignia, welds and glass

Tanks and armoured vehicles carry tactical numbers and welded, chamfered armour; aircraft wear national insignia, bort numbers and exhaust soot; cars get tinted glass, pressed-metal bonnets and trim.

![Matched close-ups: before on the left, after on the right. The Varsuk, Kuma, Namer, Merkava, a hatchback, a minibus, the Shikra and the Kajman.](changelog/v2.0.1/vehicle-markings-and-finish/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Tanks, infantry fighting vehicles and APCs carry tactical numbers on their turrets or hull sides. On CSAT
  and independent armour the number changes from vehicle to vehicle, and it burns off a wreck.
- Hull and turret edges are chamfered or welded, so they catch the light instead of ending in a knife edge.
  The Namer family carries rows of bolted armour modules, the Merkava's wedge turret shows its plate seams,
  and tanks get tow cables along their guards, rolled tarps on their decks and soot behind their exhausts.
- Aircraft wear national insignia on wings, fins and booms, with serials, bort numbers or civil
  registrations, panel joints and exhaust soot. CSAT's jets now wear camouflage instead of flat sand.
- Car glass is tinted and glossy, with seats and a dark cabin behind it, instead of reading as an open
  frame. Bonnets and roofs catch light like pressed metal, with shut lines, black trim, B-pillars and proper
  tail-lamp clusters. Van and truck windows reflect the sky, and boat hulls are smoothly faired.
- Armoured glass on the Humvee and Hunter has a green tint.

</details>

#### Mud, stencils, car wheels and real track links

Armour carries mud and dust low on its hull and running gear and stencilled numbers that change from vehicle to vehicle; US vehicles wear bumper codes; cars roll on alloys and plastic trims; Russian-style tracks have single-pin links; glass reflects the sky; helicopter rotors blur into a disc.

![Matched close-ups: before on the left, after on the right. The Kuma, Abrams, Bradley, Kamysh, Merkava, Marshall, an SUV and a minibus.](changelog/v2.0.1/vehicle-mud-wheels-and-tracks/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Armour and trucks carry wet mud low on the hull, wheels and tracks, with a ragged splash line and paler
  dust above it that settles on the upper faces. Cars pick up road dust along their sills and boats a
  waterline stain. The mud stays put on a turning wheel and moves with a traversing turret.
- Tactical numbers are stencilled in heavy bars in a worn army paint instead of bright white. Every NATO,
  CSAT and independent vehicle carries its own number. US Army vehicles also wear bumper codes for their
  battalion and company ("2-34 AR", "B24"), front and back.
- Cars roll on car wheels: low-profile tyres on five- or six-spoke alloys, or domed plastic trims on small
  cars and vans, instead of truck rims. Parked cars show their wheels under black arch trims.
- Russian-style tracks (CSAT's armour and the T-55) have cast single-pin links with a guide horn on every
  link, running between twin-ringed sprockets. Western tracks have rubber pads and end connectors, with
  centre guides on the Leopard 2, Warrior and Wiesel.
- Vehicle glass reflects the sky and the sun instead of reading as a flat black panel from above.
- A helicopter's rotor blurs into a soft disc in flight, with a faint ring at its tips and ghost blades
  that no longer flicker. Jets and gunships carry gun-gas and exhaust soot. The NATO Blackfish now wears
  its insignia and serials.

</details>

#### Rotor discs, rusted wrecks and each crew's own kit

A helicopter's rotor reads from above as a soft disc instead of a pale ring; burnt-out hulks and gutted cars turn to rust, ash and soot instead of black shapes; trucks and armour carry their own crew's load and tarps; hulls, bonnets and cabins get edges that catch the light.

![Matched studio views: before on the left, after on the right. A supply helicopter and the Blackfish in flight, a Marshall wreck, a burnt-out car, the Hunter's bonnet, and two Zamak ammo trucks.](changelog/v2.0.1/vehicle-rotors-wrecks-and-kit/comparison.jpg)

<details>
<summary>Explore this change</summary>

- A helicopter's main rotor blurs into a soft, darker disc that you can see from the battle camera, with faint
  blade streaks and a soft edge, instead of a thin pale ring that looked like a selection circle. Tail rotors,
  the Blackfoot's and Orca's ducted fans, drones' rotors and aircraft propellers blur too instead of strobing.
- Burnt-out hulks on the map and gutted cars turn rust-brown with grey ash on their upper faces, scorched
  paint low down, and soot streaking up their sides, instead of featureless black shapes. A gutted car's
  tyres burn down to the wire, and the windows are sooty empty frames. A hulk that catches fire again only
  blackens in patches.
- Each crew stows its own load. Trucks of one kind carry different tarps and stacks of crates, with some
  ammunition already issued. Bags, bedrolls, jerrycans and ammo cans come in mixed colours. Canvas tilts
  differ in shade from truck to truck.
- Roofs, bonnets, consoles and superstructures have chamfered edges that catch the light: the Hunter's and
  Prowler's bonnets, the HEMTT's nose, boat consoles and the patrol ship's and trawler's deckhouses.

</details>

#### Wrecks that look burnt out

A destroyed vehicle now burns out properly: the fire spreads over the whole hull, leaving charred steel, rust and ash, and shot-down helicopters lie crashed and broken.

![The same tank, technical and helicopter, two minutes after they were knocked out, before (top) and after (bottom).](changelog/v2.0.1/vehicle-wrecks/burnt-out.jpg)

<details>
<summary>Explore this change</summary>

- **Burnt out, end to end:** every wreck, from tanks and APCs to trucks, technicals and helicopters, burns out from
  where the fire took hold. Over the best part of a minute the burn creeps across the hull, leaving charred steel,
  rust running down the sides, soot streaks and ash on the tops, with a few islands of blistered paint.
- **Embers:** while it burns, embers glow in the seams around the heart of the fire.
- **What burns away:** tyres burn off and wheeled vehicles sit down on their rims, canvas covers are gone, the grass
  around the wreck is burnt flat and the ground blackened, and torn-off pieces lie round it.
- **Crashed helicopters:** the blades shatter as they hit the ground: stubs at the hub, others snapped and bent into
  the dirt, some flung clear, and the tail rotor is usually gone. A helicopter that spun in lies rolled onto its side
  with its nose dug in; one that autorotated to a heavy landing sits slumped on its belly.

![The same two shoot-downs before (top) and after (bottom): a spin-in and a heavy landing, close up and from the commander's camera.](changelog/v2.0.1/vehicle-wrecks/helicopter-crash.jpg)

</details>

#### Meter boxes, air conditioners and house numbers on the walls

House walls now carry the things real ones do: meter boxes, outside taps, air conditioners, satellite dishes, and by the front door a number, a letterbox and a mat.

![A house from the front corner and a street of houses, before and after](changelog/v2.0.1/wall-fittings/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Services**: about one plain wall in four has a meter cabinet (with the duct its cable comes up in, or a gas box on the ground), an outside tap with a hose coiled beside it, an air conditioner on wall brackets or on a pad at the foot of the wall, or a satellite dish on an arm.
- **At the front door**: most houses have their number on a plate beside the door, many a letterbox, and half a mat on the step.
- Barns get only a meter and a tap. It's all part of the wall it's fixed to, with no collision of its own, so cover and movement are unchanged.

</details>

#### Walls that have seen the war

Town walls carry the marks of the fighting and the weather: bullet strikes, shell hits blown through to the brick, soot over burned-out windows, rain streaks, and windows taped, boarded or sandbagged.

![The same house and street from the same cameras, before and after](changelog/v2.0.1/war-worn-walls/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Bullet strikes**: about one wall in five has taken a burst of fire, flakes of render knocked off round dark holes.
- **Shell hits**: now and then the render is blown off a wall to the brick behind it, scorched round and spattered with strikes.
- **Soot** climbs the wall above the odd window or door where a fire burned inside, fading into the paint.
- **Rain streaks** run down from the ends of many window sills.
- **Windows**: some lived-in houses have taped their glass in crosses, some windows are boarded across, and some have sandbags laid along the sill.
- It's all on the face of the wall: cover, movement and lines of fire are unchanged, and a boarded window still has gaps to see and shoot through.

</details>

#### Roofs that have weathered

Tiled roofs grow moss and lichen, and flat roofs carry rain stains, patched membrane, moss along their parapets and vent pipes, so the town from above looks lived under for years.

![Tiled and flat roofs, and the town from above, before and after](changelog/v2.0.1/weathered-roofs/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Moss and lichen** grow in mottled patches on tiled roofs, mostly on the back slope: dark green where it stays damp, pale yellow-grey where it's dry.
- **Flat roofs** have dark rings where rain stood in the hollows (some green with algae), patches of newer membrane over old leaks, moss along the foot of a parapet, and a vent pipe or two.
- It's all on the roof's surface and fades into it, and roofs are still scenery only.

</details>

#### Layered woodland

Scanned trees, shrubs and undergrowth give woods a more natural shape, with leaf-covered soil, deadwood and small butterflies.

[Watch: A small butterfly flutters above the woodland floor. Six seconds at normal speed, without sound.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.1) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.1/woodland-life/butterflies.mp4))

<details>
<summary>Explore this change</summary>

Broadleaf trees and two mature fir shapes use scanned trunks and branches, with irregular crowns and rooted bases. Shrubs, bracken, nettles and young pines form patches beneath them. Leaf-and-moss soil connects the stand, interrupted by fallen trunks, stumps, stones, loose leaves and small brown mushrooms.

Small tortoiseshell butterflies flutter near the undergrowth in daylight and golden-hour weather. Rain and the Wildlife setting hide them without rearranging the surrounding plants. The new ground details follow the terrain and avoid roads, buildings, water and barren slopes. They add no obstacles or cover, and follow grass quality; the forest soil remains with grass disabled.

![Before above, after below: a generated woodland at eye level (left) and the forest floor (right). Each pair uses the same seed and camera, captured from the parent revision and the updated game.](changelog/v2.0.1/woodland-life/comparison.jpg)

![Weathered wood, bracken and forest soil, young pines and shrubs, and the canopy in golden-hour light.](changelog/v2.0.1/woodland-life/details.jpg)

</details>

### Fixed

#### A faster Windows installer

The Windows installer unpacks the game in seconds instead of sitting on a stuck progress bar for a minute or more. The download is about 4% bigger.

<details>
<summary>Explore this change</summary>

- **Installing** takes seconds: the game is packed in a way that unpacks many times faster.
- **The progress** shown while it copies the game now counts up as it goes.

</details>

#### The graphics benchmark is clear about Time passes

The stationary GPU benchmark now marks Time passes as unmeasured instead of implying that it can price a moving sky while the battle clock is held.

<details>
<summary>Explore this change</summary>

The report still compares the other graphics settings and restores every setting without saving. Time passes is listed separately, with an explanation that its sky relighting, terrain-shadow rebakes and reflection recaptures need an advancing battle clock. This fixes the benchmark's Cinematic coverage check without claiming a zero cost or a new performance measurement.

</details>

#### Heat haze no longer floods the error log

With heat haze on, every vehicle destroyed while burning logged an error every frame for four minutes, thousands a minute, and sent them in error reports. It's quiet now.

<details>
<summary>Explore this change</summary>

- A destroyed vehicle's own fire no longer counts as heat once the vehicle is cleared away: its wreck burns, and shimmers, in its place.
- How the haze looks is unchanged.

</details>

#### Clearer helicopter selections and a better crew pose

A selected helicopter’s footprint follows the ground around the aircraft. At a mortar pit, the crew member’s gloves meet the model.

![The selected Mohawk on its landing pad and the crew member at the mortar pit, from the same cameras before and after.](changelog/v2.0.1/landing-ring-and-crew-pose/comparison.jpg)

#### Meadow grass and bushes stand out again

Open fields show their tall grass tufts and leafy bushes from the battle camera again, instead of looking mown flat.

![Before above, after below: the same seed and camera. Grass tufts and leafy bushes are back in the fields; the undergrowth beneath the trees is unchanged.](changelog/v2.0.1/meadow-grass-visible/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Grass blades in open fields are broad enough to see from a commander's height again.
- Bushes scattered across meadows are full, leafy shrubs again; ferns, nettles, saplings and shrubs under the trees
  are unchanged.

</details>

#### Doors, gear, arches and muzzles that fit

Helicopter gear hangs from the fuselage, every gun shows a dark bore, armoured cars' wheel arches are welded on, and doors, hatches and cranes fit their vehicles.

<details>
<summary>Explore this change</summary>

- Left-hand doors on the BTR, Sochor, MB 4WD, van and every fitted door, and the gear doors of the A-10,
  Wipeout, AC-130 and Blackfish, had their inside face or hinges turned outward; they mirror the right-hand side.
- Deck hatches on the RHIB and the patrol ship lie on the slope instead of sinking one edge into it, and the
  Merkava and Namer glacis access panels are hinged hatches.
- The Offroad and the technical tow on a ball hitch, the civilian 4x4 and truck have painted tow hooks, the
  Stomper's sensor mast leans as it should, and the Angara's Afghanit dischargers are proper launch tubes.
- Helicopter main gear hangs from fittings on the fuselage: the Ghost Hawk's, Black Hawk's, Apache's and
  Kajman's drag beams and shock struts used to end in mid-air beside it.
- Every gun's muzzle shows a dark bore instead of a grey disc, and the Sochor's and Scorcher's muzzle brakes
  read as open.
- The Ifrit's, Qilin's and Typhoon's faceted wheel arches are one band welded to the hull instead of three
  loose planks, the Zamak repair truck's folded crane clears its body's roof, and the Xian's missile tubes
  are a packed launcher on cradles under the stub wing.

</details>

## v2.0.0: Cinematic lighting

*12 November 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v2.0.0)

### New

#### Cinematic lighting

A new Cinematic graphics preset: a sky worked out from real sunlight scattering, shadows from fires and flares, sun shafts, lens flare, eye adaptation and a film look. Close-up shadows are sharper on every preset from Medium up.

![The same camera, seed and moment on Ultra (left) and Cinematic (right): looking into a dawn sun, a night battle round burning wrecks, golden hour; and a tank barrel's shadow close in on High, with adaptive shadows off and on.](changelog/v2.0.0/cinematic-lighting/comparison.jpg)

<details>
<summary>Explore this change</summary>

Pick **Cinematic** at the top of Settings, or turn each part on by itself. Cinematic is everything Ultra has, plus all of this; it's meant for a fast graphics card, screenshots and replays. None of it changes the battle itself: spotting, cover and fire work as before.

- **Adaptive shadows** (Graphics, on from Medium up): the sun's shadows are fitted to the ground the camera can see instead of always reaching 800 m out, so close in they're several times sharper. Costs next to nothing.
- **Shadows from fire and flares** (Graphics): explosions, burning wrecks, illumination flares and street lamps throw moving shadows, the two or six nearest the camera.
- **Physical sky** (Graphics): at golden hour, dawn, dusk and in haze, the sky is worked out from how sunlight scatters in the air: deep blue overhead, a small reddened sun, pink-lit clouds, the earth's shadow rising at dusk. It lights the battlefield too, so shade turns sky-blue while the sunlit side glows.
- **Camera and lens** (Lighting & Look):
  - **Lens flare and glare**: bright lights throw ghosts and a halo through the lens, the hottest ones a thin streak, and light up dust on the glass.
  - **Sun shafts**: light streaming past trees, ridges and smoke that stand against a low sun.
  - **Local exposure**: keeps the detail in deep shade and in bright fire at the same time, as the eye does.
  - **Eye adaptation**: the view dims for a flash and recovers after it, and in the dark colour drains towards a cool grey as night vision takes over.
  - **Film look**: highlights bleed red into the film, and fine detail is sharpened without halos.
- The camera and lens effects and the physical sky aren't in the browser version, whose graphics can't draw them.

</details>

#### Photo mode

F9 holds a solo battle or a replay still, puts the interface away and frees the camera, with a real lens, the light and a film look to set before you take the picture.

![Photo mode over a held moment at Beachhead: the lens focused on the stone house at 22 m, flare, sun shafts, film look and heat haze on](changelog/v2.0.0/photo-mode/panel.jpg)

<details>
<summary>Explore this change</summary>

- **The action holds still** in a solo battle or a replay. In multiplayer the fighting goes on: only your camera
  comes off.
- **A free camera:** WASD fly the way the lens looks, E / Q go up and down, Z / C roll (Backspace levels it), and
  holding a mouse button and dragging looks round. Shift flies faster, Ctrl slower, the wheel zooms. It stays
  above the ground and over the map.
- **The lens:** field of view, where it focuses and how soft the rest falls, as real depth of field (not in the
  browser, whose renderer has none).
- **The light and the film:** exposure, the time of day, a colour grade with its contrast and saturation, vignette
  and grain. The fog of war's shading can come off the ground too.
- **Camera and lens:** lens flare, sun shafts, local exposure, eye adaptation, the film look and heat haze switch on
  and off for the picture alone, whatever your graphics settings have (on the desktop).
- **Space takes the picture** without the panel, at twice the resolution for cleaner edges, as a PNG in the
  game's screenshots folder, and a note says where. In a browser it's downloaded.
- **F2 hides the panel. F9 or Esc puts everything back** as it was, the battle's speed included. Your settings are
  never touched.
- Every key is in **Settings → Controls**, under Photo mode.

![The picture it saved: no panel, drawn at twice the resolution and scaled down](changelog/v2.0.0/photo-mode/picture.jpg)

</details>

#### Command by intent: hand squads to your XO

Select squads or vehicles, press I and give them an intent: hold a sector, take an objective, screen, wait in reserve or ambush a road. Your XO places them, gives their orders, sends them in again when they're knocked back, and reports over the radio.

![Three squads told to take the farmyard: the XO plans a deliberate attack, a base of fire and a flanking assault. The order of battle and the squad card read XO TAKE.](changelog/v2.0.0/command-by-intent/take-objective.jpg)

<details>
<summary>Explore this change</summary>

You don't have to run every squad yourself any more. **I** opens the Delegate page of the orders; pick an intent,
click the place (drag toward the enemy to set the front), and the squads are your XO's to run.

- **Hold sector:** spread across it and dug in; a squad knocked off its piece of the line is put back.
- **Take objective:** a deliberate attack, one squad firing while the others flank, then they consolidate and hold
  it. A failed attack is sent in again, a few times, before the XO reports that it has stalled. A click near a
  town aims at its square.
- **Screen:** a thin line well forward that reports what's coming and falls back a bound at a time when pressed.
- **Reserve:** waits out of the fight and goes to help a squad of yours nearby that's pinned or bleeding, joining
  its attack, then comes back.
- **Ambush:** each squad lays an ambush on the nearest road, springs it, slips away and lays it again.
- **Taking them back:** give a delegated squad any order of your own, or press **Shift + I**, and it's yours again.
  The XO says so on the radio. A squad cut down to a third is sent back to refit and handed back to you.
- On the map each intent shows with an XO tag, its grid and what it's doing; delegated squads carry an XO tab,
  and the order of battle and squad card say what they've been told.
- **AI allies answer your pings.** With an AI commander on your side, "attack here", "defend here" and "need
  support" pings now get up to two of its free squads sent there, and it tells you who's coming (or that nobody is
  free).
- Co-commanders delegate and take back the same way, and every allied player sees the XO's tasks.

![The same platoon told to hold a sector: dug in across it, the sector's forward edge drawn on the ground, and the Delegate page of the orders open.](changelog/v2.0.0/command-by-intent/hold-sector.jpg)

</details>

#### Heat haze

On the Cinematic preset the air shimmers over fires and burning wrecks, over the engines of idling tanks and helicopters, and for a moment round a blast.

[Watch: A tank that has just brewed up burns behind two idling tanks: the air over the wreck and over their engine decks swims, first from the usual battle camera, then close over an engine deck.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/heat-haze/heat-haze.webm))

<details>
<summary>Explore this change</summary>

Turn it on by itself under **Settings > Lighting & Look > Camera and lens > Heat haze**, or pick the **Cinematic** preset.

- **What shimmers:** burning wrecks, buildings, woods and grass fires; the engine decks and exhausts of vehicles with their engines running, harder while they drive; a helicopter's turbines, the haze beaten down once its rotor is up to speed; and briefly round a blast, a tank gun's muzzle and a rocket's back-blast.
- Only what lies behind the hot air is bent: a soldier standing in front of a fire stays sharp, and the sky is left alone.
- Nearer haze bends more, and haze too small to make out from far away isn't drawn.
- With **Reduce motion** on, the air holds still: the view is still bent, but nothing swims.
- It's looks only: spotting, cover and fire work as before. Like the other camera and lens effects, it isn't in the browser version.

</details>

#### Shot-down helicopters fall out of the sky

A helicopter shot down in the air no longer vanishes into a pile of rubble below: it spins in or autorotates to a crash, and its burning wreck lies where it hit.

[Watch: Two Ghost Hawks shot down at 16 m, before (top) and after (bottom), at normal speed. The near one loses its tail rotor and spins in; the far one autorotates to a heavy landing. The yellow lines trace their paths.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/helicopter-crashes/crash.webm))

<details>
<summary>Explore this change</summary>

- **Spinning in:** with the tail rotor or the controls shot away, the helicopter winds up into a spin, rolling and
  pitching as it corkscrews down, and hits hard, still carrying its speed.
- **Autorotation:** with only the engines gone, the pilot glides it down steeply, nose low, then flares just above
  the ground for a heavy landing. More of the troops aboard walk away from this kind of crash.
- **The impact** is a fuel explosion that hurts whoever is underneath and can set the area alight. The burnt-out
  helicopter is left lying where it hit, on its side after a spin-in. Over deep water it ditches and sinks, and the
  survivors swim for shore.
- On the way down it burns and trails smoke, and its rotor runs down.

</details>

#### Houses that look lived in, and lamplight at night

Curtains, blinds and nets hang in the windows, flowers sit on sills, lanterns hang by front doors and aerials stand on roofs. Inside are painted walls, pictures, shelves and rugs, and at dusk and at night lamps glow behind a third of the windows.

![Matched before and after: a house under the same studio camera by day, with its roof off as when your men are inside, and by night; then a house in the town on the same seed and camera.](changelog/v2.0.0/lived-in-houses/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Windows:** drapes drawn to the sides, a blind half down, or nets across the lower panes. Some windows have
  flowers in a box on the sill. Houses still lived in keep their glass.
- **Doors and roofs:** a lantern beside about half the front doors, and a TV aerial on half the pitched roofs,
  lashed to the chimney or standing on the ridge.
- **Inside:** you see the rooms when a roof lifts for the men inside, and in every roofless ruin. They have
  painted walls with a skirting, a radiator under each window, and pictures, a mirror, a clock or a shelf of
  books on the plain walls. Most floors have a rug. Everything hangs flat on the walls or lies flat on the
  floor, so nothing stands where your men take cover.
- **At dusk and at night** a lamp is on behind about a third of the windows. The barracks and research post
  windows glow, and so do the factory's north lights and the door lanterns. Brightest at night, a glimmer on an
  overcast or rainy day, nothing in sunshine. The light changes with Settings > Time of day.

</details>

#### Ride along with the object cameras

Select one vehicle, building or individual soldier and press F10 to cycle through its camera positions. Escape returns to command with the selection intact.

[Watch: The same lift and boat turn from both camera positions. The new views on the right show the gap below the cargo and the wake behind the stern.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/object-cameras/vehicle-quarters.webm))

<details>
<summary>Explore this change</summary>

Every subject offers a rear and aerial view. Vehicles with tracks or wheels have a low running-gear view. Models can also carry cameras on the barrel, beside the roof gun and over the engine deck. Rotorcraft add a cabin-side view. On sling-capable helicopters the sling-load view keeps the aircraft and its cargo in frame. Boats have bow and waterline views. The tanks use the same mounts used in the one-minute ridge film. Change the key in Settings under Controls.

The waterline view follows the wake from the stern quarter. It keeps the horizon level as the boat turns. The sling camera frames the rotor against the sky, with the suspended vehicle and its shadow visible below.

From the cargo door, look down past the landing gear and watch the sling load separate from its shadow. Wheels stop throwing dust once clear of the ground. Spinning rotors show a soft sweep for each blade. On the RHIB, the starboard camera looks past the console toward the other boats.

![Six positions on the ridge. The low track view follows the suspension, the barrel view looks back toward the turret, and the roof camera stays beside the mounted gun.](changelog/v2.0.0/object-cameras/views.jpg)

[Watch: The same lift in both views. On the right the rotor turns against the sky and the Humvee clears its shadow below.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/object-cameras/sling-sky.webm))

</details>

#### Standing orders for squads, soldiers and vehicles

Tell a squad or one soldier to get down or hold their fire, tell a tank what to shoot first, pop a vehicle's smoke yourself, and drop only some of the men a carrier has aboard.

![A squad behind a wall told to keep low and only return fire: the command card shows both orders in force](changelog/v2.0.0/standing-orders/squad-orders.jpg)

<details>
<summary>Explore this change</summary>

- **Stance** (K): auto, prone, crouch or stand, for a whole squad or one soldier you've picked out (Alt + click).
  Told to stay down, men crawl when they move at a walk; a run order still gets them up. A pinned man won't stand
  up whatever he's told, and diving from a grenade or hitting the dirt is still his own call.
- **Fire discipline** (J): fire at will, return fire (only once they or their squad are shot at) or hold fire. Men
  holding their fire throw no grenades and fire no rockets either, but they still fight anyone who gets within
  15 m, and anything you tell them to attack. Squads under either order keep moving past enemies they only see.
- **Vehicles** take the same fire discipline (the crew still fights anything within 22 m), and a **target
  priority** (N): armour first saves the main gun for vehicles, infantry first puts high explosive on men in the
  open.
- **Smoke on call** (T with only vehicles selected): the dischargers fire towards the nearest threat; the card shows
  the salvoes left. The crew still pops smoke by itself when a missile is launched at it.
- **Partial dismount**: drop half the men aboard, or one squad when a carrier holds two. The rest stay in until you
  dismount them (U) or the vehicle moves on and stops again; if it's badly hit, everyone bails out.
- Every order sticks until you change it, through moves and attacks, and the command card shows what's in force.

![An IFV carrying two squads: smoke salvoes left, dismount everyone, half, or one squad, and its fire and target orders](changelog/v2.0.0/standing-orders/vehicle-orders.jpg)

</details>

#### A Field Manual on the website, over the menus' living map

The website sits on the menus' topographic map now. Home always shows the game off, and the new Manual covers every soldier, squad, weapon, vehicle, building, fire mission and upgrade, with the game's figures and 3D models.

![The Field Manual: how the game fights, chapter by chapter, and a way into every catalogue.](changelog/v2.0.0/website-home-and-manual/manual.jpg)

<details>
<summary>Explore this change</summary>

- **Home** replaces The game in the header, and its tour greets everyone. Signed in, your rank, progress and Play sit just under the footage.
- **Manual** replaces Vehicles. Its overview explains how the game fights: command, drills, the two sides, combined arms, building, supply, fire support and the battlefield. Infantry, Vehicles, Buildings, Fire support and Research follow.
- Filter a chapter by kind and by side, search it, and share a link to any entry. The figures are the game's own, with the in-game manual's counted bars.
- Turn over the 3D model of any building, squad, soldier, weapon or fire mission, as well as vehicles. Fire support plays an aircraft's sortie too.
- Every page sits on the menus' living topographic map. It drifts, leans a little after the cursor and ripples where you click. It holds still if you prefer reduced motion.
- Fixed: a page you hadn't opened yet, such as your profile, could fail to load in a tab left open across a website update. That tab now reloads onto the new version.
- Old Vehicles links open the Manual's Vehicles.

![Buildings, squads, soldiers, weapons and fire missions have the game's own figures and 3D model, as vehicles do.](changelog/v2.0.0/website-home-and-manual/buildings.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Website layout comparison at 1600 x 900, the rank guide. Before: the live website on 11 November 2026, on a still picture of the map. After: the same page on the living map, quieter behind the text. Viewport captures, not gameplay comparisons.

![Before: old changelog layout](changelog/v2.0.0/website-home-and-manual/before.jpg)

![After: new changelog layout](changelog/v2.0.0/website-home-and-manual/after.jpg)

</details>

### Improved

#### Ride with the Abrams and T-55A

Ride beside the tracks, look down the barrel or watch through the periscope in a match. Disabled tanks keep their paint and turret bearing as smoke rises from the engine deck.

[Watch: The playable Abrams in an ordinary match. Three in-game F10 mounts show the tracks, periscope and barrel during the same seeded encounter.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/abrams-on-the-ridge/live-match.mp4))

<details>
<summary>Explore this change</summary>

A glancing round rings against the hull. The barrel recoils when the gun fires, and individual tread pads leave prints on soft ground. Select a tank and press F10 to cycle its views.

![The same turn before (left) and after (right), with the ground enlarged below. Separate tread pads press into the soil.](changelog/v2.0.0/abrams-on-the-ridge/track-prints.jpg)

[Watch: The same 2.5 seconds of the knockout in both cuts. On the right, hot folds rise through the engine grille and darken into the plume.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/abrams-on-the-ridge/grille-fire.mp4))

</details>

#### Broken earth at ground impacts

Larger clods of earth tumble with uneven edges as the dust rises around them.

[Watch: The same round lands beyond the wreck. Watch the larger clods above the dust in the previous version on the left and the updated version on the right.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/airborne-soil/ground-impact.webm))

<details>
<summary>Explore this change</summary>

The larger pieces bounce and settle back onto the ground. Their paths vary between recordings.

</details>

#### Hear the jet pass overhead

The engine follows the jet across the scene, and falling bombs carry a separate rush of air into the impact.

[Watch: The same harbour pass plays twice. The updated audio starts at 0:05.8. Listen under the wing for the release, then from the quay for the falling air.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/aircraft-pass-audio/harbour.webm))

<details>
<summary>Explore this change</summary>

Listen from the harbour and the engine grows louder as the aircraft passes, then fades into the distance. From a camera flying beside the jet, its engine stays with it. Close to the aircraft, a short mechanical clack marks each release. Air rushes past the falling bombs until impact.

</details>

#### Battle readouts that read over any ground

The log, fire missions and squad names on the map stay legible over sunlit grass, sand and smoke, and the log no longer slides under the observer's bar.

![The same moments before and after: the message log, the order of battle and the fire missions over bright ground](changelog/v2.0.0/battlefield-legibility/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Darker outlines** round every readout on the battlefield, so small text holds up over bright terrain and smoke.
- **Message times** and **fire mission cooldowns** are drawn a step brighter; cooldowns could all but vanish on grass.
- **Squad names on the map** are a size larger and brighter.
- **Watching a battle**, the message log starts below the observer's bar instead of running underneath it.
- The order of battle's key is shown in a key box, like every other key on screen.

</details>

#### See into the Black Wasp cockpit

Catch the pilot’s helmet through the curved canopy as a Black Wasp flies past.

![The same flypast seen from the same camera. The former canopy is on the left. On the right, the pilot and seat show through the coating.](changelog/v2.0.0/black-wasp-cockpit/canopy.jpg)

<details>
<summary>Explore this change</summary>

The bronze coating catches the light along the rim. Looking down through the canopy reveals the seat back, helmet and visor.

</details>

#### See the water from the stern and bridge

Select a boat and press F10 to reach Stern quarter. The horizon stays level as the hull rolls. On the patrol ship, Bridge roof looks down on boats passing the port rail.

[Watch: The same harbour pass from Waterline on the left and Stern quarter on the right. Watch where the first splash breaks above the cabin.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/boat-stern-camera/harbour.webm))

<details>
<summary>Explore this change</summary>



[Watch: One pass at the same moment. The bow view on the left shows the patrol ship. From the bridge roof on the right, the smaller boat and its wake pass below the rail.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/boat-stern-camera/bridge.webm))

</details>

#### Better-built houses, huts and defences

Houses, huts, sheds and defences now share one set of walls, roofs, windows, doors, fittings and wire. Roofs sit on their walls, gutters and downpipes take the rain, and the town has brick and stone houses among the rendered ones.

![Matched before and after: a house in the town on the same seed and camera, then a house, the barracks and the factory under the same studio camera.](changelog/v2.0.0/building-shared-construction/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Roofs sit on the walls.** The eave walls no longer show through the tiles, and the gable ends no longer
  show along the verges. Pitched roofs have fascias, barge boards, a round ridge, gutters and swan-necked
  downpipes; chimneys have an oversailing course and their pots.
- **Brick and stone houses** stand among the rendered ones. Each house is dressed in its own material:
  concrete sills and lintels on brick, a keystone over stone windows, darker plinths, a band under the eaves.
- **Windows and doors:** framed windows with panes whole, cracked to shards or gone, louvred or boarded
  shutters, door steps, the odd hood over a front door, ledged doors on the barracks, steel doors on bunkers
  and the research post.
- **Military buildings:** the barracks in lapped weatherboard under lapped sheeting, the factory with real
  north lights, a roller shutter and pipes on brackets, the research post in jointed panels with ribbon glazing.
  Masts are guyed, and the factory's flag has a pole.
- **Common things are shared:** flat roofs have coped parapets, scuppers and downpipes. Garden walls have
  saddleback or brick-on-edge copings. The same drums, crates and pallets turn up at FOBs, dumps, barricades,
  caches and the dock. Tents, tarps and nets are pegged out, utility poles carry insulators, and compound
  walls carry barbed wire.
- None of this changes cover, collision or sight lines. House walls build in about the same time as before
  with fewer meshes.

![The shared parts on their own: wall finishes, roofs, windows, doors, shutters, rainwater goods, plant, masts, stores and wire.](changelog/v2.0.0/building-shared-construction/components.jpg)

</details>

#### Cloud shadows fall on everything

The drifting shade of the clouds now darkens soldiers, vehicles, buildings, trees and roads along with the ground, so a tank parked in it no longer stands out sunlit.

[Watch: A cloud's shade drifting over a parked tank and a hamlet, at twice real speed, with the setting off (as before) and on. On, the tank and the walls go into the shade and out of it with the ground.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/cloud-shadows-on-everything/drift.webm))

<details>
<summary>Explore this change</summary>

- **Everything in the shade darkens:** soldiers, tanks and every other vehicle, houses and works, trees, hedges,
  grass, stones, roads and trenches, by as much as the ground beneath them.
- **Only the sunlight goes:** the sky still lights what stands in the shade, so the side of a house that was already
  in its own shadow stays as it was.
- **It moves with the wind**, the same way as the smoke.
- **In the browser** the clouds now shade the ground too (they never did there before), and everything on it.
- **Graphics setting:** *Cloud shadows on everything*, on from the High preset up. Off, only the ground, grass and
  bushes darken, as before.

![The same moment with the new setting off (as before) and on: in the cloud's shade, the tank and the walls of the house now darken with the ground around them.](changelog/v2.0.0/cloud-shadows-on-everything/comparison.jpg)

</details>

#### The field medic moves with the squad

The Coalition medic wears the squad’s textured uniform, with a marked sleeve and an aid pack that move with him.

[Watch: The medic crosses the Sky Hook landing pad beside the squad leader. The previous model is on the left and the updated model is on the right.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/coalition-field-medic/crossing.webm))

<details>
<summary>Explore this change</summary>

Look for the white band on his left arm. His pack follows his shoulders as he walks and crouches.

</details>

#### Coalition riflemen wear their SWAT kit by default

Close-up riflemen now use the character and animations included with Frontline as soon as you start a battle.

![Coalition riflemen in the casualty drill with the bundled SWAT kit](changelog/v2.0.0/default-swat-riflemen/after.jpg)

<details>
<summary>Explore this change</summary>



![The same drill previously used the procedural infantry models](changelog/v2.0.0/default-swat-riflemen/before.jpg)

</details>

#### Water impacts fall back into the harbour

Tall sheets of spray rise beside boats and fall back into the spreading foam.

[Watch: The same harbour pass in both views. On the left the plumes drift out of frame. On the right their tips break apart and fall back around the ship.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/harbour-spray/spray.webm))

<details>
<summary>Explore this change</summary>

The slower spray stays near the surface while the faster sheets rise above it. Watch the water around the patrol ship as the sheets come back down.

Fast boats leave a widening patch of churned water behind their motors. The bow wave starts close to the hull as the boat turns.

[Watch: Watch the stern of the boat crossing the bow. The earlier wake on the left leaves two thin trails. On the right the motors turn up a broadening patch of foam.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/harbour-spray/wake.webm))

[Watch: The same boat from the bridge roof. On the left a straight foam edge leads the bow and a brown disc flashes over the water. On the right the wake builds along the hull and the sea stays visible through the flash.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/harbour-spray/bow-foam.webm))

</details>

#### Helicopters fly like helicopters

Helicopters tilt into every change of speed, bank round turns, climb away from the pad and come down a glide path into a low hover, throwing up dust as they land.

[Watch: The same transport flight from a helipad beside a base, with a change of destination eight seconds in, before (top) and after (bottom), at normal speed. The yellow line traces the flight path, with a drop line to the ground every second.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/helicopter-flight-realism/flight.webm))

<details>
<summary>Explore this change</summary>

- **Tilt first, then speed:** the nose dips before a helicopter picks up speed and comes up into a flare before it
  slows, so you can read what it is about to do. Big transports answer the controls slowly; light scouts snap round.
- **Banked turns:** at speed the nose stays on the flight path and the helicopter banks round the turn. A sharp
  change of course is flown as a tight, slowing turn, not a stop and a pivot in mid-air.
- **Take-off:** the rotor winds up to speed first, then the helicopter lifts into a low hover, noses over and climbs
  away as it gathers speed, instead of rising straight up like a lift.
- **Landing:** it comes down a glide path, slowing all the way, into a low hover over the spot and sets down gently,
  instead of stopping high over the landing zone and sinking straight down.
- **Hovering:** a hovering helicopter hangs slightly nose-up with one side low and drifts gently as the pilot holds
  it, and its downwash throws a ring of dust (or spray over water) when it is low.
- **Sound:** the rotor's beat follows its speed as it winds up, and gets heavier in a hard flare or a steep bank.
- **Sling loads** swing on the cable: they lag behind as the helicopter accelerates and swing forward as it slows.
  The load is lowered from a hover and let go only once it has stopped swinging.
- **Gunships** fly to their firing position nose first, then swing round to face the target.

</details>

#### Military paint wear and material-aware vehicle panels

Military bodies gain clearer camouflage and worn panel edges. Truck canopies now use sewn cloth that sags between supports, with different construction for metal, fabric, rubber and glass.

![After: more distinct camouflage, worn panel edges and cloth fitted between the canopy supports.](changelog/v2.0.0/military-body-panels/zamak-after.jpg)

<details>
<summary>Explore this change</summary>

- Military paint has broken edge rubs, small primer chips and restrained runoff streaks. Aircraft exterior paint is more matte.
- Vehicle camouflage has larger, more distinct colour patches. Civilian clearcoat and uniform camouflage retain their own treatment.
- HEMTT, Zamak and Tempest troop canopies share draped cloth bays with sewn hems. Tied cargo covers also gain perimeter hems.
- Panel construction follows the material: folded edges and fasteners for metal, hems and stitching for fabric, moulded edges for rubber and plastic, and seals for glass.
- These are shared construction and finish improvements; unique vehicle silhouettes remain authored separately.

![Before: the same truck with low-contrast mottling and a rigid canopy shell.](changelog/v2.0.0/military-body-panels/zamak-before.jpg)

![Shared construction examples: folded metal, sewn fabric, moulded rubber and plastic, wood and sealed glass.](changelog/v2.0.0/military-body-panels/panels.jpg)

</details>

#### Mortar crews work the emplacement with both hands

The gunner kneels at the fixed mortar and puts away his carried tube while he works.

[Watch: The same round from the same camera. On the left the carried tube stays on the gunner’s back. On the right he works the single mortar in the pit.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/mortar-crew-kit/crew.webm))

<details>
<summary>Explore this change</summary>

Leaving the pit brings the gunner’s carried kit back into view.

</details>

#### A closer look at the mortar crew

The Coalition mortar specialist wears the squad’s textured kit and keeps his carried equipment on his back as he moves.

[Watch: The same specialist crosses the same sandbags from the same camera. The previous model is on the left and the updated one is on the right.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/mortar-crew-model/crossing.webm))

<details>
<summary>Explore this change</summary>

The carried kit follows the spine through the vault and crouch. On Macs using native OpenGL, squads use the articulated character models so bodies remain visible alongside their equipment.

</details>

#### Clouds and coastal horizons

Open valleys and lower playable hills lead through coastal water to towering distant ranges, cloud banks and ridge mist.

[Watch: A fixed wide view across the valley in daylight, golden hour, rain and night. Native captures joined with short dissolves; these compare existing lighting moods.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/mountain-clouds/native-tour.webm))

<details>
<summary>Explore this change</summary>

Cloud banks sit beyond the playable boundary, adding depth around distant peaks without changing spotting or movement. Their shaded billows and trailing mist follow the scene lighting, including rain and night. Mountains correctly hide clouds behind them, while stronger distant haze leaves the playable foreground clear.

Generated skirmish maps now occupy lower foothills, keeping the valley, roads and settlements visible instead of hiding them behind giant nearby peaks. The really tall mountain range stays in the distance. Mission terrain keeps its existing heights.

Coastal maps continue through a broad water channel to the distant ranges. The seeded shoreline and shallow seabed continue across the map edge without a projecting shelf or straight colour seam, and the ocean continues beyond the terrain backdrop. Inland maps retain their land backdrop.

Choose **Mountain clouds** in Graphics: Off, Low, Medium, High or Ultra. Standard presets select matching detail levels; browsers start at Low. Reduced motion stops the clouds drifting. Higher settings take more samples through each cloud; performance depends on the view and graphics card.

![Matched wide view before and after the shoreline repair: the near coast continues into the scenery without the projecting shelf or straight colour boundary.](changelog/v2.0.0/mountain-clouds/comparison.jpg)

</details>

#### Burning pickups keep their paint beyond the bonnet

When a technical overturns, soot spreads from the engine across the original bodywork.

[Watch: The same pickup and strike from the harbour side. The previous wreck finish is on the left, and the spreading engine soot is on the right.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/pickup-wrecks/roll.webm))

<details>
<summary>Explore this change</summary>

The cab, wheels and bed remain visible around the fire as the wreck settles.

</details>

#### Browse updates one change at a time

Scan a compact release overview, open a change for its lead image or clip, then use Previous and Next to explore the release.

![One change open, with its lead image, a position in the release, and Previous/Next controls. Detailed notes stay optional.](changelog/v2.0.0/readable-release-notes/reader.jpg)

<details>
<summary>Explore this change</summary>

- Choose a release from the archive, then scan its compact titles and one-line summaries.
- Open any change to see its lead image or clip. Thumbnail galleries keep the remaining evidence close without playing every clip at once.
- Previous and Next move through the changes, with keyboard focus following the selection. Open the full details when you want the deeper explanation.
- Existing release and change links continue to work, including links opened from the game.
- Vehicle previews now explain startup failures, including unavailable WebGL, instead of hiding the error behind a loading message. Retry is available without leaving the roster.
- Release download instructions point to the Windows installer and Mac disk image and explain automatic updates.

</details>

<details>
<summary>Compare changelog layouts</summary>

Website layout comparison at 1440 x 1000. Before: the live website on 11 November 2026. After: the revised local page using the same v1.0.13 release content. Viewport captures, not gameplay comparisons.

![Before: old changelog layout](changelog/v2.0.0/readable-release-notes/before.jpg)

![After: new changelog layout](changelog/v2.0.0/readable-release-notes/overview.jpg)

</details>

#### Ride behind the RHIB’s helmsman

Both launches have a driver at the controls. Press F10 on a selected RHIB to look over the helmsman’s right shoulder.

[Watch: The same boats making the same turn. The earlier starboard view is on the left. The new Helm view on the right keeps the driver and the crossing launch in sight.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/rhib-helm/helm.webm))

<details>
<summary>Explore this change</summary>

The driver sits at the starboard console. From the Helm view you can follow the other boat across your bow and pick up its wake as it turns for shore.

</details>

#### Tank tracks follow the crest

Individual shoes wrap around the road wheels as the Abrams, T-55 and Bradley cross uneven ground. Their engines stay audible at idle and the running gear grows louder as the tracks pick up speed.

[Watch: Follow the second Abrams on the same village road. On the right the dust spreads behind both treads and the impressions stay visible through it.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/ridge-duel/track-dust.webm))

<details>
<summary>Explore this change</summary>

The inner and outer tracks travel different distances through a turn. On both tanks, the main barrel slides back into its mount when it fires, while the suspension absorbs the kick. The T-55’s upper run sags between the wheels, and the two tanks have distinct engine notes.

Tracked vehicles stir a low trail of dust as the shoes lift off the road.

![The previous wheel faces and track shoes on the same slope.](changelog/v2.0.0/ridge-duel/before.jpg)

![Stamped road wheels and hinged tread shoes in the same climb.](changelog/v2.0.0/ridge-duel/after.jpg)

</details>

#### Jagged crags on the hills

Bare rock on the hills breaks into knobs, ledges and clefts a few metres deep, so crests are jagged and rock faces have real relief up close.

![The same crags before and after: at golden hour (seed 11) and by day (seed 3).](changelog/v2.0.0/rock-crags/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Steep bare rock now has knobs, ledges and clefts up to a few metres deep, finer than the hills' own shape, so crests break into a jagged line instead of a smooth dome.
- The distant mountains break into crags, ribs and gullies too, and their snowfields lie broken along them instead of in smooth sheets.
- **Alpine haze** (High and above) is lighter, so the far crags, snowfields and woods keep their detail while the ranges still stand apart from the sky. Pale scree gathers below the far crags too.
- Everything uses the same rock: men stand on it, it blocks sight and fire, and shells dig into it where they land.
- Routes over the hills are unchanged: the crags roughen the rock without making new paths impassable.
- Mission maps keep their terrain exactly as before.

</details>

#### Rain-cut gullies on the rock

Steep rock faces, on the hills and the distant mountains, are cut by gullies that run downhill and branch as they gather.

![Before and after: a crag at golden hour, and a distant peak from a low camera (seed 11).](changelog/v2.0.0/rock-gullies/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Steep rock is scored by rain gullies, as real weathered faces are: they run straight downhill on every face and branch where they gather.
- Close up they are a few metres apart; on the distant mountains they are spaced like real ravines and soften with distance.
- This is a change of look only: the ground units stand and fight on is unchanged.

</details>

#### Rolling valleys, carved hills and living meadows

Battlefield valleys roll instead of lying flat, hills climb out of the ground through stony shoulders and branching gullies, and meadows change with the land: lush in hollows and by the water, dry on crests.

![The same views before and after (seed 3, day): the whole valley, a hill above the river, and a rock knob by a pond.](changelog/v2.0.0/rolling-valleys-and-meadows/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **The valley floor rolls.** Gentle rises and dips a few metres high run across the open ground, enough to hide a squad from a distant gun. Roads ride over them; towns, bases, rivers and ponds keep their level ground.
- **Hills look carved, not stamped.** They rise out of the plain on soft aprons, break into spurs and gullies where they meet a road or the shore, and lose the evenly combed flanks they used to have. Rock near and far now shares the same grey stone.
- **Meadows follow the land.** Grass stays lush in hollows, along drainage lines and beside rivers and ponds, and dries to straw on crests and slopes facing the sun. Pastures differ from one field to the next, and the grass tufts grow thicker and greener on damp ground.
- **Stony ground** lies between meadow and crag on hill shoulders, pale talus gathers at the foot of the crags, and rock seen close up keeps its cracks and grain. The muddy patches that slow men down now look like dark rutted soil.
- **Cloud shadows** are cloud-sized now, drifting slowly over the ground, grass and bushes, instead of small dark blotches that spotted every field.
- **Distant woods** grow in broad, ragged stands that climb the mountain gullies and fade into the haze with the slopes they stand on, instead of dark stripes along the far shore.
- Mission maps keep their terrain exactly as before.

</details>

#### Better-built guns, sights, hatches and lights across the roster

Machine guns, cannon, sights, cupolas, hatches, reactive armour, rotor masts, exhausts and lights now share one detailed design per part, used by every vehicle that carries them.

![Matched close-ups: before on the left, after on the right. Abrams and Bradley turrets, Varsuk reactive armour, the Hunter's weapon station, HEMTT fenders and fuel tank, and the Kajman's rotor mast and exhausts.](changelog/v2.0.0/shared-guns-and-turret-fittings/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Machine guns have proper receivers, perforated barrel jackets, carrying handles, spade grips and sealed
  ammunition cans with their belts; cannon have ported muzzle brakes, and miniguns and the A-10's GAU-8
  clamped barrel clusters. Missile tubes have end collars and covers.
- Turret rings are bolted, sight heads have framed windows under armoured visors, commander's cupolas have
  hooded vision blocks, and roof hatches sit on seals with hinges and handles. Reactive armour bricks have
  bolted covers, and tank guns' fume extractors taper onto the barrel.
- Helicopter rotor masts have bolted collars and their turbine exhausts are open, sooty pipes. Aircraft and
  boats show red to port and green to starboard in proper sidelights, with glossy beacons and masthead lights.
- Trucks have beaded, bolted fenders and strapped fuel tanks with filler caps; rolled tarps are strapped.
- Every gun still fires from exactly the same point. Twenty parts are now shared across more than a hundred
  vehicle models, so future improvements to any of them reach the whole roster at once.

</details>

#### More convincing vehicle construction

Truck cabins, tanker bodies, windows, steps and recovery equipment have more fitted detail, with shared construction carrying improvements across related vehicles.

![Matched close-ups: before on the left, after on the right. Cab frames, tanker ends, recovery winches, helicopter glazing and rocket tubes, aircraft intakes, and boat seating.](changelog/v2.0.0/shared-vehicle-construction/construction.jpg)

<details>
<summary>Explore this change</summary>

- Truck cabs gain fitted window surrounds, joined door hardware, raised wipers and gripped boarding treads. Tankers have rounded dished ends, straps and mounting saddles.
- Storage lids, armour skirt attachments, cargo restraints and recovery winches have more distinct construction. Aircraft gain recessed duct faces, hollow rocket tubes and detailed landing struts; boats share improved seats and mooring fittings.
- Thirty construction techniques now share builders across multiple vehicle designs. Some changes are subtle at normal camera distances; shared loft and profile code preserves the existing silhouettes while making later improvements easier.

</details>

#### See the straps holding a sling load

Look down from a helicopter’s cargo door and follow all four straps to the vehicle below.

[Watch: The same Sky Hook crossing, before on the left and after on the right. Watch the gap above the tracked vehicle as it passes over the bridge camera.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/sling-load-straps/bridge.webm))

<details>
<summary>Explore this change</summary>

The cable moves with the helicopter’s belly as it banks. The straps have width and catch the light on the way down to the vehicle body. The suspended vehicle keeps its wheels and tracks still, and its suspension settles as it crosses a bank or bridge.

The cargo-door view follows the vehicle through the helicopter’s turns. When the straps come off, the camera looks back along its original sightline.

[Watch: Watch the Nyx as it swings across the bridge. The older door camera is on the left. The new view follows the hull on the right.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/sling-load-straps/cargo-door.webm))

</details>

#### Trenches dug, used and repaired

Crews dig usable trenches in stages, with sloped entrances, fire steps and rear bays. Bombardment collapses individual sections that engineers can clear again.

[Watch: Engineers excavate a trench, then clear a damaged section. Controlled demonstration at normal simulation speed; damage is applied at 18 seconds.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/trench-realism/digging.webm))

<details>
<summary>Explore this change</summary>

- Construction leaves a shallow, usable ditch before the finished trench. Work remains when crews are interrupted; more workers help only while there is space to dig.
- Open ends slope to the surface, junctions stay connected, and duckboards follow the terrain. Fire steps and occasional supply or resting bays keep the passage clear.
- Uneven spoil, exposed soil and roots, muddy boot marks, supplies and broken timber give the works a lived-in appearance. Shovels lift and throw soil.
- Troops step aside in narrow passages and slow down to climb a high lip. Trench protection also works on elevated terrain.
- Shell damage fills individual sections with earth instead of deleting the trench. Engineers clear them using the existing repair order.
- Digging takes longer than before, scales with length, and is slower through compacted roads. Timber shelters offer modest physical cover, not bunker protection.

The defensive-battle scenario now carries its trench line across both flank emplacements.

![The same trench network before and after: irregular earthwork, fire steps and recessed rear bays.](changelog/v2.0.0/trench-realism/comparison.jpg)

</details>

#### Swaying antennas, real mirrors and hollow gun barrels

Vehicle radio whips gain spring mounts, mirrors gain housings and reflective faces, and major tank and artillery guns gain open muzzles and segmented thermal sleeves.

[Watch: Controlled motion comparison: rigid reference on the left, movement-responsive antenna on the right. Forward, lateral and reverse inputs are followed by settling.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/vehicle-antennas-mirrors-barrels/antenna-motion.webm))

<details>
<summary>Explore this change</summary>

- The core, NATO, CSAT and independent vehicle builders share tapered radio whips with bolted bases, rubber boots and helical springs.
- Ten vehicle families share rear-view mirror construction, including trucks, MRAPs, Humvees and technicals. Mirror glass uses its own reflective finish.
- Nine tank and artillery families share open gun tubes. Family-specific extractors, muzzle sensors and animation pivots remain authored separately; the T-55 retains its unsleeved barrel.
- Small attachments are most visible close up. Fixed fittings reuse the existing material batches. Each moving whip uses one pivot and one material batch, driven by one spring per vehicle; no physics bodies or mirror camera are added.

- Nearby visible antennas trail travel and react to acceleration and braking, then settle when stopped. Distant/hidden antennas skip motion updates.

![Combined before/after: hollow barrel, rear-view mirror and spring-mounted antenna.](changelog/v2.0.0/vehicle-antennas-mirrors-barrels/details.jpg)

![Combined comparison of 19 representative vehicles; before is left and after is right within each pair.](changelog/v2.0.0/vehicle-antennas-mirrors-barrels/vehicles.jpg)

![Shared construction: antenna, mirror face and back, and hollow barrel.](changelog/v2.0.0/vehicle-antennas-mirrors-barrels/components.jpg)

</details>

#### Better-built vehicle gear

Shared vehicle equipment gains formed container shoulders, open chassis rails, forklift-ready pallets, winch housings and more convincing attachment hardware.

![Matched component close-ups: before on the left, after on the right. These shared builders supply the equipment on multiple vehicle designs.](changelog/v2.0.0/vehicle-detail-40/details.jpg)

<details>
<summary>Explore this change</summary>

- Forty refinements improve twenty existing shared assemblies, including seats, storage, mirrors, armour skirts, aircraft gear, rocket pods and marine fittings. Most are close-up details rather than silhouette changes.
- Fuel cans support different body dimensions while keeping their caps, carrying bars and ribs together. Truck frames have open channel sections, and pallets have real gaps for lifting forks.
- Tempest ammunition loads use shared pallets with clearance beneath the folded crane. The tractor shares the hollow exhaust stack while retaining its silencer and rain cap.

</details>

#### Round headlights with a real lens

Round headlights now have a fitted rim, shallow reflector and ribbed lens detail across 19 vehicle families, while keeping their distinctive housings and guards.

![Hunter, Zamak and Qilin close-ups: before on the left, shared headlight detail on the right. Matched camera and lighting.](changelog/v2.0.0/vehicle-round-headlights/comparison.jpg)

<details>
<summary>Explore this change</summary>

- Extends from the Hunter to matching round lamps on trucks, light vehicles and armour, including their variants.
- Preserves protective cages, indicators and older vehicle details such as the T-55's missing infrared lens.
- Most visible up close. These are unlit lamps; this change does not add headlight beams. Wrecks lose the intact optical detail.

</details>

#### Recessed grilles, open exhausts and sewn vehicle stowage

Military trucks gain deeper radiator grilles and hollow exhaust outlets. Shared rubber mudflaps and strapped canvas bags replace simple blocks across vehicle families.

![After: a recessed radiator core behind angled slats, and a soot-lined open exhaust above the cab.](changelog/v2.0.0/vehicle-service-fittings/hemtt-after.jpg)

<details>
<summary>Explore this change</summary>

- HEMTT, Tempest, Zamak and Hunter share radiator construction while retaining their own grille proportions and slat layout.
- HEMTT and Tempest exhausts have rolled rims, soot-lined interiors and lower heat shields.
- HEMTT, Tempest, Hunter, Ifrit and Strider mudflaps gain a curved lower edge, reinforcing ribs and mounting clamps.
- Padded stowage across NATO, CSAT and independent vehicles shares softened canvas shells, sewn welts, straps and buckles. Slammer and Scorcher storage supports become shallow trays so the bags are visible.
- The shared parts join existing material batches and keep their vehicle's animation pivots.

![Before: the same HEMTT cab, camera and lighting on main before this change.](changelog/v2.0.0/vehicle-service-fittings/hemtt-before.jpg)

![After: padded bags and straps are visible on shallow storage trays.](changelog/v2.0.0/vehicle-service-fittings/slammer-after.jpg)

![Before: solid storage blocks conceal the Slammer’s bags.](changelog/v2.0.0/vehicle-service-fittings/slammer-before.jpg)

![Shared builders: framed radiator grille, hollow exhaust, clamped rubber mudflap and padded canvas stowage.](changelog/v2.0.0/vehicle-service-fittings/fittings.jpg)

</details>

#### Stowage baskets, sprockets and guards on vehicles

Vehicle equipment gains open stowage baskets, toothed sprockets, fitted panels and shared construction for aircraft, truck and marine fittings.

![Matched close-ups, before left and after right: Abrams basket and storage, Hunter bumper and light guards, Tigris radar and gun mounts. Small hardware is most visible up close.](changelog/v2.0.0/vehicle-shared-assemblies/comparison.jpg)

<details>
<summary>Explore this change</summary>

Open baskets replace solid walls, radar arrays gain framed apertures, and equipment receives formed edges and attachment hardware. Twenty-two shared construction groups now supply compatible parts across multiple vehicle designs, so later improvements can reach them together.

The pass also moves more doors, windows, grilles, bins, steps, seats and exhausts onto existing shared builders. Specialized shapes retain their own construction; vehicle silhouettes and animation ownership are preserved.

</details>

#### Detailed cans, periscopes, hatches and lights on vehicles

Fuel cans, ammo cans, shackles, smoke tubes, periscopes, hatches, tail lights, lifting eyes and rectangular headlights gain shared detail across the vehicles that use them.

![Jerrycans, sealed ammo cans and tow shackles. Matched construction rigs: before left, after right.](changelog/v2.0.0/vehicle-shared-equipment/stowage-recovery.jpg)

<details>
<summary>Explore this change</summary>

- Fuel cans gain pressed ribs, filler caps and open handles. Sealed ammunition cans gain fitted lids, latches and handles that stay attached when rotated.
- Tow shackles and lifting eyes now have open holes, pins and mounting feet. Smoke tubes have hollow mouths while retaining each vehicle's bank layout.
- Periscopes gain sealed glass and protective lips; closed round hatches gain gaskets, hinge pins and open handles.
- Tail lights and rectangular headlights gain ribbed optical detail. Matching civilian round and fog lamps also use the shared round-headlight construction.
- Vehicle-specific silhouettes, guards, mounts and special equipment are retained. These details are most visible up close; lamps remain unlit, and wrecks lose intact optical surfaces.

![Smoke tubes, periscope heads and closed round hatches. Matched construction rigs: before left, after right.](changelog/v2.0.0/vehicle-shared-equipment/armour-equipment.jpg)

![Tail lights, lifting eyes and rectangular headlights. Matched construction rigs: before left, after right.](changelog/v2.0.0/vehicle-shared-equipment/lights-lifting.jpg)

</details>

#### Weeds, ivy and fallen-in ruins

Weeds grow along the foot of walls and ivy climbs some of them, most often old stone. A ruined house's floor is strewn with its fallen roof: soot, charred rafters, broken tiles, plaster and glass.

![Matched before and after under the same studio camera: a ruined stone house, its roof fallen in on the floor, and a stone house with ivy and weeds.](changelog/v2.0.0/weathered-towns/comparison.jpg)

<details>
<summary>Explore this change</summary>

- **Weeds** tuft along the foot of about half the house walls and garden walls. They stop at doorsteps.
- **Ivy** climbs about one plain house wall in eight, and nearer one in three on stone houses.
- **Ruins:** the roofless houses now look like the roof burned and fell in. You'll see soot where the fire was,
  charred rafters across the floor, broken tiles, lumps of plaster and brick, and broken glass.
- It all lies flat or hugs the walls, so it never stands where your men take cover.

</details>

#### A lighter website, with a link for every Field Manual entry

The website downloads far less: the 3D models wait to be asked for, phones skip the hero video and the Updates page shows small thumbnails. Every Field Manual entry has its own link, with its own preview when shared.

![The Field Manual's 3D models say how big they are before they download. On a phone, Home shows a still and sends the game to your computer.](changelog/v2.0.0/website-lighter-and-shareable/lighter.jpg)

<details>
<summary>Explore this change</summary>

- **3D models wait for you.** The Field Manual's model viewer is the whole game, about 250 MB the first time, so it now waits for Load and says the size. Once you've loaded it on a device, it loads by itself.
- **Phones and tablets** get the hero's still picture instead of 3.4 MB of video, and **Send to my computer** instead of a Windows download they can't use. On a computer, the page draws first and the footage starts once it has loaded.
- **Every page loads about a third less code.** The release notes on Home load as you scroll towards them.
- **The Updates page** lists changes with small thumbnails instead of full-size screenshots: about 4 MB less to open it.
- **Every Field Manual entry has its own address**, such as `/manual/vehicles/tank`. Shared in a chat or found in a search, each page shows its own title, description and picture. The site now has a sitemap, and an address with no page is reported as missing.
- **Battles:** with nobody hosting, you can watch the footage or go and play the AI. The recordings section no longer says it's switched off.
- The leaderboard says when it's early days. The player page no longer jumps as it loads. Headlines read as separate words to screen readers. On a phone, the Manual's chapter tabs show there are more to scroll to.

</details>

### Fixed

#### Ground cover is ready when the camera arrives

Camera cuts and turns show nearby grass, shrubs and scenery on the first frame. The game prepares neighbouring terrain outside the view as you play.

[Watch: The same helicopter pickup from the same camera. Previously (left), bushes filled in during liftoff. The updated view (right) opens with the meadow in place.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/camera-visible-scenery/comparison.webm))

#### Landing boats stay visible at the beach

Follow a landing boat all the way to the beach and watch the squad move ashore. The host and joining players see the same seabed.

[Watch: The same Beachhead landing, seen from the stern. On the left the sand hides the bow and cabin. On the right the boat reaches the waterline and the squad runs up the beach.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/coastal-landings/landing.webm))

<details>
<summary>Explore this change</summary>

Runoff from the hills used to pile sediment into the shallows. The beach now keeps its coastal slope, and the map generator cuts the seabed after the hills are in place.

</details>

#### A fair start on every map, and a way back from behind

Both sides now draw the same supply from HQ whatever the map, a side that falls behind gets help from HQ, and tanks, IFVs and attack helicopters wait for their research as intended.

<details>
<summary>Explore this change</summary>

- **Fair start:** HQ's supply trucks now leave from the first seconds of a battle and run to every FOB once a
  minute, however close it stands to HQ. Before, the first truck could wait two minutes, and on some maps a start
  FOB right next to HQ was fed three times as fast as the enemy's, which often decided the battle.
- **Coming back from behind:** a side holding fewer towns and villages than the enemy gets bigger loads from HQ (a
  quarter more for each one it's behind by, up to three), and the radio tells you when. The side ahead loses
  nothing.
- **Captured supply:** a FOB or town that falls is half burnt by its holders, so taking it gives you half its stock,
  not all of it.
- **Reserves:** HQ also sends a reserve squad now and then to a side outnumbered three to one, not only one down to
  its last few men.
- **Research:** the Battle Tank, IFV and Attack Helicopter (and the Rebels' Old Tank and BTR) need Armoured
  Warfare or Foreign Advisers, like every other tank, IFV and attack helicopter. The AA Technical is still there
  from the start.

</details>

#### Mac updates only when a new version is available

Frontline on Mac no longer downloads the same release again on every launch. New releases still install automatically.

<details>
<summary>Explore this change</summary>

Mac builds use the built-in simulation and do not need the extra simulation library shipped on Windows and Linux. The updater now recognises that, while keeping automatic repair for Windows and Linux installations missing that library.

On Mac, move Frontline out of the disk image into a writable Applications folder so it can replace the app when an update arrives.

</details>

#### Steadier gameplay recordings

Movie recordings now hold their framing when the pointer rests at the edge of the screen. New battles also respect your edge-scrolling preference from the first frame.

#### See which vehicle the helicopter will lift

A sling order now flashes a ring around the load, including on raised landing pads.

![The same pickup order on the Sky Hook landing pad. The updated ring surrounds the Nyx where the player clicked.](changelog/v2.0.0/sling-order-marker/pickup.jpg)

<details>
<summary>Explore this change</summary>

The confirmation follows the ground height and clears the edges of the selected cargo.

</details>

#### Airstrikes follow your drag direction

Click the target, drag to choose the run-in angle, then release: bombing runs, gun runs and recon passes now follow the direction you previewed.

[Watch: Press, drag to rotate the targeting preview, then release to launch the jet along that line. Scripted mouse input in a live observer battle; silent, normal-speed capture.](https://web-production-5a4c1.up.railway.app/changelog/#v2.0.0) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v2.0.0/strike-direction/drag-to-aim.mp4))

<details>
<summary>Explore this change</summary>

The initial click stays the centre of the strike. A click without dragging keeps the default approach. Mortars, artillery and orbiting support still target an area without a directional drag. Right-click or Escape cancels targeting.

</details>

## v1.0.13: Playable character animation playground

*11 November 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.13)

### New

#### Walk a soldier yourself in the animation playground

Walk the SWAT preview over varied terrain, work, reload and inspect every available animation.

![Work with the rifle slung on the playable terrain course](changelog/v1.0.13/character-playground/playground.png)

<details>
<summary>Explore this change</summary>

The local character playground adds WASD movement, running, jump, crouch, prone, firing, reload, grenade throw, F-key work and hit/ragdoll controls. A dropdown previews gameplay actions. The full source-clip and gameplay review screen remains available with saved comments and approval decisions, plus a return button.

Double-click `Character Playground.cmd` in the checkout. This local tool requires the installed SWAT/Mixamo evaluation assets and Godot; it is not included in public game exports. Firing and work exercise animation presentation, not multiplayer combat or construction rules. Vehicle/partner actions in the dropdown are pose previews.

</details>

### Improved

#### Review soldier animations in a viewer

Review every locally installed character clip and the infantry gameplay pose set, with saved approval decisions and notes.

![Source clips and gameplay cases have separate saved approval decisions.](changelog/v1.0.13/animation-review/review.jpg)

<details>
<summary>Explore this change</summary>

The motion review scene includes slow playback, bone and mesh inspection, projectile hits, and a queue of unreviewed animations. Review feedback persists between sessions; changed animation assets need a fresh review.

Comments can also be saved independently, without approving or rejecting an animation.

</details>

#### Sharper blasts with rolling ground dust

Explosions strike with a brief flash, a low rush of dust and a layered crack, rumble and falling grit. Grenades have a shorter report; larger blasts carry more weight.

[Watch: Same gun run, camera and instant. The previous take is above and the revised take below. Listen to the gun report decay. At 2 seconds grass shows between the revised bursts. At 5 seconds the center wreck is burning low while smoke still rises from the outer vehicles.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/blast-impact-and-sound/impact-comparison.webm))

<details>
<summary>Explore this change</summary>

- Neighbouring impacts have different widths, heights and rolling edges. Fuel fires show brighter cores through darker soot.
- Nearby wall faces arrest low dust and leave openings at the ends and above the wall.
- A fast, low dust surge connects the rising cloud to the ground. Smoke fades into terrain and cover instead of ending at a sharp billboard edge.
- Brief flashes remain readable at 30 fps without turning HE into a sustained fireball.
- Reports combine a sharp pressure crack, an irregular low rumble, scattered ground returns and falling grit. Grenades use the shorter report instead of the shell sound.
- Sounds fade cleanly and retain headroom before mixing; the existing master limiter handles overlapping blasts. Dust uses the existing bounded particle pools, and airbursts do not throw up ground dust.

These clips contain real engine audio recorded with the picture. They are controlled effect demonstrations, not combat performance benchmarks. The original PR's other recordings remain available in its rolling-dust entry.

[Watch: Rightmost A-10 target at the same game time. The lower wreck lands once and stays beside its impact mark.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/blast-impact-and-sound/wreck-landing.webm))

[Watch: Sandbag-height view. Compare the low dust behind the middle of the wall at 2 s and 10 s. The upper cloud rises over the bags in both takes.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/blast-impact-and-sound/cover.webm))

[Watch: A shell lands beside a sandbag position. Watch the darker soil spread at ground level and the upper dust drift with the wind. Recorded in the game at 24 fps with sound.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/blast-impact-and-sound/world.webm))

[Watch: After, with sound: grenade at 1 second, HE at 5 seconds and fuel at 9 seconds. Unmute to hear the actual game mix. Controlled range, 30 fps, normal speed.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/blast-impact-and-sound/after.webm))

[Watch: Before this refinement, with sound: the same range, camera, seed and event timing at PR revision 3fced130. Unmute to compare the original reports.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/blast-impact-and-sound/before.webm))

</details>

#### The SWAT soldier comes with the game

The optional SWAT character and its animations now travel with Frontline instead of requiring local asset downloads.

![SWAT and rifle rendered from the runtime bundle in a checkout with no source assets.](changelog/v1.0.13/bundled-infantry/runtime.jpg)

<details>
<summary>Explore this change</summary>

The SWAT character, 262 animation scenes, textures and rifle are bundled as compiled runtime resources. The game and character playground load the same package. Duplicate meshes have been removed from animation clips, and character textures are limited to 2K to keep the download manageable.

</details>

#### Soldiers strike with the rifle and climb ladders

SWAT rifle strikes and watchtower climbing use captured motion, with smoother activity and weapon transitions.

[Watch: Shared gameplay renderer: armed idle, captured rifle strike, recovery, ladder cycle and drawing the rifle again.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/captured-infantry-actions/actions.mp4))

<details>
<summary>Explore this change</summary>

Rifle melee now uses a captured strike timed to the existing hit. Climbing follows the watchtower's ladder over four seconds, followed by a short step onto the platform. The rear railing has an opening for the climber.

Activities blend from the previous pose, and the support hand returns gradually as the rifle leaves its sling.

Eleven additional animation clips are bundled with the optional SWAT character. The single-person carrying family and turning door kick are available in the inspector; they do not replace the game's two-person stretcher or low grenade kicks.

![A soldier follows the watchtower's rear ladder and steps through its platform opening.](changelog/v1.0.13/captured-infantry-actions/ladder.jpg)

![Before: the soldier ascended inside the tower instead of following the ladder. Baseline fixture omits terrain textures.](changelog/v1.0.13/captured-infantry-actions/ladder-before.jpg)

</details>

#### Wounded soldiers limp and stagger

The optional infantry preview uses captured limping and dazed motion, and the playground makes room before lying down near a wall.

[Watch: SWAT limping, dazed recovery and return to armed idle in the shared animation test scene.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/captured-injury-motion/injured.webm))

<details>
<summary>Explore this change</summary>

- With the local injured animation pack installed, wounded soldiers limp and stagger with their rifles slung, then return to an armed idle.
- Activity animations keep progressing while the rifle moves to its sling.
- The playground checks the space needed to go prone and takes a short backward step when a wall is too close. Movement cancels the pending adjustment.
- Imported animation assets remain a local preview requirement.

These archived fixture recordings predate the later foot-plant correction. The separate steadier-foot-plants entry shows that correction. They demonstrate motion and recovery, not multiplayer or frame-rate performance.

[Watch: The playground backs away from a wall, settles, then lowers into prone.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/captured-injury-motion/prone-wall.webm))

</details>

#### Realistic kneeling and crouched grenade throws

The optional imported rifleman uses captured stationary stance changes and a crouched throw.

[Watch: Controlled preview: kneeling, crouched throw, standing, crouched movement and stopping.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/captured-kneel/actions.mp4))

<details>
<summary>Explore this change</summary>

Locally installed rifle stand/kneel clips now supply stationary stance changes. Changes blend from the current pose, including when standing back up. Crouched grenade throws use the captured throwing section while preserving stance legs, the slung rifle and existing grenade visibility timing.

These optional source assets remain local. The recording uses the shared game controller in a controlled fixture; it does not demonstrate battlefield performance, uneven-terrain or multiplayer validation.

![Before: crouched idle using the captured walk phase and contact correction, without the new stance pair.](changelog/v1.0.13/captured-kneel/before.jpg)

![After: stationary captured kneeling pose with rifle grips and foot contacts.](changelog/v1.0.13/captured-kneel/after.jpg)

</details>

#### Realistic crawling and prone actions

The optional imported rifleman uses captured crawling, stops and prone actions.

[Watch: Controlled preview: prone entry, forward and backward crawl, and stops.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/captured-prone/prone.mp4))

<details>
<summary>Explore this change</summary>

Locally installed Mixamo prone clips replace procedural crawling and the frozen prone idle. Crawl playback follows movement speed, backward crawl uses its captured start, stops settle into idle, and a captured recovery returns the rifleman to crouched movement. The new crouch/prone transitions supply entry and recovery. Prone hits use their stance-specific captured reaction; idle and firing keep the support hand on the rifle while it recovers.

The optional assets remain local; installations without them retain the fallback. Prone magazine timing still needs clip-specific calibration. These fixed-step recordings show a controlled animation fixture, not battlefield performance or uneven-terrain validation.

[Watch: Controlled preview: prone firing, reload, grenade throw and kneeling recovery.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/captured-prone/actions.mp4))

</details>

#### Steadier feet and a calmer rifle

The optional SWAT character keeps its planted boots steady, uses a lower rifle hop, and gains captured relaxed idles.

[Watch: Controlled wall fixture: back away at 1 s, plant both boots, then lower into prone. Local SWAT assets; captured at 36b6f0b.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/foot-plants-and-rifle-hop/backstep.webm))

<details>
<summary>Explore this change</summary>

The optional skinned soldier no longer slides its boot toward a new anchor while acquiring a foot plant. Crouch and backstep contacts retain their existing terrain corrections.

With the new local Mixamo clips installed, the playground uses a lower rifle hop with a restrained leg pose, maintained grips and physical landing timing. Standing chat, laugh and arm-stretch idles use captured motion and recover to armed idle. The armed lookout keeps its rifle grips.

These recordings show controlled local fixtures. The source assets remain local evaluation files; this does not bundle them for other installations or certify paired casualty handling, vehicle interactions or every battlefield transition.

![Before: acquiring foot contact pulls the corrected boot toward the source animation.](changelog/v1.0.13/foot-plants-and-rifle-hop/before.jpg)

![After: contact anchors at the corrected boot position. Matched wall-backstep fixture.](changelog/v1.0.13/foot-plants-and-rifle-hop/after.jpg)

[Watch: Three-second playground hop: watch the rifle grips through takeoff and landing. This is not a new battlefield ability.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/foot-plants-and-rifle-hop/jump.webm))

[Watch: Chat 0-7 s, laugh 7-14 s, stretch 14-21 s and armed lookout 21-28 s; each returns to rifle idle.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/foot-plants-and-rifle-hop/idles.webm))

</details>

#### A motion-captured rifleman (preview)

An optional skinned rifleman preview adds captured movement, grounded feet, rifle grips and physical hit reactions. Soldiers make room before going prone beside walls.

[Watch: Archived battle fixture: a server-controlled soldier backs clear of the wall, settles, then lowers into prone. Local imported assets; recorded before the later foot-plant correction.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/infantry-animation/wall-to-prone.webm))

<details>
<summary>Explore this change</summary>

- Soldiers check the space needed to go prone, take a short backward step when possible, settle their feet, then lower themselves. If the rear path is blocked, they stay crouched.
- The optional rifleman preview shares captured movement, terrain foot contacts, rifle grips, reload magazine handling, directional hit reactions and constrained skeletal ragdolls.
- A playable controller and animation inspector support terrain, skeleton inspection and projectile impacts. Tank recoil and impact motion are included in the battle preview.
- Imported characters and animations require separately installed local assets; they are not included in downloads. Other units keep their procedural appearance. This remains a preview, with unfinished activity animations and vehicle interactions.
- With local activity clips installed, riflemen use captured digging and smoking poses, keep their rifle slung, and drop the shovel physically when killed while digging.
- Recorded battles accept the new hit-reaction events, so combat recordings can load and seek correctly.

- The local rifle can be baked into a binary game resource with its textures embedded, preserving weapon grips and magazine handling without loading the original rifle FBX at runtime.
- The SWAT preview now uses a Mixamo source rig and crouch-walk cycle. Its animation viewer also discovers locally installed Rifle 8-Way Locomotion and Pro Rifle packs, plus the prone-to-kneel transition.

![The earlier procedural rifleman](changelog/v1.0.13/infantry-animation/before.jpg)

![The optional imported rifleman after stepping back to clear the wall](changelog/v1.0.13/infantry-animation/after.jpg)

![The optional riflemen moving into cover in an actual battle](changelog/v1.0.13/infantry-animation/movement.jpg)

![A rifleman digs during a sandbag construction order](changelog/v1.0.13/infantry-animation/digging-game.jpg)

![A quiet-sector smoking idle, with the rifle slung](changelog/v1.0.13/infantry-animation/smoking-game.jpg)

![A staged blast demonstrates physical falls and dropped weapons](changelog/v1.0.13/infantry-animation/ragdoll.jpg)

![The SWAT rifleman settles into cover using the Mixamo crouch cycle and baked rifle](changelog/v1.0.13/infantry-animation/mixamo-crouch.png)

</details>

#### Smoother rifle handling between infantry actions

The optional SWAT preview keeps its rifle through free-hand actions and improves reloads, cover aim and low-wall crossings.

![Before: grenade handling carried the rifle with the throwing hand](changelog/v1.0.13/infantry-animation-transitions/before.jpg)

<details>
<summary>Explore this change</summary>

- Rifle stow and draw blend through the existing Mixamo back-reach clip; free-hand actions keep the rifle on the sling instead of hiding it.
- Prone and leaning reloads release the support hand to handle the magazine while preserving the body pose.
- Dive and flinch poses keep the rifle lower, and tall-wall aiming places the visible muzzle farther around the corner.
- Occupied cover positions are excluded from new cover choices.
- Low-wall crossings retain the visual vault until the character clears the obstacle without changing simulation movement timing.

This remains the optional local-asset preview. The procedural vault is not a hand-planted authored vault; vehicle boarding and mounted-weapon reloads are outside this update.

![After: grenade handling frees the working hand and returns to rifle aim](changelog/v1.0.13/infantry-animation-transitions/after.jpg)

![The actual soldier renderer keeps the knees tucked across a low wall](changelog/v1.0.13/infantry-animation-transitions/vault.jpg)

</details>

#### Explosions with rolling dust and lit smoke

Explosion clouds roll and disperse, with sunlight catching their billows. HE throws dark earth; fuel burns through rising smoke. Flares descend under cloth parachutes and leave drifting trails.

[Watch: After: a brief HE flash, thrown earth and thinner dust, followed by a closer view of the real crater. The second shot checks ground marks beside stone cover. Actual terrain, Forward+, 12 seconds, fixed 24 fps, normal speed; silent.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/ground.webm))

<details>
<summary>Explore this change</summary>

The first two clips compare the flash, dust and crater on open ground and beside a stone wall. The camera moves closer after the dust clears. Terrain data already contained craters, but the close-up mesh could stay too coarse to show them. The corrected terrain detail now reveals the bowl and rim. These recordings also perform the terrain-stamping step that earlier visual-only demonstrations omitted.

The following pair shows the earlier cloud-intersection fix at a tank and wall. The full armament showcase below moves from grenade (0:00) to HE (0:04), fuel (0:09), dirt/stone/metal impacts (0:14–0:20), then the night flare (0:20). These are controlled effect demonstrations in the actual battlefield; the matched before/after clips and focused close-ups remain below.

- Grenades have a small, brief flash and fast dark fragments. HE shells throw widening fans of earth, falling clods and dust. Fuel burns through a rising cloud of darker smoke.
- Animated clouds retain their billows as they roll and disperse. Sunlight and sky light shape them, roads produce greyer dust, and wet ground produces a darker, thinner cloud.
- Dust, landing debris and crater marks follow the ground height. Airbursts retain their flash and smoke without throwing earth from midair.
- Explosion clouds meet tank armor and nearby cover with soft intersections instead of revealing a flat, sharply cut sheet. Solid cover in front of the cloud still hides it.
- Scorch and crater marks stay on the ground instead of projecting onto walls or smoke. HE leaves a smaller, lighter stain so the dug bowl and thrown-up rim remain visible.
- Nearby ground now keeps its detailed mesh, restoring visible crater bowls and rims instead of flattening them into distant terrain detail.
- The opening flash appears immediately, followed by thinner dust that disperses sooner. The ground showcase now stamps real craters and holds the aftermath after the cloud clears.
- Illumination flares sway beneath open cloth parachutes, descend with the wind, and leave smoke behind. Their trails stop emitting when the charge burns out and then disperse.
- Tracers light beyond the muzzle and dim with distance. Metal impacts shed small chips alongside sparks; dirt and stone produce their own debris.
- Effects reuse bounded pools and shared debris batches. Transparent areas are trimmed before drawing, and lower effects settings reduce animation work and particle counts.

The cloud animations come from licensed CC0 fluid simulations, with credits and rebuild instructions in the repository. The roughly 110 mm scale is an artistic reference, not a calibrated blast prediction. These silent clips show actual engine output at fixed simulation timing.

![After the dust clears: the detailed terrain mesh shows the dug bowl and raised rim, with a restrained scorch stain.](changelog/v1.0.13/realistic-armament-effects/ground-crater.jpg)

![Before: the shell uses a fiery explosion profile.](changelog/v1.0.13/realistic-armament-effects/before.jpg)

![After: the same shell throws earth and a turbulent dust cloud.](changelog/v1.0.13/realistic-armament-effects/after.jpg)

[Watch: Before: revision 5aad51e with the same current capture fixture, camera, seed and real terrain stamps. Dense dust obscures the flash, the coarse ground mesh flattens the crater, and dark ground marks project onto cover. This is a fresh capture of the previous build.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/ground-before.webm))

[Watch: Earlier intersection fix, before the dust and ground-mark correction: fuel smoke meets tank armor and HE dust meets stone cover without a flat cut through the cloud. Actual battlefield, two matched four-second shots; Forward+, fixed 24 fps, normal speed, silent.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/cover.webm))

[Watch: Before the intersection fix: the cloud is sharply sliced by the tank hull and wall. Same terrain, camera, seed, effects and timing; only the cloud shader is from ee782db.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/cover-before.webm))

[Watch: Full armament showcase, recorded before the cloud-intersection correction: grenade, HE and fuel explosions, tracers striking dirt, stone and a vehicle, then a descending night flare. Real terrain, vegetation and cover throughout. Forward+, 28 seconds, fixed 24 fps, normal speed; silent.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/battlefield.webm))

[Watch: After: a roughly 110 mm HE ground burst in the battlefield, with earth fans, falling clods and a rolling dust cloud. Fixed 24 fps, normal simulation speed.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/world.webm))

[Watch: Before: the same battlefield, seed, camera, lighting and explosion size at revision b3ec859. The former effect starts with a sustained fireball.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/world-before.webm))

[Watch: Close-up: dirt, stone and metal impacts, four seconds each. Real machine-gun flight and impact code at normal speed, without fuel smoke hiding the debris.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/impacts-close.webm))

[Watch: Moonlit controlled close-up: the actual cloth canopy, suspension lines, descent and drifting trail. Fixed 30 fps, Forward+, normal simulation speed.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/flares-close.webm))

[Watch: Earlier effect demonstration, left to right: grenade, HE and fuel. The second half shows machine-gun rounds striking dirt, stone and metal. Ground marks are 10 m apart. Fixed 30 fps.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/armaments.webm))

[Watch: Before: the same controlled range at revision b3ec859, using the former shared explosion effect. Fixed 30 fps.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/before.webm))

[Watch: Earlier effect demonstration, Forward+: a following camera shows the flare's open cloth canopy, suspension lines, sparks and lingering smoke at night.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/flares.webm))

[Watch: Earlier effect demonstration: the same HE burst from a higher RTS camera, with the cloud following the scene's lighting and depth.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/realistic-armament-effects/rts.webm))

</details>

#### Shaped rotor blades and detailed helicopter hubs

Helicopter rotors gain tapered airfoils, matte blades, shaped tips and visible mechanical fittings around their hubs.

![After: separate hinge pins, forked blade grips, pitch links and a stepped swashplate, with matte airfoil blades.](changelog/v1.0.13/shared-helicopter-rotors/hub-after.jpg)

<details>
<summary>Explore this change</summary>

- Conventional, tandem and coaxial helicopter families share shaped blade sections with taper, twist, droop and model-specific swept or paddle tips.
- Leading-edge protection follows the blade shape. Muted tip markings and a dedicated nonmetallic matte finish distinguish blades from metal fittings.
- Exposed tail rotors use the same airfoil construction. Existing blade counts, hub caps, rotor placement and animation pivots remain aircraft-specific.
- The added detail is clearest while stopped or turning slowly. The existing high-speed rotor blur remains in use; enclosed fans and drone propellers keep their specialised construction.

![Before: the same rotor head, camera and lighting, with rectangular blades and simpler root blocks.](changelog/v1.0.13/shared-helicopter-rotors/hub-before.jpg)

</details>

#### Fitted windows, detailed spares and individual track links

Tanks and the ED-1 gain separate track shoes, spare tyres match their running wheels, and parked cars get correctly fitted windows.

![After: individual shoes and hinge pins follow the ED-1's main belts and front flippers.](changelog/v1.0.13/shared-vehicle-components/ed1-after.jpg)

<details>
<summary>Explore this change</summary>

- Tracked families share individual shoes, hinge pins and more detailed road wheels while keeping their own suspension layouts, sprockets and hulls. Steel and rubber-padded tracks remain distinct.
- Military and civilian spare wheels share the rounded tyres and recessed rims used by running wheels. Aircraft wheels keep smooth tyres.
- Window seals, roll cages, frame bars, struts and boat fittings now use common builders, making improvements easier to carry across vehicle variants.
- Existing interiors, faction colours, weapon mounts and distant model fallbacks are retained. Track belts remain static geometry.

![Before: the same ED-1 with solid track shapes, using the same studio and camera settings.](changelog/v1.0.13/shared-vehicle-components/ed1-before.jpg)

![After: the parked saloon has fitted, sealed windows, divided side panes and mirrors.](changelog/v1.0.13/shared-vehicle-components/civilian_0-after.jpg)

![Before: the windscreen tilted away from the body. All five parked-car shapes receive the fitting correction.](changelog/v1.0.13/shared-vehicle-components/civilian_0-before.jpg)

</details>

#### Smoother helicopter skins and detailed truck bodywork

Curved helicopter bodies gain smoother painted skins, while truck families gain pressed panels and fitted vents. Shared finishes distinguish paint, fabric, rubber and exposed metal.

![After: smoother curved skin with fitted panel joins. Camera and lighting match the before view.](changelog/v1.0.13/shared-vehicle-exteriors/heli-after.jpg)

<details>
<summary>Explore this change</summary>

- Curved helicopter fuselages share smoother shading, skin joins and flush fasteners; deliberately angular stealth bodies keep their creases.
- HEMTT, Zamak and Tempest families share pressed door panels and gaskets. Zamak bonnets gain raised louvres.
- Shared surface finishes add photographic relief, weathering and material-specific grain across paint, metal, rubber, plastic, canvas, decks, wood and wrecks. Glass is less rough, with clearer transparent cab panes.
- Fine detail is clearest at close range. Vehicle silhouettes and family-specific parts remain in place.

![Before: broad flat shading across the same helicopter body.](changelog/v1.0.13/shared-vehicle-exteriors/heli-before.jpg)

![After: pressed door panels, fasteners and shaped bonnet louvres, with more textured canvas.](changelog/v1.0.13/shared-vehicle-exteriors/zamak-after.jpg)

![Before: flat door inserts and simple bonnet vent bars.](changelog/v1.0.13/shared-vehicle-exteriors/zamak-before.jpg)

</details>

#### Every support call-in on the range

Watch all 20 call-ins on the same daylight range. The preview camera tracks reconnaissance flights, follows the first falling bomb and cuts from gun runs and orbits to the ground action.

[Watch: F/A-181 Black Wasp II Strike. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/airstrike.webm))

<details>
<summary>Explore this change</summary>

Each video plays the same call-in twice with its game audio. The seed, range, vehicles, scenery and simulation speed match across the takes. Aircraft clips show the opening of each sortie. The longer gun-run and off-map clips include the ground effects.

The aircraft preview previously applied the camera position in the tilted RTS rig’s local coordinates. The corrected camera follows the aircraft in world coordinates. Bombing passes stay with the drop, gun runs and gunships cut to the ground, and reconnaissance flights stay in view.

[Watch: A-149 Gryphon Precision Strike. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/gryphon.webm))

[Watch: UCAV Sentinel Strike. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/sentinel.webm))

[Watch: To-201 Shikra Bomb Run. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/shikra.webm))

[Watch: A-10C Thunderbolt II Gun Run. Before from 0 s, after from 12 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/a10.webm))

[Watch: A-164 Wipeout Gun Run. Before from 0 s, after from 12 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/wipeout.webm))

[Watch: A-143 Buzzard Strafe. Before from 0 s, after from 12 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/buzzard.webm))

[Watch: To-199 Neophron Strafe. Before from 0 s, after from 12 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/neophron.webm))

[Watch: AC-130U Spooky Gunship. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/ac130.webm))

[Watch: V-44X Blackfish Gunship. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/blackfish.webm))

[Watch: MQ-4A Greyhawk Drone. Before from 0 s, after from 16 s. The longer take follows the second arrival.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/greyhawk.webm))

[Watch: Y-32 Xi'an Gunship. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/xian.webm))

[Watch: 155 mm artillery. Before from 0 s, after from 8 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/artillery.webm))

[Watch: Rocket Barrage. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/barrage.webm))

[Watch: Mortar Barrage. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/mortars.webm))

[Watch: Smoke Screen. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/smoke.webm))

[Watch: A-149 Gryphon Recon Pass. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/gryphon_recon.webm))

[Watch: MQ-4A Greyhawk Overwatch. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/greyhawk_watch.webm))

[Watch: Caesar BTT Spotter Flight. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/caesar_spotter.webm))

[Watch: KH-3A Fenghuang Overwatch. Before from 0 s, after from 10 s.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/support-callin-previews/fenghuang_watch.webm))

</details>

### Fixed

#### Steadier rifle grips and crouching

Keep rifle grips through action changes, use matching directional crouch clips, and orbit the character with Alt.

![Before: support-hand placement breaks during winded recovery](changelog/v1.0.13/character-motion-grips/winded-before.png)

<details>
<summary>Explore this change</summary>

The imported-character preview now uses all eight matching crouch directions from the installed Rifle 8-Way Locomotion pack. Direction changes blend gait phases, and planted feet release before a reversing leg overextends. Existing installations without that pack retain the previous crouch cycle.

Rifle recovery keeps both hands within reach and seats the support palm after pose blending, including cook, winded, smother, kick and idle-look transitions. Getting up from prone still releases the supporting hand naturally.

In the local Character Playground, hold Alt and move the mouse to inspect the character from another angle without changing aim or movement direction. The viewing offset remains when Alt is released; Home resets it. Right-drag still turns the character. This preview requires the locally installed evaluation assets.

![Walking, winded recovery and return to firing with the support hand seated on the rifle](changelog/v1.0.13/character-motion-grips/winded-after.jpg)

</details>

#### Rifles clear cover when firing

Skinned infantry use the correct firing pose over barriers, keeping their rifles above the wall and both hands on the weapon.

![Before: the standing animation put the barrel inside a 1.5 metre wall.](changelog/v1.0.13/cover-firing-animation/before.jpg)

<details>
<summary>Explore this change</summary>

Standing and kneeling infantry now retain their cover firing pose instead of reverting to a standing rifle animation. Weapon placement also accounts for the skinned character's arm proportions.

![After: the cover pose lifts the barrel above the wall while retaining both hand grips.](changelog/v1.0.13/cover-firing-animation/after.jpg)

</details>

#### Smoother crawling, throwing and crouching

Reach forward while crawling, keep grenade throws grounded, and settle crouched feet without inverted toes.

[Watch: Controlled shared-renderer sequence: crawl, recover, throw, crouch walk and stop.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/crawl-throw-recovery/recovery.mp4))

<details>
<summary>Explore this change</summary>

The optional imported rifleman now reaches forward with alternating crawl arms and ground-facing palms. Crawling remains procedural; it is not a new captured animation.

Grenade throws use the installed Mixamo toss with the current stance underneath it, and the grenade follows the throwing hand until release. Crouch stops settle the toes and keep knees bending forward. Getting up releases old prone foot anchors.

The video uses fixed-step capture in a controlled preview with actual character translation. It demonstrates these transitions, not full battle performance or every terrain combination.

![Before: the crawl fallback folds the hands behind the shoulders.](changelog/v1.0.13/crawl-throw-recovery/before.jpg)

![After: forward-reaching crawl arms with palms facing the ground.](changelog/v1.0.13/crawl-throw-recovery/after.jpg)

</details>

#### Jumps land when the feet touch down

The character playground keeps the captured jump pose airborne until the character touches down.

[Watch: Controlled playground jump with the shared controller; fixed 30 fps capture.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/jump-landing/jump.mp4))

<details>
<summary>Explore this change</summary>

The installed rifle jump was shorter than the physical jump. Its pose now follows vertical movement, holds through longer falls, and recovers after actual ground contact. This fixes the early return to a walking or standing pose in midair.

Early, normal and delayed landing timing and the playground controls were checked. The recording shows a level-ground playground jump, not a battlefield or multiplayer test.

![Before: the clip fades to standing while the character is still airborne. Frames are 0.1 seconds apart.](changelog/v1.0.13/jump-landing/before.jpg)

![After: the captured pose follows ascent and descent, then blends out after ground contact.](changelog/v1.0.13/jump-landing/after.jpg)

</details>

#### Soldiers climb ladders hand over hand

SWAT climbers plant hands and boots on the tower ladder and step onto the platform before standing.

[Watch: In-game watchtower traversal with rung contacts, upper handholds and a platform transfer.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.13) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.13/ladder-contacts/ladder.mp4))

<details>
<summary>Explore this change</summary>

Climbing now uses the watchtower's rung positions for hand and boot contacts. The final step keeps the climbing pose while transferring onto the platform, then blends into walking once the character is safely inside the opening.

Upper handholds support the final step, and the rifle is drawn more gradually after climbing.

![The climber steps through the platform opening before switching to walking.](changelog/v1.0.13/ladder-contacts/platform.jpg)

![Before: the climb had no rung contact constraints or upper handholds.](changelog/v1.0.13/ladder-contacts/before.jpg)

</details>

## v1.0.12: Mountain battlefields

*10 November 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.12)

### New

#### Mountain battlefields

Seeded snowy mountains, mossy hills and river valleys now surround the towns and roads of standard battles.

![Before: the flat battlefield with the same seed and camera.](changelog/v1.0.12/mountain-battlefields/before.jpg)

<details>
<summary>Explore this change</summary>

- Mountains, hills and valleys generate from the battle seed. Towns, starting bases, roads and river crossings retain usable valley corridors, with forests on lower ground.
- Layered photographic rock, cool shaded gullies and connected snowfields give the mountains an Alpine appearance. Sky visibility and distant ridge shadows are baked into the terrain, updating when the lighting mood changes.
- Fractured bedrock, tilted shelves and weathered ledges break up the mountain faces. Larger photographic slabs catch the light above smaller scree, while snow settles on gentler shelves and leaves steep cliffs exposed. Finer distant silhouettes keep the horizon from looking angular.
- Standard-battle woods grow in denser clusters. Tree bark and foliage share spatial drawing batches while individual trees still burn and fall.
- Alpine rivers have blue-green water. Optional Alpine distance haze separates the mountain ranges, and optional Mountain reflections capture distant terrain in the water without rendering the whole battle twice.
- Troops and vehicles follow the terrain and avoid slopes they cannot climb. Ridges obstruct shots and observation; helicopters clear rising ground and land at the correct elevation.
- Construction checks the whole footprint. Trenches, craters, fires, targeting and the minimap follow the landscape.
- Multiplayer joiners receive the same terrain as the host, and battle recordings preserve it when seeking forward or backward.

Campaign missions retain their existing terrain layout and woodland density so their authored routes and cover remain intact.

![After: fractured mountain belts and denser woods around the town and river valley.](changelog/v1.0.12/mountain-battlefields/after.jpg)

![Looking inland through the coastal valley with Mountain reflections enabled.](changelog/v1.0.12/mountain-battlefields/valley.jpg)

</details>

### Improved

#### Woodland follows the mountain slopes

Greener gullies, contour-following woods and vegetation on mountain ledges replace randomly scattered greenery.

![Before: noise-driven green patches and compact, scattered woods.](changelog/v1.0.12/alpine-habitats/before.jpg)

<details>
<summary>Explore this change</summary>

- Soil cover responds to shelter, slope and aspect, with less arbitrary colour variation across the valleys.
- Open valley ground has fewer isolated random trees; planting favours groves and sheltered mountain pockets.
- Woods spread along contours, and conifers can root on suitable mountain ledges. Exposed ribs and high peaks remain largely bare.
- Scrub favours sheltered bowls, while stones occupy drier and steeper ground. Tree limits do not relax building foundation checks.

![After: greener sheltered ground and woodland following the terrain, with the same seed and camera.](changelog/v1.0.12/alpine-habitats/after.jpg)

![Closer daylight view of conifers on suitable ledges and woodland following the lower slopes.](changelog/v1.0.12/alpine-habitats/detail.jpg)

</details>

#### Mountains with varied, natural shapes

Uneven mountain groups, lower passes and reshaped cliff shoulders replace repetitive ridges, with more varied moss-to-rock transitions.

![Before: distant mountain groups and passes.](changelog/v1.0.12/alpine-massifs/wide-before.jpg)

<details>
<summary>Explore this change</summary>

Distant scenery uses its own seeded height field instead of an equal-height ridge pattern. Floating-point heights and wider slope sampling avoid stepped snow shading. Medium/Far detail uses a finer indexed scenery mesh; Near retains the lighter grid.

Reusable rock forms now have uneven shoulders and irregular drainage cuts before the existing terrain erosion and road grading. These enter the authoritative terrain used by movement, construction and replay. Material coverage also varies with photographic rock relief.

The comparisons use the same seed, lighting and camera controls. The camera follows local ground height, so changed geology can shift its absolute height. Procedural trees and some smooth rock forms still limit realism; these are native game captures, not photographic composites.

Approach informed by [Wargaming's environment workflow](https://wargaming.com/en/news/making_battle_arenas_in_wows/): establish large landforms before surface detail.

![After: distant mountain groups and passes.](changelog/v1.0.12/alpine-massifs/wide-after.jpg)

![Before: cliff shoulders and the valley floor.](changelog/v1.0.12/alpine-massifs/close-before.jpg)

![After: cliff shoulders and the valley floor.](changelog/v1.0.12/alpine-massifs/close-after.jpg)

![Before: close cliff profile.](changelog/v1.0.12/alpine-massifs/detail-before.jpg)

![After: reshaped shoulder and snow shelf; camera follows local terrain.](changelog/v1.0.12/alpine-massifs/detail-after.jpg)

</details>

#### Haze between distant mountain ranges

Optional alpine haze takes on the sky colour and settles lightly into lower valleys.

![Before: shared terrain baseline, identical seed and camera.](changelog/v1.0.12/alpine-perspective/before.jpg)

<details>
<summary>Explore this change</summary>

Uses existing alpine_haze option and engine fog; no new volumetric pass. Disabled/flat-map paths reset both additions. Compatibility may approximate aerial perspective differently.

Technique reference: [research source](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html).

![After: Optional alpine haze takes on the sky colour and settles lightly into lower valleys.](changelog/v1.0.12/alpine-perspective/after.jpg)

![Before: matching closer camera, shared baseline.](changelog/v1.0.12/alpine-perspective/close-before.jpg)

![After: the same closer camera; surface changes remain subtle.](changelog/v1.0.12/alpine-perspective/close-after.jpg)

![Before: focused comparison under matched lighting.](changelog/v1.0.12/alpine-perspective/target-before.jpg)

![After: Watch the tone and separation of the distant ridges in hazy weather.](changelog/v1.0.12/alpine-perspective/target-after.jpg)

</details>

#### Broken stone across mountain faces

Mountain faces gain broken mineral layers, darker weathered seams and uneven pockets of loose stone.

![Before: the previous rock material, with the same seed, golden-hour lighting and camera.](changelog/v1.0.12/alpine-rock-relief/before.jpg)

<details>
<summary>Explore this change</summary>

Cliff materials combine larger elongated fractures with smaller photographic grain.
The detail is baked into the existing material textures, including normals and
occlusion, so it uses no additional terrain texture samples. Tilted mineral beds
break across the faces rather than forming continuous stripes.
Sheltered seams weather darker, while loose stone collects unevenly on gentler
ground and in pockets. These masks reuse existing texture reads.

This improves surface shading; mountain silhouettes and movement limits are unchanged.

![After: interrupted mineral layers and darker weathering break up broad rock faces.](changelog/v1.0.12/alpine-rock-relief/after.jpg)

![Closer daylight view of varied rock surfaces and sheltered stone pockets.](changelog/v1.0.12/alpine-rock-relief/detail.jpg)

</details>

#### Rock faces with depth and greener foothills

Mountain faces gain distinct rock masses, relief-aware moss and snow, and small conifer stands at their feet.

![Previous terrain, seed 3, golden-hour command camera.](changelog/v1.0.12/alpine-surface-detail/before.jpg)

<details>
<summary>Explore this change</summary>

- Rock breaks through moss and snow according to the photographed surface relief. Crevices retain shade and each surface has its own roughness.
- Generated buttresses, bowls and saddles become part of the terrain before weathering and road grading, keeping movement and shots aligned with the landscape.
- Small conifer stands give the foothills a clearer sense of scale while retaining normal tree collision, fire and destruction.
- Offline-packed material maps retain the same texture-sample count; mip filtering reduces distant grain.

![The same seed and camera with shaped rock masses, relief-aware surfaces and foothill conifers.](changelog/v1.0.12/alpine-surface-detail/after.jpg)

</details>

#### More varied mountain surfaces and vegetation

Mineral bands, dry grass, scrub and scattered stones break up the alpine landscape, with vegetation changing as the ground rises.

![Before: the preceding material pass, seed 3 and golden-hour command camera.](changelog/v1.0.12/alpine-variation/before.jpg)

<details>
<summary>Explore this change</summary>

- Rock faces mix broad mineral colours, weathering bands and broken scree. Moss and dry grass vary in smaller patches instead of covering entire slopes evenly.
- Mixed lower woods transition toward conifers and an uneven tree line. Low scrub gives way to scattered stones higher up; snowy summits remain bare.
- Small scrub and stones are passable scenery, grounded individually and batched for rendering. Their seeded placement is shared by multiplayer and recordings.

![After: varied mineral and ground patches with elevation-dependent vegetation.](changelog/v1.0.12/alpine-variation/after.jpg)

![A closer daylight view: low scrub and small stone clusters sit on the terrain beneath mixed woods and conifers.](changelog/v1.0.12/alpine-variation/detail.jpg)

</details>

#### Release notes you can scan, then explore

See what changed at a glance, with a focused visual and expandable detail. The full release history now uses the same clearer presentation.

![After: a short outcome and one lead visual, with original notes and captures under Explore this change.](changelog/v1.0.12/clearer-release-history/overview.jpg)

<details>
<summary>Explore this change</summary>

All 87 published entries now begin with a concise player-facing summary. Archived
images appear directly in the site’s brass-and-ink layout; existing motion clips keep their
playback controls and attribution. Expand **Explore this change** for the original
notes, screenshots and supporting clips. Original release dates and feature claims
are preserved.

Motion is shown with video when recorded evidence exists. Interface changes use
stills; invisible fixes and unrecorded sound or performance changes use text.
Historical screenshots remain historical evidence, and current-build demonstrations
are labelled as such.

The same overview/detail structure is used in the generated repository changelog
and future release notes. Reusable capture stages, media-selection guidance and
an evidence audit make this part of preparing each new change.

The page shares the main site’s condensed headings, thin rules and shadcn/Radix
components. Desktop entries place an explanation beside uncropped media; narrow
screens stack the same content. Supporting notes expand beneath each entry.

Every existing entry includes **Compare changelog layouts**: a separate, collapsed
old/new presentation review. Both views use the same viewport and can be enlarged.
These compare the release-note layout itself, independently of the feature media.

![Before: the same release opens with all supporting screenshots and full notes.](changelog/v1.0.12/clearer-release-history/before.jpg)

![The overview and detail control remain readable on a narrow phone screen. Images open at full size.](changelog/v1.0.12/clearer-release-history/phone.jpg)

![Expand the original notes and supporting gallery without leaving the release.](changelog/v1.0.12/clearer-release-history/details.jpg)

![On phones, the same explanation and uncropped image stack into one readable column.](changelog/v1.0.12/clearer-release-history/phone-entry.jpg)

![Compare changelog layouts opens an entry-specific old/new presentation review, with both captures available at full size.](changelog/v1.0.12/clearer-release-history/layout-review-ui.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it. This entry is new; its content is rendered through both layouts for comparison.

![Before: old changelog layout](changelog/v1.0.12/clearer-release-history/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.12/clearer-release-history/layout-after.jpg)

</details>

#### Weather stains streak down the cliffs

Narrow mineral stains run down exposed cliffs, interrupted by ledges and changes in rock type.

![Before: shared terrain baseline, identical seed and camera.](changelog/v1.0.12/cliff-runoff/before.jpg)

<details>
<summary>Explore this change</summary>

One extra scalar noise read per terrain fragment. This is directional material weathering rather than a hydrology simulation; geometry and traversal do not change.

Technique reference: [research source](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-1-generating-complex-procedural-terrains-using-gpu).

![After: Narrow mineral stains run down exposed cliffs, interrupted by ledges and changes in rock type.](changelog/v1.0.12/cliff-runoff/after.jpg)

![Before: matching closer camera, shared baseline.](changelog/v1.0.12/cliff-runoff/close-before.jpg)

![After: the same closer camera; surface changes remain subtle.](changelog/v1.0.12/cliff-runoff/close-after.jpg)

![Before: focused comparison under matched lighting.](changelog/v1.0.12/cliff-runoff/target-before.jpg)

![After: Watch for narrow dark vertical stains across the lit central face.](changelog/v1.0.12/cliff-runoff/target-after.jpg)

</details>

#### Smoother orders for large formations

Large formation orders take less work, and pointer feedback updates independently of squad counters.

![Cover previews stay aligned at enlarged interface scale while updating independently of squad counters.](changelog/v1.0.12/combat-overlay-refresh/after.jpg)

<details>
<summary>Explore this change</summary>

- Selection boxes, tooltips and order previews update immediately in their own drawing layer, without rebuilding every squad counter as the pointer moves.
- Camera shake keeps the existing status refresh rate. Panning, zooming, selection and commands still refresh the counters immediately.
- Combat and camera shake are unchanged.

- Large formation orders spend less time choosing ground while keeping the same cover choices, spacing and placement order.
- Soldiers spend less time checking ground and trench heights in built-up areas. Distant squads draw more efficiently with the same poses.
- Moving soldiers check visibility more efficiently, preserving the effects of smoke, doors and cover.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.12/combat-overlay-refresh/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.12/combat-overlay-refresh/layout-after.jpg)

</details>

#### Natural coasts, fuller forests and alpine surfaces

Surveyed Alpine ranges, fuller forests and photographed town surfaces give the generated battlefield more natural detail.

[Watch: Native tour of Alpine ranges, coastal forest cover, town surfaces and finer meadow detail. Current PR with animated camera, wind and water; matched before/after stills remain below.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/environment-realism-extended/native-tour.webm))

<details>
<summary>Explore this change</summary>

The ocean keeps detailed waves near the battlefield and uses a coarser surface beyond it.

Hillside woods use varied photographed tree silhouettes and a shared placement/ground-cover mask. Five baked elevations blend as the camera tilts, showing crowns from above and full silhouettes near the horizon. High/Ultra shadows also ground these trees against the hillside. Offline edge correction removes the dark fringe from their canopies.

Snow uses photographed powder at its original two-metre scale, with darker melt edges. Forest floors blend moss and leaf litter beneath the same hillside stands. Detailed surfaces follow the terrain-detail setting; texture arrays keep these layers within the browser renderer's sampler budget.

Distant ridges now shade their valleys and forests with cached terrain lighting. Changing the time of day refreshes that lighting without rebuilding the forest. Standing rainwater stays on gentle ground instead of making cliff faces reflect like puddles.

Surrounding ranges now use real Alpine elevation shapes, composed into varied fictional mountain groups. Lower ridges close the horizon between the peaks. The source data is bundled and processed during map creation; no terrain downloads or extra per-frame material samples are needed.

Town asphalt now separates fine aggregate from broad cracks, repairs and stains. Streets and junctions share the same world-space material, blended in linear light in both renderers. Normal maps follow sloping roads and paving instead of lighting every surface as if it were flat.

Photographic building materials now respect their intended colours. Calibrated roof tiles, concrete, wood and bark retain the scan detail without turning grey roofs cyan or all tiled roofs pale beige.

Driveways now connect to the street through lowered sidewalk crossings with sloping shoulders. Curbs meet the asphalt, and grass stays out of the paved entrance.

Meadow grass and shrubs remain visible on elevated ground, and small decorative stones rest on the actual hillside. Trees and buildings also stay resident when a low camera looks up a high slope. Grass thins below the snow line and stops on bare steep faces instead of leaving stray clumps in unsuitable terrain.

Elevated surfaces retain full height precision, removing the fine stepping that showed through snow and slope shading. Ground-level staining on walls follows the hillside instead of sea level.

Meadows use fine pointed blades over photographed turf, with wetter sheltered soil and drier exposed patches. The clumps retain their previous triangle count. Local height bounds keep distance fading centred on each patch of vegetation, even when much taller mountains surround it.

Low shrubs use smaller photographed branches and grow in seeded patches with open gaps. Their root shading follows each plant rather than its elevation. Distant forest atlases also load correctly in exported builds.

Local games share the scenery batching used by network clients. Returning to already-built scenery reveals it promptly while off-screen buildings retain their combat collision. Batched roofs and other tinted surfaces keep their colours in both renderers, including grey roofs in the browser.

World-space wood, plaster and weathering stay in place when scenery enters a batch. Shrub leaves receive light from both sides without reversing their back-face normals.

Broadleaf crowns have smaller branches and more open gaps at the same triangle count. Photographed foliage uses its own surface detail, with consistent colour and two-sided lighting instead of an extra layer of procedural leaf noise.

Country tracks have varied rut widths, intermittent centre grass and broader worn patches. Their joins to town asphalt use a short broken edge instead of a wide blurred band.

Mountain weathering follows baked downhill catchments. Snow persists in sheltered drainage channels while exposed ribs remain visible; changing the sunlight reuses the same drainage mask.

Rivers continue beyond the battlefield into irregular scenery pools, with matching banks and riverbeds. These distant extensions do not change playable water or navigation.

Browser lighting follows the displaced mountain slopes and softly lights photographed tree canopies while keeping the cheaper vertex-lighting renderer. Rain surrounds the camera with finer streaks; soft splashes follow ground and water height and disappear at distance.

Procedural clouds have smooth edges in both renderers, with subdued moonlit shading at night. Reflected clouds on the sea follow that night lighting instead of retaining their daytime brightness.

![After the extended environment pass: panorama. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-panorama-after.jpg)

![Before the extended environment pass: panorama. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-panorama-before.jpg)

![Before the extended environment pass: town. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-town-before.jpg)

![After the extended environment pass: town. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-town-after.jpg)

![Before the extended environment pass: meadow. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-meadow-before.jpg)

![After the extended environment pass: meadow. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-meadow-after.jpg)

![Before the extended environment pass: forest. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-forest-before.jpg)

![After the extended environment pass: forest. Matched parent-branch and current cameras, seed and lighting.](changelog/v1.0.12/environment-realism-extended/comparison-forest-after.jpg)

![Before: the ocean ends in a square beside the scenery.](changelog/v1.0.12/environment-realism-extended/coast-before.jpg)

![After: distant water follows bays around the mountains. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/coast-after.jpg)

![Before: sparse hillside trees and bare ground, matching close camera.](changelog/v1.0.12/environment-realism-extended/forest-before.jpg)

![After: fuller canopies, connected stands and woodland ground cover, matching close camera.](changelog/v1.0.12/environment-realism-extended/forest-after.jpg)

![Compatibility before: linear ground colours were displayed too dark.](changelog/v1.0.12/environment-realism-extended/compat-before.jpg)

![Compatibility after: corrected material output brings ground and foliage into the same palette.](changelog/v1.0.12/environment-realism-extended/compat-after.jpg)

![Before: smooth white snow on the coastal ridge.](changelog/v1.0.12/environment-realism-extended/snow-before.jpg)

![After: photographed powder, granular relief and dirtier melt edges. Same ridge, seed and camera.](changelog/v1.0.12/environment-realism-extended/snow-after.jpg)

![Before: distant forest stays sunlit below a mountain ridge.](changelog/v1.0.12/environment-realism-extended/lighting-before.jpg)

![After: the ridge shades its valley and forest. Same golden-hour lighting, seed and camera.](changelog/v1.0.12/environment-realism-extended/lighting-after.jpg)

![Before: repeated procedural peaks surround the valley.](changelog/v1.0.12/environment-realism-extended/ranges-before.jpg)

![After: surveyed Alpine ridges form separate mountain groups and lower passes. Same seed, camera and lighting.](changelog/v1.0.12/environment-realism-extended/ranges-after.jpg)

![Before: oversized aggregate makes the asphalt look like coarse gravel.](changelog/v1.0.12/environment-realism-extended/street-before.jpg)

![After: finer photographed aggregate keeps larger cracks and repairs. Same street, seed, lighting and camera.](changelog/v1.0.12/environment-realism-extended/street-after.jpg)

![Before: the photograph overrides the roof colour and leaves concrete yellow.](changelog/v1.0.12/environment-realism-extended/roof-before.jpg)

![After: calibrated terracotta, concrete and wood retain photographed surface detail. Same house and camera.](changelog/v1.0.12/environment-realism-extended/roof-after.jpg)

![Before: beige and cyan roofs dominate the town overview.](changelog/v1.0.12/environment-realism-extended/town-colour-before.jpg)

![After: terracotta and weathered grey roofs remain distinct at command-camera distance. Same town and lighting.](changelog/v1.0.12/environment-realism-extended/town-colour-after.jpg)

![Before: the parking pad stops at grass and a full-height curb.](changelog/v1.0.12/environment-realism-extended/driveway-before.jpg)

![After: a continuous entrance crosses the sidewalk through a lowered curb. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/driveway-after.jpg)

![Before: upright tree silhouettes remain flat when seen from above.](changelog/v1.0.12/environment-realism-extended/canopy-before.jpg)

![After: elevation-aware crowns and hillside shadows give the forest volume. Same seed, lighting and steep camera.](changelog/v1.0.12/environment-realism-extended/canopy-after.jpg)

![Before: rounded height samples leave fine stripes across snow edges.](changelog/v1.0.12/environment-realism-extended/precision-before.jpg)

![After: full-precision slopes keep snow edges smooth. Same terrain, seed and camera.](changelog/v1.0.12/environment-realism-extended/precision-after.jpg)

![Close meadow before: broad ribbon blades and plain ground. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/meadow-before.jpg)

![Close meadow after: fine pointed blades over photographed turf, with variation from soil moisture. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/meadow-after.jpg)

![Low meadow view before: broad ribbon blades and plain ground. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/meadow-wide-before.jpg)

![Low meadow view after: fine pointed blades over photographed turf, with variation from soil moisture. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/meadow-wide-after.jpg)

![Before: oversized branch cards and evenly scattered bushes across the meadow.](changelog/v1.0.12/environment-realism-extended/shrub-before.jpg)

![After: smaller photographed branches form patches with open gaps. Same meadow, seed, lighting and camera.](changelog/v1.0.12/environment-realism-extended/shrub-after.jpg)

![Before: oversized leaf groups close the broadleaf crown.](changelog/v1.0.12/environment-realism-extended/leaves-before.jpg)

![After: smaller branches leave natural gaps, with consistent photographed colour and two-sided lighting. Same tree and camera.](changelog/v1.0.12/environment-realism-extended/leaves-after.jpg)

![Before: broadleaf stands form dense, rounded masses.](changelog/v1.0.12/environment-realism-extended/leaves-wide-before.jpg)

![After: finer open crowns remain readable at stand distance, at the same triangle count. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/leaves-wide-after.jpg)

![Before: the dirt lane fades through a broad blurred band at the town street.](changelog/v1.0.12/environment-realism-extended/lane-join-before.jpg)

![After: a shorter broken asphalt edge separates the surfaces, with patchier wear along the dirt lane. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/lane-join-after.jpg)

![Before: noise-based weathering and elevation-led snow.](changelog/v1.0.12/environment-realism-extended/drainage-before.jpg)

![After: downhill catchments place weathering and retained snow along connected gullies. Same terrain and camera.](changelog/v1.0.12/environment-realism-extended/drainage-after.jpg)

![Before: noise-based weathering and elevation-led snow.](changelog/v1.0.12/environment-realism-extended/snow-channels-before.jpg)

![After: downhill catchments place weathering and retained snow along connected gullies. Same terrain and camera.](changelog/v1.0.12/environment-realism-extended/snow-channels-after.jpg)

![Before: the river ends at a straight battlefield boundary.](changelog/v1.0.12/environment-realism-extended/river-end-before.jpg)

![After: the channel continues into an irregular scenery pool. Same seed, camera and lighting.](changelog/v1.0.12/environment-realism-extended/river-end-after.jpg)

![Before: the river ends at a straight battlefield boundary.](changelog/v1.0.12/environment-realism-extended/river-valley-before.jpg)

![After: the channel continues into an irregular scenery pool. Same seed, camera and lighting.](changelog/v1.0.12/environment-realism-extended/river-valley-after.jpg)

![Before: flat vertex lighting on displaced ridges and dark leaf cards in the browser.](changelog/v1.0.12/environment-realism-extended/browser-forest-before.jpg)

![After: browser lighting follows mountain slopes and softly lights tree canopies.](changelog/v1.0.12/environment-realism-extended/browser-forest-after.jpg)

![Before: the browser lights displaced mountain vertices as flat ground.](changelog/v1.0.12/environment-realism-extended/browser-panorama-before.jpg)

![After: mountain vertex normals follow the displaced terrain. Same browser settings.](changelog/v1.0.12/environment-realism-extended/browser-panorama-after.jpg)

![Before: bright rain streaks and white square splashes.](changelog/v1.0.12/environment-realism-extended/rain-close-before.jpg)

![After: finer streaks and soft splashes that follow the terrain height.](changelog/v1.0.12/environment-realism-extended/rain-close-after.jpg)

![Before: the rain emitter forms a bright patch at the camera target.](changelog/v1.0.12/environment-realism-extended/rain-valley-before.jpg)

![After: rain surrounds the camera and distant splashes fade away.](changelog/v1.0.12/environment-realism-extended/rain-valley-after.jpg)

![Before: block-shaped cloud edges and bright nighttime cloud cover.](changelog/v1.0.12/environment-realism-extended/night-clouds-before.jpg)

![Before: pale cloud reflections cover the sea beneath a dark night sky.](changelog/v1.0.12/environment-realism-extended/night-water-before.jpg)

![After: reflected clouds follow the moonlit sky while direct moon highlights remain. Same seed, camera and mood.](changelog/v1.0.12/environment-realism-extended/night-water-after.jpg)

![After: continuous cloud edges and subdued moonlit cover. Same seed and camera.](changelog/v1.0.12/environment-realism-extended/night-clouds-after.jpg)

[Watch: Before: broad bright streaks and square splashes. Six seconds at fixed 30 fps; silent.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/environment-realism-extended/rain-before.webm))

[Watch: After: finer streaks and soft splashes on terrain and water. Six seconds at fixed 30 fps; silent.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/environment-realism-extended/rain-after.webm))

</details>

#### Cab depth and rounded tyres for the cargo truck

The HEMTT cargo truck now has visible cab interiors, transparent glass, rounded tyre shoulders and draped canvas loads.

![After: seats and dashboard behind glass, rounded tyre shoulders and shaped cloth covers.](changelog/v1.0.12/hemtt-cab-depth/after.jpg)

<details>
<summary>Explore this change</summary>

- The upper cab is open behind its windows, with seats, headrests, dashboard and steering wheel. Transparent panes switch to opaque glass at long distances; wrecks lose the intact panes.
- Rounded rubber sidewalls surround recessed wheel rims. Smaller staggered tread blocks replace the previous broad bars and rotate with the wheels.
- Canvas loads have curved, folded shells and restraints that follow their shape. Painted bumpers and fuel tanks retain a nonmetallic coating.

![Before: the previous detail pass, with identical ground, shadows, camera and lighting.](changelog/v1.0.12/hemtt-cab-depth/before.jpg)

![The rebuilt supply truck in the game's terrain and daylight lighting.](changelog/v1.0.12/hemtt-cab-depth/in-game.jpg)

</details>

#### More readable detail on the HEMTT cargo truck

The cargo truck gains framed windows, wipers, tyre tread and distinct load hardware.

![Cargo truck after: window frames, tyre tread, bed latches and strapped cargo.](changelog/v1.0.12/hemtt-cargo-detail/close-after.jpg)

<details>
<summary>Explore this change</summary>

- Window gaskets, wipers and raised door panels give the cab more definition.
- Tyre lugs change the wheel silhouette; drum hoops, filler caps and load straps distinguish the cargo.
- Step lips and bed hinges carry localized rub marks. The other HEMTT variants retain their existing models while this art direction is evaluated.

![Before: the same truck with the CC0 material pass, under identical lighting.](changelog/v1.0.12/hemtt-cargo-detail/close-before.jpg)

![After at a wider, gameplay-scale studio view.](changelog/v1.0.12/hemtt-cargo-detail/wide-after.jpg)

![Before at the identical wider camera scale.](changelog/v1.0.12/hemtt-cargo-detail/wide-before.jpg)

</details>

#### A real daytime sky over the mountains

Natural cloud forms and a sun-aligned photographic sky replace the plain daylight backdrop.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/photographic-daylight-sky/target-before.jpg)

<details>
<summary>Explore this change</summary>

Daylight uses a bundled 2K CC0 HDR panorama from Poly Haven, rotated to match the sunlight. Its static shader lets Godot cache sky lighting and reflections. Other weather and night moods retain their existing skies. No network download is needed.

[Asset and authors](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) | [CC0 license](https://polyhaven.com/license).

![Revised: target view, matching seed and camera.](changelog/v1.0.12/photographic-daylight-sky/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/photographic-daylight-sky/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/photographic-daylight-sky/wide-after.jpg)

</details>

#### A steadier minimap

Minimap drawing is spread across frames while camera and pointer feedback stays responsive.

![The minimap keeps its detail while its layers take turns updating.](changelog/v1.0.12/progressive-minimap/after.jpg)

<details>
<summary>Explore this change</summary>

- Map details, combat markers, units and co-op markers take turns updating, reducing the work that lands on any one frame.
- The camera wedge and pointer update every frame. Rotating or resizing the minimap keeps all its layers aligned.
- Large-map building checks run in small slices, and soldiers share repeated smoothing calculations without changing their movement.

![Map layers remain aligned when the minimap turns with the camera.](changelog/v1.0.12/progressive-minimap/rotated.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.12/progressive-minimap/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.12/progressive-minimap/layout-after.jpg)

</details>

#### Distant ranges fade into haze

Distant mountain groups lose contrast into sky-coloured haze while nearby ground retains its detail.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-01-aerial/target-before.jpg)

<details>
<summary>Explore this change</summary>

Exponential extinction with sky-coloured in-scattering; a deliberately simplified approximation, not a full atmospheric solver. Uses the existing Alpine haze option.

Research: [primary reference](https://developer.nvidia.com/gpugems/gpugems2/part-ii-shading-lighting-and-shadows/chapter-16-accurate-atmospheric-scattering).

The revision reduces the broad pale wash, delays scattering until beyond nearby terrain, and lets high ridges retain contrast. Approved layer relief and texture-scale changes are retained in this parent branch.

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-01-aerial/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-01-aerial/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-01-aerial/wide-after.jpg)

</details>

#### Rock layers stand out from the cliffs

Rock beds catch light along their ledges instead of appearing only as painted colour bands.

![Before: target view, matching seed and camera.](changelog/v1.0.12/realism-02-strata/target-before.jpg)

<details>
<summary>Explore this change</summary>

Screen-space derivatives perturb normals from the existing tilted bedding field. No displaced collision surface or new texture reads.

Research: [primary reference](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-1-generating-complex-procedural-terrains-using-gpu).

![After: target view, matching seed and camera.](changelog/v1.0.12/realism-02-strata/target-after.jpg)

![Before: wide view, matching seed and camera.](changelog/v1.0.12/realism-02-strata/wide-before.jpg)

![After: wide view, matching seed and camera.](changelog/v1.0.12/realism-02-strata/wide-after.jpg)

</details>

#### Cliffs without repeating patterns

Broad cliff fractures and smaller joint patterns break up recognisable repeated rock tiles.

![Before: target view, matching seed and camera.](changelog/v1.0.12/realism-03-rock-scales/target-before.jpg)

<details>
<summary>Explore this change</summary>

A second triplanar colour/normal scale is blended coherently. Six extra material reads at Medium/Far detail; Near keeps the cheaper original material.

Research: [primary reference](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-1-generating-complex-procedural-terrains-using-gpu).

![After: target view, matching seed and camera.](changelog/v1.0.12/realism-03-rock-scales/target-after.jpg)

![Before: wide view, matching seed and camera.](changelog/v1.0.12/realism-03-rock-scales/wide-before.jpg)

![After: wide view, matching seed and camera.](changelog/v1.0.12/realism-03-rock-scales/wide-after.jpg)

</details>

#### Loose scree at the foot of cliffs

Sheltered lower slopes collect pale loose stone while exposed walls retain darker bedrock.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-04-talus/target-before.jpg)

<details>
<summary>Explore this change</summary>

Uses existing slope, elevation and baked shelter to weight the existing scree photographs. A deposition-inspired material mask, not new sediment simulation.

Research: [primary reference](https://wargaming.com/en/news/making_battle_arenas_in_wows/).

Loose stone collects in broken sheltered pockets, with photographic height detail breaking the deposit edge instead of a pale blanket across every lower slope.

Scree now forms irregular drainage fans instead of repeating yellow bands across distant mountains. Neutral stone coloration, coarse breakup and exposed bedrock interrupt the deposits.

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-04-talus/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-04-talus/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-04-talus/wide-after.jpg)

</details>

#### Wind-shaped snow

Snow shelves gain shallow wind grooves and granular highlights instead of perfectly smooth white surfaces.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-05-snow-surface/target-before.jpg)

<details>
<summary>Explore this change</summary>

Adds derivative-filtered snow surface relief and changes its roughness coherently. The wind-groove approximation extends the existing slope/exposure snow coverage; it does not implement the reference occlusion map.

Research: [primary reference](https://download.nvidia.com/developer/SDK/Individual_Samples/DEMOS/Direct3D9/src/SnowAccumulation/Docs/SnowAccumulation.pdf).

Wind grooves now bend and break at two scales, with subdued granular shading, rather than forming evenly spaced parallel stripes.

Snow collects in connected sheltered shelves with irregular wind-scoured rock windows, broken edges and softer two-scale surface relief.

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-05-snow-surface/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-05-snow-surface/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-05-snow-surface/wide-after.jpg)

</details>

#### Damp streaks down the cliffs

Sheltered runoff channels darken and develop a restrained sheen while exposed rock remains dry.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-06-seepage/target-before.jpg)

<details>
<summary>Explore this change</summary>

Existing runoff/shelter fields drive darkening, roughness and a bounded direct-light lobe. This is persistent seepage styling, not a hydrology simulation.

Research: [primary reference](https://seblagarde.wordpress.com/2013/03/19/water-drop-3a-physically-based-wet-surfaces/).

Compatibility retains damp colour and roughness but skips the extra direct-light sheen to avoid bright faceting.

Seepage follows connected runoff channels with variable shelter, darkening narrow damp areas rather than tinting a whole cliff.

Wet cliffs now show broad connected drainage stains and smaller vertical tributaries, with a darker, cooler surface response that remains visible at normal viewing distances.

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-06-seepage/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-06-seepage/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-06-seepage/wide-after.jpg)

</details>

#### Spruces with ragged branches

Conifers have broken, asymmetric branch silhouettes that read as trees against rock and snow.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-07-spruce-boughs/target-before.jpg)

<details>
<summary>Explore this change</summary>

A shared low-polygon bough mesh replaces each solid cone tier, preserving the existing tree batching, burn state and placement.

Research: [primary reference](https://wargaming.com/en/news/creating_levels/).

Spruce sprays have divided tips and irregular branch lengths, producing fuller foliage with broken edges rather than flat triangular tiers.

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-07-spruce-boughs/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-07-spruce-boughs/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-07-spruce-boughs/wide-after.jpg)

</details>

#### Broken, angular boulders

Stones at the mountain foot have irregular broken faces instead of flattened round primitives.

[Watch: Fractured stones at close range, then the surrounding slope. Native current-PR camera recording; simulation held, wind animated. The matched stills below show before and after.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/realism-08-fractured-stones/native-tour.webm))

<details>
<summary>Explore this change</summary>

A small set of cached seeded faceted meshes replaces decorative pebble spheres. Placement, passability and replicated dressing data stay unchanged.

Research: [primary reference](https://wargaming.com/en/news/creating_levels/).

Natural stones also use a rough granular material instead of the masonry material with mortar joints.

Decorative stones use the bundled rock photograph with triplanar projection, retaining their shared fractured meshes and avoiding flat grey surfaces.

Alpine dressing combines slabs, angular cobbles and smaller fragments in denser, varied clusters. Fine fragments are batched separately and culled at distance; larger stones remain visible.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-08-fractured-stones/target-before.jpg)

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-08-fractured-stones/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-08-fractured-stones/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-08-fractured-stones/wide-after.jpg)

</details>

#### Meadows in patches of dry and lush grass

Connected dry grass and richer moss patches replace evenly green valley floors.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-09-meadow-mosaic/target-before.jpg)

<details>
<summary>Explore this change</summary>

Broad moisture and exposure masks reuse existing world-space noise and shelter, with fine photographic detail retained. No extra scatter or draw calls.

Research: [primary reference](https://wargaming.com/en/news/making_battle_arenas_in_wows/).

Meadow colour follows shelter and aspect more strongly, with quieter dry-grass colour that avoids broad camouflage-like brown blobs.

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-09-meadow-mosaic/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-09-meadow-mosaic/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-09-meadow-mosaic/wide-after.jpg)

</details>

#### Gravel shores in the mountains

Coastal margins transition through exposed gravel and darker wet stone instead of a uniformly sandy strip.

[Watch: A close orbit over gravel, wet margins and exposed sand, followed by coastal context. Native current-PR recording; camera and water animated. Compare the matched stills below.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/realism-10-shore-gravel/native-tour.webm))

<details>
<summary>Explore this change</summary>

The existing shoreline and slope masks select photographic gravel and damp roughness. Water depth, wading and boat navigation remain authoritative and unchanged.

Research: [primary reference](https://seblagarde.wordpress.com/2013/03/19/water-drop-3a-physically-based-wet-surfaces/).

Gravel collects in broken coves and steeper banks, preserving sandy openings instead of tracing a continuous band around the whole coast.

Shorelines now blend neutral gravel, darker washed margins and exposed sand through irregular deposits, with photographic breakup at their edges.

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/realism-10-shore-gravel/target-before.jpg)

![Revised: target view, matching seed and camera.](changelog/v1.0.12/realism-10-shore-gravel/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/realism-10-shore-gravel/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/realism-10-shore-gravel/wide-after.jpg)

</details>

#### Deeper shadows in rock crevices

Sheltered rock crevices receive stronger ambient occlusion while exposed rock stays open to sky light.

![Before: shared terrain baseline, identical seed and camera.](changelog/v1.0.12/rock-occlusion/before.jpg)

<details>
<summary>Explore this change</summary>

No new texture reads. Occlusion affects ambient lighting, with the existing direct-light contribution retained. This is a material approximation, not new ray tracing.

Technique reference: [research source](https://developer.nvidia.com/gpugems/gpugems/part-iii-materials/chapter-17-ambient-occlusion).

![After: Sheltered rock crevices receive stronger ambient occlusion while exposed rock stays open to sky light.](changelog/v1.0.12/rock-occlusion/after.jpg)

![Before: matching closer camera, shared baseline.](changelog/v1.0.12/rock-occlusion/close-before.jpg)

![After: the same closer camera; surface changes remain subtle.](changelog/v1.0.12/rock-occlusion/close-after.jpg)

![Before: focused comparison under matched lighting.](changelog/v1.0.12/rock-occlusion/target-before.jpg)

![After: Watch the shaded recess beside the central rib under diffuse light.](changelog/v1.0.12/rock-occlusion/target-after.jpg)

</details>

#### Cliff faces that don't repeat

World-space texture warping breaks up repeated slab patterns without adding material samples.

![Before: shared terrain baseline, identical seed and camera.](changelog/v1.0.12/rock-warp/before.jpg)

<details>
<summary>Explore this change</summary>

Three additional scalar noise reads per terrain fragment; material reads stay at eighteen. Warping is fixed in world space and shared by colour and normal coordinates.

Technique reference: [research source](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-1-generating-complex-procedural-terrains-using-gpu).

![After: World-space texture warping breaks up repeated slab patterns without adding material samples.](changelog/v1.0.12/rock-warp/after.jpg)

![Before: matching closer camera, shared baseline.](changelog/v1.0.12/rock-warp/close-before.jpg)

![After: the same closer camera; surface changes remain subtle.](changelog/v1.0.12/rock-warp/close-after.jpg)

![Before: focused comparison under matched lighting.](changelog/v1.0.12/rock-warp/target-before.jpg)

![After: Watch the large fracture patterns on the bright central rock rib.](changelog/v1.0.12/rock-warp/target-after.jpg)

</details>

#### Natural snowfields

Wind exposure and rock relief break up snow edges, with cooler compacted snow in sheltered pockets.

![Before: shared terrain baseline, identical seed and camera.](changelog/v1.0.12/snow-deposition/before.jpg)

<details>
<summary>Explore this change</summary>

No new texture reads. Fixed prevailing wind is a visual deposition heuristic, not weather simulation. Authoritative terrain and snowline settings are unchanged.

Technique reference: [research source](https://download.nvidia.com/developer/SDK/Individual_Samples/DEMOS/Direct3D9/src/SnowAccumulation/Docs/SnowAccumulation.pdf).

![After: Wind exposure and rock relief break up snow edges, with cooler compacted snow in sheltered pockets.](changelog/v1.0.12/snow-deposition/after.jpg)

![Before: matching closer camera, shared baseline.](changelog/v1.0.12/snow-deposition/close-before.jpg)

![After: the same closer camera; surface changes remain subtle.](changelog/v1.0.12/snow-deposition/close-after.jpg)

![Before: focused comparison under matched lighting.](changelog/v1.0.12/snow-deposition/target-before.jpg)

![After: Watch the boundary between snow and bare rock on the foreground peak.](changelog/v1.0.12/snow-deposition/target-after.jpg)

</details>

#### More deliberate tank handling

Tank turrets accelerate and settle onto targets, hold their bearing through hull turns, and acquire a steady aim before firing.

[Watch: The tank turns, traverses its turret and advances past the wall. Recorded in the current build, October 2026.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/tank-operation/tank-motion.mp4))

<details>
<summary>Explore this change</summary>

- Tank drivers build into turns rather than instantly changing their turning speed.
- Turrets traverse with acceleration and braking, and return forward by the shortest arc.
- Gunners hold a steady aim briefly before firing, including when switching targets.

![Before: the tank engaging the RPG team.](changelog/v1.0.12/tank-operation/before.jpg)

![After: the same encounter with gradual traverse and deliberate gun laying.](changelog/v1.0.12/tank-operation/after.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.12/tank-operation/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.12/tank-operation/layout-after.jpg)

</details>

#### Safer routes across hills and water

Tracks and wheels choose suitable slopes, and infantry wade through shallows instead of walking underwater.

<details>
<summary>Explore this change</summary>

- Infantry, wheeled vehicles and tracked vehicles use separate terrain limits. Vehicles account for nearby steep ground across their footprint, and supply trucks no longer bypass blocked terrain.
- Routes favour easier ground and roads. Connected areas are calculated when the map loads, and newly opened passages become available without treating separated shores as reachable.
- Soldiers can wade through water up to 55 cm deep. Deeper water is blocked even if an old terrain label calls it shallow; bridge decks remain usable.
- Movement checks the whole step, including dives, separation and vehicle recovery. Old routes cannot carry units through newly blocked ground or deep water.
- Living soldiers stay upright while wading. Spawning and disembarking use safe ground; soldiers stranded by a removed crossing recover to a safe bank.
- Ambush Alley autoplay uses its available mortars against spotted convoy vehicles stopped on the road, so it can finish the ambush under the updated movement rules.

</details>

#### Gardens, paths and worn streets in towns

Scanned materials, weathered roads and leafy canopies give towns and their surrounding hills more natural detail.

[Watch: Native camera tour of photographed town surfaces, door paths and connected plots. Current PR with simulation held; the original stills below provide before/after evidence.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/town-ground-and-frontages/native-tour.webm))

<details>
<summary>Explore this change</summary>

Paving follows the terrain instead of sitting at flat-map height. Street furniture and wire endpoints carry their authoritative elevation into multiplayer and replays. House plots have maintained ground, narrow foundation aprons and routes to actual front or side doors; fences leave pedestrian and driveway gaps and break into short sections. Wild grass and shrubs stay outside maintained plots.

Photographic CC0 asphalt, paving slabs and grass/soil replace the flat procedural surfaces. Real-world texture scale, normal and roughness maps, per-slab wear and broad dry/green patches keep detail readable near houses and across the town. Urban grass clumps are shorter.

Road entrances blend through broken gravel edges; repaired asphalt patches and dark stains interrupt the carriageway. Roofs use aged tile and rough concrete scans, while timber fences have photographed grain and section-to-section weathering. Metal fences show dull paint and rust.

Brick, plaster, bark and country-road gravel also use scanned detail. Concrete driveways differ from paving-slab footpaths, with broad staining across sidewalks and roofs.

Trees, hedges and shrubs have open, photographed leaf and needle silhouettes. Patchy distant forests follow hills outside the battlefield using a small prebaked tree atlas: two triangles per tree, with cliffs, high peaks and coasts kept clear. Set View distance / detail to Near for the lighter view.

![Previous photographic surfaces: matching close camera.](changelog/v1.0.12/town-ground-and-frontages/detail-before.jpg)

![Broken road transitions, stained asphalt and weathered surfaces: matching close camera.](changelog/v1.0.12/town-ground-and-frontages/detail-after.jpg)

![Previous proposal: target view, matching seed and camera.](changelog/v1.0.12/town-ground-and-frontages/target-before.jpg)

![Revised: target view, matching seed and camera.](changelog/v1.0.12/town-ground-and-frontages/target-after.jpg)

![Previous proposal: wide view, matching seed and camera.](changelog/v1.0.12/town-ground-and-frontages/wide-before.jpg)

![Revised: wide view, matching seed and camera.](changelog/v1.0.12/town-ground-and-frontages/wide-after.jpg)

![Previous canopy and bare background slopes: matching panorama.](changelog/v1.0.12/town-ground-and-frontages/forest-before.jpg)

![Photographed canopy and dense background forest patches: matching panorama.](changelog/v1.0.12/town-ground-and-frontages/forest-after.jpg)

</details>

#### Deeper cabs and rounded tyres across more vehicles

Military truck variants and civilian cars gain visible interiors, while shared wheels gain rounded tyres, recessed rims and fitted tread.

![After: the Zamak has an open cab, rounded tyres and a draped cargo cover with fitted restraints.](changelog/v1.0.12/vehicle-detail-rollout/zamak-after.jpg)

<details>
<summary>Explore this change</summary>

- The cab treatment now covers every HEMTT, Zamak and Tempest mission body, plus the Offroad pickup, hatchback and SUV families.
- Rounded tyres and inset rims extend across the shared wheel builders. Road vehicles use finer tread; aircraft tyres stay smooth, and specialised tracked road wheels keep their own construction.
- The Zamak cargo and ammunition loads use the same draped cloth system as the HEMTT. Restraints follow the cover instead of floating over it.
- Glass switches to an opaque fallback at long distances and is removed from wrecks. Wheel detail rotates with the existing wheel pivots.

![Before: the same Zamak, camera, ground and lighting before the detail rollout.](changelog/v1.0.12/vehicle-detail-rollout/zamak-before.jpg)

![The Offroad pickup now has a visible cab interior and rounded road tyres.](changelog/v1.0.12/vehicle-detail-rollout/offroad-after.jpg)

</details>

#### Weight behind the gun

Older tanks, modern armour, aircraft and mounted weapons turn and acquire targets at distinct, deliberate rates. Vehicle and gunship rounds begin at their own barrels.

[Watch: Before / after, real time: the old tank, modern tank and IFV acquire the same target 90 degrees to their right. Older drives take longer to settle.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/vehicle-motion-and-muzzles/tanks-comparison.webm))

<details>
<summary>Explore this change</summary>

- Tank, IFV, anti-aircraft, artillery, light vehicle and helicopter weapons have different traverse rates, with acceleration and braking onto the target.
- Older tank drives take longer to acquire; modern tanks keep a steady firing solution as the hull turns, within the turret motor's available speed.
- Mounted machine guns, mortars and anti-tank posts must lay onto their bearing before firing.
- Tracked hulls build into pivots, wheeled vehicles cannot spin in place while reversing, and heavy-lift helicopters answer more slowly than lighter airframes.
- Vehicle and gunship rounds leave the correct model barrels, including scaled helicopter mounts and each of the gunship's separately positioned guns.

- Boats now have hull-specific cruise speeds, acceleration, engine and helm response, turning circles and astern thrust: quick RHIBs, heavier riverine craft, a deliberate jet patrol ship and a slow steel trawler.

[Watch: Before / after, real time: RHIB, patrol ship and trawler receive six seconds of full ahead, four seconds hard right, then a stop order. Course dots show the different turns.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/vehicle-motion-and-muzzles/boats-comparison.webm))

[Watch: Before / after launch-origin visualization: coloured pulses mark the actual 25, 40 and 105 mm launch points. Each gun now starts at its own barrel instead of below the fuselage.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/vehicle-motion-and-muzzles/aircraft-comparison.webm))

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.12/vehicle-motion-and-muzzles/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.12/vehicle-motion-and-muzzles/layout-after.jpg)

</details>

#### Distinct surfaces across the vehicle roster

Armor, aircraft, civilian vehicles and boats now have distinct finishes, finer texture detail and wear that stays attached as they move.

![Civilian paint after: fine surface detail replaces the oversized wear patches.](changelog/v1.0.12/vehicle-surface-library/hatchback-after.jpg)

<details>
<summary>Explore this change</summary>

- Matte armor paint, smoother aircraft coatings, civilian clearcoat, rubber tyres, canvas covers and exposed metal now respond differently to light.
- Large blotches on civilian bodywork give way to fine surface texture and restrained wear. Boat walking decks have a rough nonslip finish.
- Camouflage, wear and lower-body dirt stay on the vehicle when it moves or climbs. Faction colors are preserved.
- The water scooter’s curved hood no longer produces invalid surface normals.

- CC0 coating, rubber, fabric and metal textures now feed the shared finishes. Painted cargo drums lose their bare-metal sparkle, the RHIB has a treaded deck, and worn trawler fittings have localized corrosion.

![Before: the same hatchback, camera, seed and lighting.](changelog/v1.0.12/vehicle-surface-library/hatchback-before.jpg)

![Armor after: matte coatings, finer relief and distinct rubber and metal.](changelog/v1.0.12/vehicle-surface-library/tank-after.jpg)

![Before: the same tank, camera, seed and lighting.](changelog/v1.0.12/vehicle-surface-library/tank-before.jpg)

![Shared finishes under the same lighting: coatings, rubber, canvas, metal, glass and nonslip.](changelog/v1.0.12/vehicle-surface-library/surface-swatches.jpg)

</details>

### Fixed

#### Softer beaches and rolling surf

Fine gravel fades into beach sand, and breakers roll toward shore without a sharp ribbon across the water.

[Watch: Six seconds of matched native motion: before on the left, after on the right. Watch the offshore crease disappear.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.12) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.12/shoreline-blending/comparison.mp4))

<details>
<summary>Explore this change</summary>

Beach gravel now uses fine photographed grains in broad, feathered deposits instead of large mountain-rock chips. Coastal foam breaks into patches and shallow water fades more gently over the sand.

The surf's repeating shape now joins smoothly between waves, removing the hard crease across the water. These are surface changes; water depths and routes remain the same.

![Before: oversized gray chips and a sharp offshore wave crease.](changelog/v1.0.12/shoreline-blending/waterline-before.jpg)

![After: fine warm grains, softer water contact and a continuous breaker.](changelog/v1.0.12/shoreline-blending/waterline-after.jpg)

![Before, at town viewing distance.](changelog/v1.0.12/shoreline-blending/town-before.jpg)

![After, with the same town, camera and lighting.](changelog/v1.0.12/shoreline-blending/town-after.jpg)

</details>

## v1.0.11: Watch battles and revisit the action

*28 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.11)

### New

#### Watch battles and revisit the action

Watch public battles in the browser and revisit saved action with camera and timeline controls.

![A recorded test battle running in the browser, with the game's own camera and a seekable timeline.](changelog/v1.0.11/battle-viewer/browser.jpg)

<details>
<summary>Explore this change</summary>

Watch public battles in the browser, or revisit saved battles with camera controls and a seekable timeline.

Public battles can now broadcast to a browser viewer, using Frontline's own
3D battlefield. Open **Battles → Watch** on the website, move the camera, or
let the observer camera follow the fighting. Public broadcasts aim to stay only a few seconds behind the players; password-protected and unlisted battles stay private.

The host also saves a replay locally. Open **Replays** in the desktop menu and
choose a recording folder to watch it again, pause, change speed, or drag the
timeline back to an earlier moment. Public recordings remain available on the
website for seven days when the server's recording storage is enabled.

Saved replays load fully before playback starts. Loading progress and all replay
controls, including the scrubber, live inside the game itself.

These are host recordings, not independently verified results. Recordings made
before this feature cannot be reconstructed from an old after-action report.

The browser battlefield fills the available window, keeping the FPS meter clear of the site header. Replay controls use the desktop Signal interface and sit beside the minimap, with the director caption above the timeline.

![Find recordings from the Battles page. The 3D viewer works best on a desktop.](changelog/v1.0.11/battle-viewer/mobile.jpg)

![Saved replays load completely before playback, with progress and controls inside the game.](changelog/v1.0.11/battle-viewer/loading.jpg)

![The fitted browser player keeps the FPS meter visible and integrates replay controls beside the desktop minimap.](changelog/v1.0.11/battle-viewer/fitted.png)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/battle-viewer/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/battle-viewer/layout-after.jpg)

</details>

#### Inspect vehicles on the website

Inspect vehicle models on the website with rotation and zoom controls.

![Browse the roster and inspect the game's vehicle models on the website.](changelog/v1.0.11/website-field-manual/desktop.jpg)

<details>
<summary>Explore this change</summary>

Explore vehicles directly on the website, with an interactive model preview using the Field Manual's models, lighting, rotation and zoom.

- Search vehicles by name, faction or role and filter by availability.
- Switch vehicles without restarting the 3D viewer. Compressed browser assets reduce the first download.
- Inspect models in a new slate survey bay, with a fading grid, warm corner markings and clearer lighting, shared by the website and the in-game Field Manual.
- Quiet digital interference occasionally passes through the survey grid; reduced-motion settings keep it still.
- Watch armed support aircraft perform their real gun run, bombing pass or orbit in the embedded training range. Replay resets the aircraft and targets without rebuilding the range; return to model inspection at any time.
- Select a vehicle to inspect its 3D model directly beside the roster. Drag to turn it, scroll to zoom, or use the camera buttons with a keyboard. The page uses the site's familiar styling around the game's own model stage.

![The in-game Field Manual shares the new slate survey bay and model lighting.](changelog/v1.0.11/website-field-manual/manual.jpg)

![Watch the aircraft's actual attack sequence in a training range inside the page.](changelog/v1.0.11/website-field-manual/gun-run.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/website-field-manual/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/website-field-manual/layout-after.jpg)

</details>

### Improved

#### Smoother busy battles

Busy battles spend less time maintaining routes and rebuilding animated combat markers.

<details>
<summary>Explore this change</summary>

Pathfinding spends less time maintaining its cache, and animated combat markers reuse their geometry.

- Long routes no longer scan the entire local navigation cache when replacing an old entry.
- Combat markers keep the same pulsing, rotating shape with less work per frame.

These changes reduce specific costs; they do not establish 60 FPS support for 500-unit battles on large maps.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/battle-hotpaths/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/battle-hotpaths/layout-after.jpg)

</details>

#### Large battles waste less effort

Large battles avoid repeated scenery and visibility work while keeping the battlefield responsive.

![After: the same map and camera, with visibility-aware rendering and native routes. Combat evolves independently between runs.](changelog/v1.0.11/battle-work-budget/after.png)

<details>
<summary>Explore this change</summary>

Scenery follows the camera's view, and soldiers avoid repeating sight checks against unchanged walls.

- Scenery loads around what the camera can see, including a margin for roofs and screen edges.
- Large maps store navigation cells compactly, saving about 1.25 GiB across the two 3 km land grids.
- Replay recording reuses unchanged scenery and encodes completed chunks in the background to reduce battle stalls.
- Formation planning reuses nearby cover checks while retaining the same selected positions.
- Native path search skips intermediate cost nodes while retaining terrain and danger costs.
- Soldiers reuse confirmed obstruction by an unchanged wall. Opening a door or changing the blocking geometry immediately requires a fresh check; smoke remains live.

- Distant soldiers outside the camera view no longer rebuild render batches.
- Tactical symbols retain their image between 15 Hz updates while the camera and pointer are still; camera movement and input refresh them immediately.

Large-map performance is still being measured. These changes do not establish 60 FPS support for 500-unit battles.

![Before: the generated 3 km battlefield at command zoom.](changelog/v1.0.11/battle-work-budget/before.png)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/battle-work-budget/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/battle-work-budget/layout-after.jpg)

</details>

#### See the troops you command

See troops and terrain more clearly through lighter haze and translucent battlefield markers.

![After: thinner haze, transparent symbols and quieter commander markers leave the troops visible.](changelog/v1.0.11/clearer-battlefield/battlefield-after.jpg)

<details>
<summary>Explore this change</summary>

Lighter atmospheric haze and translucent battlefield markers keep soldiers, vehicles and terrain readable, even when zoomed out.

- Atmospheric haze is much lighter in every weather preset and continues thinning as the camera pulls back. Fog of war, enemy visibility and combat smoke are unchanged.
- Squad and vehicle symbols are translucent outlines over the battlefield. Solid counters remain in the tactical map, minimap and roster.
- Squad symbols fade in with distance instead of stacking over nearby soldiers. Individual status icons lose their opaque backplates, and squad-strength pips replace overlapping per-soldier bars at squad zoom.
- Teammate view frames and selection rings are thinner and quieter. A teammate's selection is a coordination hint, not an exclusive ownership badge.

![Before: hazy weather and solid squad markers compete with the troops.](changelog/v1.0.11/clearer-battlefield/battlefield-before.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/clearer-battlefield/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/clearer-battlefield/layout-after.jpg)

</details>

#### Helicopters fly like helicopters

Helicopters carry momentum, bank through turns and flare into a hover before landing.

[Watch: A Mohawk banks and settles over its sling pickup. Recorded in the current build, October 2026.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.11) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.11/helicopter-flight/helicopter-turn.mp4))

<details>
<summary>Explore this change</summary>

Rotorcraft carry momentum through turns, bank and pitch as they accelerate, and flare into a stable hover before landing.

- Attack, troop and supply helicopters accelerate, brake, climb and descend smoothly instead of instantly changing direction or vertical speed.
- Aircraft lean into the force of a turn and raise their noses to brake. Gunships can move sideways while keeping their guns on target.
- Transports settle before putting down troops or picking up a sling load. Heavy loads make flight more deliberate.
- Stop holds a troop transport in the air, including with a vehicle on its sling. Give a new move order to carry on; new orders also interrupt an approach to land.
- Flight remains controlled by the host, with the same bank and pitch sent to every player. Ground vehicles and drones keep their existing movement.

![After: the same mid-flight order produces a banked turn while momentum carries through.](changelog/v1.0.11/helicopter-flight/after.jpg)

![Before: a transport changes direction directly toward its new destination.](changelog/v1.0.11/helicopter-flight/before.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/helicopter-flight/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/helicopter-flight/layout-after.jpg)

</details>

#### A new introduction to Frontline

Discover Frontline through tactical decisions, combined-arms footage and operation briefings.

![From your first tactical decision to a combined-arms battle.](changelog/v1.0.11/homepage-story/after-desktop.jpg)

<details>
<summary>Explore this change</summary>

Discover the game through battlefield decisions, combined-arms footage and selectable operation briefings.

- The homepage builds from squad tactics to armour, fire support and amphibious operations, with varied layouts and quieter motion inspired by the game's Signal interface.
- Browse mission briefings one at a time, with the force details available on mobile as well as desktop.
- Gameplay comes straight after the opening footage, without the repeating tickers and statistics grid.

![Choose an operation to see its briefing and your starting force.](changelog/v1.0.11/homepage-story/after-missions.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/homepage-story/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/homepage-story/layout-after.jpg)

</details>

#### Smoother large battles

Large battles draw scenery and squad symbols more efficiently while preserving combat behavior.

![Combined scenery drawing preserves the buildings and their shadows during combat.](changelog/v1.0.11/large-battle-drawing/after.jpg)

<details>
<summary>Explore this change</summary>

Large battles draw buildings and squad symbols with less repeated work, while damage, cover and individual soldiers keep their existing behavior.

- Static buildings share drawing work. A damaged or moved structure updates immediately without rebuilding its neighbors.
- Soldiers share frame-update bookkeeping while retaining individual movement smoothing, poses and selection.
- Squad counters keep a clear screen position as nearby units move, reducing clutter and repeated layout work.
- Firing markers reuse their star geometry, and the minimap refreshes damaged buildings gradually while keeping the previous map visible.
- Moving soldiers avoid recording sight checks they cannot reuse; soldiers standing still, including those waiting for a route, retain their obstruction cache.

![The large-map battle before scenery drawing is combined.](changelog/v1.0.11/large-battle-drawing/before.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/large-battle-drawing/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/large-battle-drawing/layout-after.jpg)

</details>

#### Command all allied troops

Coordinate freely with teammates by selecting and ordering any allied troop or vehicle.

<details>
<summary>Explore this change</summary>

All commanders on a side can select and order every allied squad, vehicle and individual soldier, without ownership locks.

- Click, drag-select and use the order-of-battle list to command any allied unit, including troops recruited by a teammate.
- Giving an AI-controlled unit an order brings it under human command so the AI does not overwrite it. Teammates can all keep commanding it.
- Allied engineers can build for any commander, and tunnel orders work for all allied passengers.
- Current teammate selections remain coordination cues, not control restrictions. Enemies and neutral units still cannot be commanded; observers can inspect but cannot issue orders.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/shared-allied-command/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/shared-allied-command/layout-after.jpg)

</details>

#### Larger skirmishes run more smoothly

Play larger skirmishes with less repeated simulation work and more efficient distant-unit drawing.

![A full generated 3,072 metre battlefield, started with 480 soldiers and 20 vehicles. The 60 FPS target remains under validation.](changelog/v1.0.11/simulation-working-sets/after.png)

<details>
<summary>Explore this change</summary>

Desktop solo battles run simulation separately, share more AI work, and draw distant soldiers more efficiently. Skirmishes offer maps up to 3,072 metres across.

- Static scenery no longer runs an empty building simulation every tick. Fire and combat still affect it.
- Supply and unit-cap checks search the bases directly, including changes from construction, capture and destruction.
- Performance diagnostics now distinguish sustained simulation cost from occasional slow ticks.
- Updating nearby cover no longer rebuilds routes through ground whose movement cost has not changed.
- Desktop solo battles and missions run their simulation separately from drawing, with pause, resume and reconnect support.
- Skirmish setup offers 1,024, 2,048 and 3,072 metre square maps. Larger maps need more memory.
- Squad members share threat assessments and building contacts; individual weapons, visibility and damage still work independently.
- Distant soldiers share simpler animated poses, while close-up soldiers retain detailed movement.
- Movement orders spread pathfinding work across ticks, including when buildings are destroyed or routes are blocked.
- Updates include the native simulation helper as well as the game executable.

- Explosions update nearby terrain textures and cosmetic ground collision instead of rebuilding the entire map.
- Large maps load without drawing the partly built battlefield; the private simulation waits until loading finishes.
- Static scenery replication and map placement avoid repeated whole-map searches.
- Nearby scenery loads first; distant scenery is cached as you explore the map.
- Cosmetic grass, bushes and stones build around the camera rather than across the whole map during play.
- Nearby units can reuse checked movement corridors, while keeping their own destinations.
- Short unobstructed moves respond immediately, including dashes into cover.
- Squads retry an unvisited house when a rifleman becomes available to clear it.
- Soldiers checking buildings search house floors directly, skipping unrelated nearby scenery.
- Emplaced gunners choose targets their gun can reach instead of fixating on enemies outside its firing arc.
- Soldiers evaluate the same reaction priorities with less decision-processing overhead.
- Squad callsigns and order labels reuse their drawings while tracking the camera, reducing interface work in large battles.
- Stationary units avoid redundant model-transform updates, and distant soldier batches avoid rebuilding string keys each frame.
- Radio notifications reuse unchanged text drawings between their arrival flashes and fade-out.
- Distant vehicles simplify material surfaces while retaining their moving parts; close-up vehicles keep their detailed materials.
- Distant soldier rendering visits active pose batches instead of every cached pose each frame.
- Squad status markers share a short overview refresh, and empty selections avoid scanning every soldier.
- The minimap keeps distant fighting markers separate on larger maps.
- Stationary vehicles avoid repeatedly updating unchanged hull, turret and wheel transforms.
- The battlefield overlay reuses its drawing between status updates while the camera and pointer are still; interaction redraws immediately.
- Visibility checks skip unrelated projectiles and reuse each soldier's observation point within a scan.
- Capturing towns updates only changed supply roads instead of repainting the whole map; long diagonal roads check only nearby ground cells.
- Squads checking for enemy buildings use the owned-building index instead of searching unrelated scenery.
- The battle clock follows the simulation server, excluding loading time and stopping when the host pauses.
- Large assault formations check only nearby squadmates when choosing cover, retaining the same positions with fewer comparisons.

![The earlier 500-soldier rendering test on a 1,024 metre map.](changelog/v1.0.11/simulation-working-sets/before.png)

![Detailed vehicle materials at distant camera range, magnified for comparison.](changelog/v1.0.11/simulation-working-sets/vehicle-before.png)

![Distant vehicles share simpler material surfaces while retaining their silhouettes and moving turrets.](changelog/v1.0.11/simulation-working-sets/vehicle-after.png)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/simulation-working-sets/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/simulation-working-sets/layout-after.jpg)

</details>

#### A clearer way around Frontline

Find your next battle, account and rank information through clearer website navigation.

![Signed in: play shortcuts, your progress and the latest updates. Preview shown with sample player data.](changelog/v1.0.11/site-journeys/player-home.jpg)

<details>
<summary>Explore this change</summary>

A simpler site menu, a returning-player home, and a dedicated rank guide make it easier to find your next battle.

- The menu now separates the game tour, live battles, commanders and updates. Account actions stay in the account menu; project links stay in the footer.
- Signed-in players get a compact home with play shortcuts, progress and recent updates. Visitors still see the gameplay introduction.
- New devices see Download first. After the browser has opened Frontline before, Launch becomes the primary action.
- The rank guide explains experience and unlocks. Choose your personal insignia in your profile.
- Signing in keeps your place, including a friend's battle invitation. An account remains optional to play.

![New here: download the game and follow three steps to your first battle.](changelog/v1.0.11/site-journeys/guest-play.jpg)

![Leaderboards and the rank guide now live together under Commanders.](changelog/v1.0.11/site-journeys/rank-guide.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/site-journeys/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/site-journeys/layout-after.jpg)

</details>

#### Squads stick together

Squads stay closer together and choose cover on the same side of walls.

![After: four soldiers take cover against the middle wall; the fifth stacks in a second row 1.5 metres behind them, with reduced protection. Same scenario, seed, time and camera as before.](changelog/v1.0.11/squad-cohesion/after.jpg)

<details>
<summary>Explore this change</summary>

Squads move in tighter groups and choose nearby cover on the same side of walls.

- Move and defend orders keep soldiers in a compact circle instead of a long line.
- Soldiers favor cover beside their squad instead of spreading out across walls.
- When a tall wall's front row is full, soldiers stack a pace behind it instead of lying farther out in the open. The rear row still benefits from the wall blocking fire, but lacks the close-cover protection of hugging it.
- Travelling squads follow their leader through gaps, and the leader slows for stragglers.

![Before: one squad spreads across all three walls while seeking cover. Enemies are beyond the walls, outside this view.](changelog/v1.0.11/squad-cohesion/before.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/squad-cohesion/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/squad-cohesion/layout-after.jpg)

</details>

### Fixed

#### Menus stay within reach in small windows

Keep menus, controls and multiplayer rosters reachable in small windows and at large interface scales.

![After: the roster scrolls while Start and Close stay clearly in view.](changelog/v1.0.11/large-interface-layouts/lobby-after.jpg)

<details>
<summary>Explore this change</summary>

Pause menus, controls, lobby rosters and the server browser stay usable at maximum interface scale and in small windows.

- Pause and controls dialogs scroll when their contents cannot fit, with focused buttons brought into view.
- Full eight-player lobby rosters scroll without pushing Join, Ready, Start or Leave out of reach.
- Server-browser filters and direct-connect fields wrap instead of forcing the screen wider than the window.
- Repeatedly opening a dialog no longer shifts its resting position. Resizing during its opening animation keeps it centered.

![Before: a full co-op roster pushes the lobby actions into the bottom edge.](changelog/v1.0.11/large-interface-layouts/lobby-before.jpg)

![Before: maximum interface scale pushes the Controls dialog beyond the window.](changelog/v1.0.11/large-interface-layouts/controls-before.jpg)

![After: the dialog fits the window and its contents can be scrolled.](changelog/v1.0.11/large-interface-layouts/controls-after.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.11/large-interface-layouts/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.11/large-interface-layouts/layout-after.jpg)

</details>

## v1.0.10: Console tools and fuzzy completion

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.10)

### Improved

#### Find console commands as you type

Find console commands and their arguments through suggestions that narrow as you type.

![Browse the full command list without leaving the console.](changelog/v1.0.10/console-completion/after.jpg)

<details>
<summary>Explore this change</summary>

A scrollable command dropdown lists every command, then narrows to fuzzy matches and argument suggestions as you type.

- An empty prompt shows every command with its description in a scrollable dropdown.
- Typing finds close matches, including partial spellings and small typos. Arguments get suggestions too.
- Use Up/Down to choose, then Tab or Enter to insert; you can also click a suggestion. Inserting never executes it.
- Ctrl+Up/Down browses your command history. Esc dismisses suggestions before closing the console.
- Completing in the middle of a line keeps the arguments that follow it.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.10/console-completion/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.10/console-completion/layout-after.jpg)

</details>

#### A console you can copy, search and save

Copy, search and save console output, and paste commands using familiar shortcuts.

![Console tools for copying, finding and saving output.](changelog/v1.0.10/text-console/after.jpg)

<details>
<summary>Explore this change</summary>

Select and copy console output, paste commands, search scrollback and save transcripts, with familiar terminal shortcuts.

- Select text and copy it with Ctrl+C or the right-click menu. Paste into the command prompt with Ctrl+V or Ctrl+Shift+V.
- Copy all output or save a plain-text transcript with the toolbar.
- Find output with Ctrl+F; Enter and Shift+Enter move through matches.
- Clear output with Ctrl+L, jump through scrollback with Ctrl+Home/End, and adjust text size with Ctrl+plus/minus.
- Ctrl+C with nothing selected clears the prompt and safely stops a running benchmark.
- Command history, Tab completion, undo/redo and normal text editing remain available.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.10/text-console/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.10/text-console/layout-after.jpg)

</details>

### Fixed

#### Sign in to the game from your website login

Use your existing website session to sign into Frontline without repeating the GitHub login.

<details>
<summary>Explore this change</summary>

Already signed into the website? Signing in from the game now uses that account and returns you to Frontline automatically.

The website no longer asks you to sign in with GitHub again when you're already signed in.
Your game and website keep separate sessions, so both stay signed in. If the browser blocks opening the game
automatically, use **Open Frontline** to return.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.10/existing-website-login/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.10/existing-website-login/layout-after.jpg)

</details>

## v1.0.9: A new look for the whole interface

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.9)

### Improved

#### A new look for the whole interface

A consistent tactical interface makes battle controls, menus, the Field Manual and reports easier to scan.

![The battle's interface sits straight on the battlefield](changelog/v1.0.9/signal-interface/battle-hud.jpg)

<details>
<summary>Explore this change</summary>

Every screen now reads like a battle management display: the battle's interface sits straight on the battlefield with no boxes, states are short codes, every figure lines up in mono, and one colour marks what's selected. The menus, the multiplayer screens, the Field Manual and the after-action report follow.

- **No more boxes:** the status line, the order of battle, fire support, the selection and the orders sit on the
  battlefield over a soft darkening at the screen's edges, with thin rules between rows.
- **Short codes:** each squad's line says what it's doing in a few characters (`PINNED · TO SPT D4`, `MOV E8`),
  supply reads `SUP 2115 +230/M`, the clock `T+04:31`, and a man's role `RFL`, `MG` or `MED`.
- **Fire support** lists the missions that are ready; the rest fold into one line with the next one's countdown.
- **Orders** are a grid of keys, the order you're giving lit up.
- **Alerts** come in three levels: a plain line, a yellow caution and a red warning that flickers in.
- **On the battlefield** base and town names, hover cards and cursor hints lose their boxes, and `+115 SUP` is a
  small tag rather than the biggest text on the screen.
- **The menus:** entries in capitals that light up while they're open, the account on one line top right, a new
  version or a battle to rejoin as one line each. New Operation picks a side from three rows and the time of day
  from one, and each mission is a line with its briefing under it.
- **Multiplayer:** the server browser lists battles as rows (players, status and connection as short codes) with
  the details beside them; hosting puts each choice on its own row; the lobby shows each side as a list of seats
  marked HOST, YOU, READY or OPEN, and its chat reads like the battle's message log.
- **The Field Manual** lists every entry with a small square in its side's colour, and its numbers as a table with
  counted bars. **The statistics and the after-action report** have every figure in mono, counted bars and plain
  lines on the timeline.
- **The loading screen** sets the briefing out in rows and counts its progress in steps; **the end of a battle**
  types VICTORY or DEFEAT on through a burst of interference, with the battle's clock under it.
- **Settings:** on/off and short choices are rows of segments, amounts are counted bars, and the tabs are
  underlined. New: **Settings > Interface > Reduce motion** makes everything appear at once instead of typing or
  flickering in.
- **F1** is a key reference in three columns, using your own key bindings, instead of a page of paragraphs.
- **The message history (L)** opens in place of the latest messages, only as tall as what's in it.
- **Fixed:** the sign-in panel could open as an empty strip down the screen, and the Missions and Insignia panels
  could run off the bottom of it.

![The same moment before](changelog/v1.0.9/signal-interface/battle-hud-before.jpg)

![The main menu](changelog/v1.0.9/signal-interface/main-menu.jpg)

![Missions: each one on a line, the briefing under it](changelog/v1.0.9/signal-interface/missions.jpg)

![Hosting a battle: every choice on its own row](changelog/v1.0.9/signal-interface/host-a-battle.jpg)

![The Field Manual](changelog/v1.0.9/signal-interface/field-manual.jpg)

![The after-action report](changelog/v1.0.9/signal-interface/after-action-report.jpg)

![Settings: short choices as segments, amounts as counted bars](changelog/v1.0.9/signal-interface/settings.jpg)

![F1 is now a key reference you can take in at a glance](changelog/v1.0.9/signal-interface/key-reference.jpg)

![The Esc menu](changelog/v1.0.9/signal-interface/pause-menu.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.9/signal-interface/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.9/signal-interface/layout-after.jpg)

</details>

#### Battles load sooner, and without freezing

Enter battles sooner with a responsive loading screen and no long freeze after loading finishes.

<details>
<summary>Explore this change</summary>

A battle no longer freezes for several seconds after it has loaded, it's ready to play sooner, and the loading bar keeps moving while the battlefield is laid out instead of sitting still.

- **No freeze after loading:** the long stop between the loading bar filling and the battle starting is gone.
- **Ready sooner:** buildings, trees, vehicles and the town's street furniture are put together much faster, so you're
  playing several seconds earlier.
- **A window that answers:** the loading bar moves stage by stage, and Windows no longer calls the game "Not
  Responding" while a battle loads.
- Everything looks and plays exactly as before.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.9/battle-loads-without-freezing/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.9/battle-loads-without-freezing/layout-after.jpg)

</details>

### Fixed

#### Joining a battle loads it before it starts

Joining waits for the whole battlefield to arrive and load, avoiding a half-built map and long freezes.

![Joining a running battle: the loading screen waits while the battlefield goes up](changelog/v1.0.9/joining-loads-first/loading-screen.jpg)

<details>
<summary>Explore this change</summary>

When you join someone else's battle, the loading screen now stays up until the whole battlefield has arrived and been built, and it arrives in a second or two, so you no longer drop into a half-built map that freezes for seconds at a time.

- **The loading screen waits for the battle**: it shows how far it has got (the water, the town, every building
  and tree, the cover) and only lifts once it's all there, instead of lifting on an empty field.
- **Faster to arrive**: the host sends the battlefield packed into about a twentieth of the space it used to take,
  so all of it arrives within a second or two instead of trickling in over half a minute or more.
- **No more long freezes after it lifts**: the buildings and trees are put up a few at a time behind the loading
  screen, rather than in a handful of frames that each held the game for seconds.
- **The ground matches the host's**: the paving in the town squares and the ground under bridges and the harbour
  quay were open ground on a joining player's map, though they're road in the battle itself; they're road now.
- Host and players must update together: a game with this change can't join a battle hosted by an older one.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.9/joining-loads-first/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.9/joining-loads-first/layout-after.jpg)

</details>

## v1.0.8: UI and more!

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.8)

### Improved

#### A new look for the battle's interface

A clearer battle overlay puts concise unit states, aligned figures and selected actions directly over the field.

![The battle's interface sits straight on the battlefield](changelog/v1.0.8/signal-interface/battle-hud.jpg)

<details>
<summary>Explore this change</summary>

The battle's interface now reads like a battle management display laid onto the battlefield: no more boxes, short codes instead of sentences, every figure lined up in mono, and one colour for what's selected.

- **No more boxes:** the status line, the order of battle, fire support, the selection and the orders sit on the
  battlefield over a soft darkening at the screen's edges, with thin rules between rows.
- **Short codes:** each squad's line says what it's doing in a few characters (`PINNED · TO SPT D4`, `MOV E8`),
  supply reads `SUP 2115 +230/M`, the clock `T+04:31`, and a man's role `RFL`, `MG` or `MED`.
- **Fire support** lists the missions that are ready; the rest fold into one line with the next one's countdown.
- **Orders** are a grid of keys, the order you're giving lit up.
- **The selection** shows the squad's state once, its plan's stages, and a cell for each man with his role.
- **Alerts** come in three levels: a plain line, a yellow caution and a red warning that flickers in.
- **On the battlefield** base and town names, hover cards and cursor hints lose their boxes, and `+115 SUP` is a
  small tag rather than the biggest text on the screen.
- **Settings:** on/off and short choices are rows of segments, amounts are counted bars, and the tabs are
  underlined. New: **Settings > Interface > Reduce motion** makes everything appear at once instead of typing or
  flickering in.
- **F1** is a key reference in three columns, using your own key bindings, instead of a page of paragraphs.
- **The message history (L)** opens in place of the latest messages, only as tall as what's in it.

![The same moment before](changelog/v1.0.8/signal-interface/battle-hud-before.jpg)

![Settings: short choices as segments, amounts as counted bars](changelog/v1.0.8/signal-interface/settings.jpg)

![F1 is now a key reference you can take in at a glance](changelog/v1.0.8/signal-interface/key-reference.jpg)

![The Esc menu](changelog/v1.0.8/signal-interface/pause-menu.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.8/signal-interface/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.8/signal-interface/layout-after.jpg)

</details>

### Fixed

#### Website links work again after an uninstall

Starting Frontline restores its website links if another uninstall or system cleanup removed them.

<details>
<summary>Explore this change</summary>

If the links from the website were taken away (uninstalling another copy of Frontline, or a registry cleaner), the game never claimed them back, so Join, Find Match and signing in on the website did nothing. Starting the game sets them up again now.

- Each time it starts, the game checks that your system still opens website links with it, and sets them up again
  if not.
- With more than one copy of the game, links open the one you started last.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.8/links-claimed-again/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.8/links-claimed-again/layout-after.jpg)

</details>

## v1.0.7: Small fixes

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.7)

### Fixed

#### Website links reach the game you have open

Website sign-in and join links reach the running game instead of opening another copy after an update.

<details>
<summary>Explore this change</summary>

Signing in on the website, or pressing Join or Find Match there, could start a second copy of the game instead of going to the one you had open. It happened after the game had updated itself. The link goes to the open game now.

- The same happened to a game started while another copy of it was still running, once that other copy had closed.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.7/links-reach-the-open-game/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.7/links-reach-the-open-game/layout-after.jpg)

</details>

## v1.0.6: Performance

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.6)

### Improved

#### The game opens faster

The title and menu appear sooner while the rest of the game prepares in the background.

<details>
<summary>Explore this change</summary>

The title and the menu come up seconds sooner after you launch the game. The rest of the game gets ready behind the title while it plays, instead of before anything shows.

- **The title shows sooner:** the game used to prepare everything it would need for a battle before showing
  anything at all. Now it shows the title and the menu as soon as they're ready, and prepares the battle behind
  them while the title plays.
- **Starting a battle straight away** (in the first few seconds) waits behind the loading screen for that to
  finish; after that, battles start as quickly as before.
- **The Field Manual and the Settings** are put together the first time you open them, not every time the game
  starts.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.6/faster-launch/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.6/faster-launch/layout-after.jpg)

</details>

#### Battlefields are laid out faster

Spend less time preparing terrain, roads and cover before entering a battle.

<details>
<summary>Explore this change</summary>

Laying out a new battlefield - the rivers and the sea, the roads, the cover the ground gives - is several times quicker, so a battle or a mission starts several seconds sooner. The ground comes out exactly as it did.

- **Why:** the water, the roads and the cover were worked out cell by cell over far more of the map than they
  touch, and some of it two or three times over. Now each is worked out only where it reaches, once, and the
  water and the cover are shared out over all your processor's cores.
- **What didn't change:** the battlefield. Every river, road, house, hedge and tree is where it was, the cover and
  the routes are the same, and a replayed battle plays out the same.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.6/faster-map-generation/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.6/faster-map-generation/layout-after.jpg)

</details>

## v1.0.5: Performance and more

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.5)

### New

#### Leaderboards, and a page for every commander

Compare commander rankings and explore players' records, battle histories and after-action reports.

![The leaderboards: experience of all time, this month and this week, with you marked](changelog/v1.0.5/leaderboards-and-public-profiles/leaderboards.jpg)

<details>
<summary>Explore this change</summary>

The website ranks the commanders with the most experience, of all time, this month and this week, and every player has a page of their own: their rank, their record, and the battles they've fought, after-action reports and all.

- **Leaderboards** on the website rank experience, all time, this month and this week. Signed in, you'll find yourself marked on it, wherever you are. Experience is timed on the matchmaker's clock, so nobody can claim more than they've played.
- **Every commander has a page**: their rank, experience, battles won and place on the board, their career, and every battle they've fought signed in, each with its after-action report and every commander in it rated the way the game rates them. Find anyone by callsign; a host's name in the battle list leads to theirs.
- **Your battles are public now.** Before, your service record was only ever shown to you. If you'd rather keep it that way, untick **Show my battles** on your profile: your rank and record stay on your page, your battles and career come off it, and the game still shows them to you.
- **Your picture**: your insignia, or the picture on your GitHub account, if you signed in with GitHub. Pick it on your profile.
- **Sign out everywhere** on your profile signs your account out of every game and browser it's signed in to.
- **A battle counts on your record** (battles fought and won) only if it earned experience: two minutes or more. A battle abandoned in its first minute no longer counts as fought, or won.

![A commander's page: their rank and record, their career and their battles](changelog/v1.0.5/leaderboards-and-public-profiles/player.jpg)

![A battle's after-action report on the website, every commander rated as the game rates them](changelog/v1.0.5/leaderboards-and-public-profiles/battle.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/leaderboards-and-public-profiles/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/leaderboards-and-public-profiles/layout-after.jpg)

</details>

#### A console that tells you why the game is slow

Use the console to investigate slow frames, compare graphics settings and inspect stutters.

![why: what's holding the frame rate back, and the stutters of the last minute](changelog/v1.0.5/in-game-console/console-why.jpg)

<details>
<summary>Explore this change</summary>

Press the key under Esc (` or ~) for a console. Type why and it works out what's holding your frame rate back; bench measures what each graphics setting costs you; graph shows every frame and its stutters.

- **`why`** looks at the last few seconds and says what's limiting you: your screen's refresh rate, the graphics
  card, or the processor, and which part of the game takes the most. It also flags stutters, a flood of engine
  errors, an integrated graphics chip and a slow connection to the host.
- **`bench`** turns each graphics setting down in turn (shadows, ambient occlusion, grass, water, render scale and
  more), times it, and lists what each one saves, the most first. It puts your settings back when it's done.
  `bench quick` is faster.
- **`graph`** pins a frame-time graph to the screen; **`hitches`** lists the latest stutters and what each one
  was; **`top`** shows the costliest parts of the game.
- **`render`**, **`sys`**, **`net`** and **`errors`** show what's being drawn, your computer, your connection and
  anything the engine has complained about.
- **`set shadows off`**, **`preset low`** and the like change settings on the spot; **`perf 3`** brings up the
  full performance overlay.
- **`report`** writes all of it to a file and copies it to the clipboard, ready to paste to whoever is helping.
- Tab completes, Up and Down bring back what you typed, Esc closes it. The key can be changed in Settings >
  Controls.
- The compact performance overlay (F3) no longer draws its GPU bar over its first line, or its last line
  below the panel.

![graph: every frame of the last few seconds, split into what its time went on, stutters marked in red](changelog/v1.0.5/in-game-console/frame-graph.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/in-game-console/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/in-game-console/layout-after.jpg)

</details>

#### Installers for Windows and the Mac

Install Frontline with a Windows setup wizard or Mac disk image, in a location that supports updates.

![The Windows installer: no administrator rights needed](changelog/v1.0.5/installers/windows-setup.jpg)

<details>
<summary>Explore this change</summary>

The game now comes with an installer on Windows and a disk image on the Mac, so it lands where it can keep itself up to date, with a shortcut to start it from.

- **Windows:** the download is a setup wizard. It needs no administrator rights, puts Frontline in your Start menu
  (and on the desktop, if you like), and uninstalls from Settings > Apps.
- **Mac:** the download is a disk image: open it and drag Frontline into Applications.
- Either way the game goes where it can update itself. On Windows the website's Join buttons work straight away,
  before you've even started the game.
- The zips are still there, a link under each download button, to run the game from anywhere without installing it.
  Linux keeps its zip.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/installers/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/installers/layout-after.jpg)

</details>

### Improved

#### Boats handle like boats

Boats carry momentum, slide through turns and use reverse thrust to stop instead of braking like cars.

[Watch: An RHIB turns toward the beach, trailing a curved wake as it comes ashore. Recorded in the current build, October 2026.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.5) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.5/boats-handle-like-boats/boat-turn.mp4))

<details>
<summary>Explore this change</summary>

Boats no longer drive like cars on water. They slide through it, skid in a hard turn, have no brakes, answer the helm after a moment and are carried by a river's current, and their coxswains handle them like it.

- **No brakes:** a boat slows on the water's drag and goes astern to stop. An RHIB at full speed needs some
  40 m to stop, a patrol ship 60 m and more, so they ease off well before where they're going.
- **Skidding:** in a hard turn a boat slides, her bow pointing inside the turn and her stern swinging out,
  and loses speed doing it. At speed she can't turn as tight as she can going slow.
- **Steering needs water past the rudder:** a boat stopped turns by going ahead on her engines, and going
  astern she hardly steers.
- **A moment to answer:** engines and helm take a moment, a patrol ship a long one, so her coxswain puts the
  helm over early and meets her with opposite helm as she comes round.
- **Rivers have a current:** it runs south, fastest in mid-stream, and carries a boat with it.
- **The Gun Trawler** is a deep, slow fishing hull: the slowest to answer, the widest turner, and she heels
  out of a turn where the speedboats bank into it.
- **Fighting on the move:** on an attack a boat keeps going at a steady speed instead of stopping dead to shoot,
  and only lies to to fight it out with an enemy that's dropped astern of her.
- **Coming about:** an RHIB with its beach just behind it spins round and runs in bow first.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/boats-handle-like-boats/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/boats-handle-like-boats/layout-after.jpg)

</details>

#### Wildlife caught in the fighting

Wildlife flees nearby danger and can be caught in the fighting without changing combat outcomes.

![Fish stunned by a shell in the water, floating up belly-up](changelog/v1.0.5/wildlife-in-the-fighting/stunned-fish.jpg)

<details>
<summary>Explore this change</summary>

The animals run from more of the battle now, and can be killed by it: a round through a flock or a shell among them brings them down in a puff of blood and feathers. It's only for the eye, so a round that hits a bird flies on exactly as it would have.

- **They can be killed:** a round through a bird, a rat, a hare or a dolphin, or into the water right over a
  fish, kills it in a puff of blood (and feathers, from a bird), and a shell kills whatever is close and throws
  it. Birds tumble out of the air and the dead lie on their sides where they fell, then are cleared away out of
  sight after a while. Fish stunned by a shell in the water float up belly-up.
- **Only for the eye:** none of it touches the battle. A round that hits a bird flies on as it would have, and
  each player's game has animals of its own.
- **They run from more:** rounds cracking past or striking nearby, a grass fire (they keep clear while it burns),
  a tree coming down, a helicopter flying low, and one of their own killed. Crows, gulls and bats now make off
  instead of circling on, and a fright spreads: when one flock goes up, the flocks feeding nearby follow.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/wildlife-in-the-fighting/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/wildlife-in-the-fighting/layout-after.jpg)

</details>

### Fixed

#### A rare crash at the start of a battle

A rare crash while preparing a battlefield's routes has been fixed.

<details>
<summary>Explore this change</summary>

Starting a battle could, once in a long while, crash the game while it worked out the routes across the map. It no longer can.

- The crash came while the loading screen read "Plotting the routes", in the first battle after starting the game.
- The same fault could, even more rarely, crash the game as it started up and made its sounds.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/battle-start-crash/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/battle-start-crash/layout-after.jpg)

</details>

#### Big ships come about without running aground

Large boats use the space available to turn, rejoin their route and back away from the shore.

<details>
<summary>Explore this change</summary>

A patrol ship sent somewhere astern now turns the way it has room for and joins its route further on, instead of circling back to where it started and running up the beach. A boat that touches the shore backs off it.

- A patrol ship (or a gun trawler) needs a lot of water to turn round. Sent somewhere behind it, it used to come
  round, then turn back for the start of its route next to where it had begun, go round again and end up on
  the beach. Now it picks its route up further on once it's round, and reaches where it was sent.
- It comes about towards where it's going, and if the shore is in the way on that side, it turns the other way,
  out to sea.
- It backs into a spot not far behind it instead of swinging out in a wide loop.
- A boat that runs onto a bank or beach goes astern off it, swings its bow round and carries on, instead of
  sitting on the sand. Sent somewhere close in by the shore, it settles as near as it can get instead of
  backing off and trying again for ever.
- Where its route rounds a point of land, a boat no longer cuts the corner over it.
- A boat steering round another one standing in its way now keeps to the open water side.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/big-ships-come-about/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/big-ships-come-about/layout-after.jpg)

</details>

#### No more crash when an attack outlasts a squad it lost

An attack continues safely when one of its squads is wiped out, instead of crashing later.

<details>
<summary>Explore this change</summary>

A battle could crash when a squad was wiped out partway through a planned attack and the attack dragged on for minutes after. The lost squad now drops out of the attack the moment it's gone.

- The rest of the attack carries on exactly as before. When it ends, only the squads still in the field get their new orders.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/lost-squad-crash/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/lost-squad-crash/layout-after.jpg)

</details>

#### Roads no longer show through smoke and explosions

Smoke, flames and blast dust now cover roads naturally instead of leaving sharp road-shaped gaps.

![Before and after: shells bursting at a crossroads in town](changelog/v1.0.5/roads-under-smoke/before-after.jpg)

<details>
<summary>Explore this change</summary>

Smoke, flames and dust from a blast on or near a road now cover the road like the ground around it, instead of the road showing through them in hard-edged strips.

- Smoke drifting over a road no longer stops in a sharp line at the road's edges.
- Flames on a road now burn over the whole road, not just over the stripes of a zebra crossing.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/roads-under-smoke/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/roads-under-smoke/layout-after.jpg)

</details>

#### The website opens the game on Windows, and signing in says what's happening

Website launch and join links reach Frontline on Windows, and sign-in shows its progress clearly.

![Signing in from the game: the steps, and the one you're on](changelog/v1.0.5/website-links-on-windows/game-sign-in.jpg)

<details>
<summary>Explore this change</summary>

On Windows the website's Launch, Join and Find Match buttons, and its sign-in for the game, never reached the game: it couldn't set itself up to take them. Now it can, and signing in from the game shows each step as it goes.

- **Fixed:** on Windows, the game never managed to set itself up to open the website's links, so Launch Frontline,
  Join, Find Match and the sign-in handed back from the website did nothing. Start the game once after it updates
  and they all work.
- **Signing in from the game** lists the steps (sign in with GitHub on the website, let your browser open
  Frontline, the game signs in) and shows which one you're on, with a line that keeps moving while it waits for the
  website. When the website hands the sign-in back it says it's signing in; if something went wrong it says what,
  with a Try again button.
- **On the website**, after you sign in for the game it shows the two steps, and whether your browser opened the
  game. If it didn't, it says what to do, with a button to open it again.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.5/website-links-on-windows/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.5/website-links-on-windows/layout-after.jpg)

</details>

## v1.0.4: Touchups

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.4)

### Improved

#### Scenarios and battles start sooner

Scenarios and battles become ready sooner by reusing route calculations across similar ground.

<details>
<summary>Explore this change</summary>

Working out the routes across a new battlefield now takes about half the time and far less of your processor, so a scenario is ready in about half the time and a full battle a second or so sooner.

- **Why:** most of a battlefield is open ground much like the rest of it. The way across each patch is now worked
  out once for every patch that's just the same, instead of for each in turn.
- **What didn't change:** the routes. Soldiers and vehicles go exactly the way they did before, and a replayed battle
  plays out the same.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.4/sooner-battle-start/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.4/sooner-battle-start/layout-after.jpg)

</details>

#### Signing in on the website, in one click

Sign in from any website page, then go straight to your profile and record.

![Sign in opens over the page you're on](changelog/v1.0.4/website-sign-in-and-pages/sign-in.jpg)

<details>
<summary>Explore this change</summary>

Sign in, in the website's header, opens a sign-in window over whatever page you're on, and once you're in it takes you to your profile. The front page is about the game now; ranks have a page of their own.

- **Sign in** in the header opens a sign-in window right where you are: no scrolling down the page to find it.
- Back from GitHub, the window says it's signing you in, then takes you to **your profile**: your rank, your record,
  your callsign and your insignia. If GitHub didn't sign you in, it says why, with the button to try again.
- The front page shows the game off. The live battles, the ranks and insignia, the downloads and your profile each
  have a page of their own, in the header.
- Old links still work: the game's Download button goes to the downloads, and `/account` to your profile.

![The ranks and every insignia, on a page of their own](changelog/v1.0.4/website-sign-in-and-pages/ranks.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.4/website-sign-in-and-pages/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.4/website-sign-in-and-pages/layout-after.jpg)

</details>

### Fixed

#### Splashes leave rings of foam again

Water impacts and sinking boats leave spreading foam instead of flat square artifacts.

![Before and after: a shell's splash in the sea](changelog/v1.0.4/foam-rings/before-after.jpg)

<details>
<summary>Explore this change</summary>

A shell landing in the water, a boat going down and rounds hitting the sea leave rings and boils of foam on the water again, instead of flat white squares that turned blue as the swell rolled over them.

- A shell bursting in the water throws up its column and leaves a ring of foam running outward and breaking up,
  with white water boiling where the column fell back.
- A sinking boat churns the water white as she goes down, and leaves a slick of oil spreading where she sank.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.4/foam-rings/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.4/foam-rings/layout-after.jpg)

</details>

## v1.0.3: Just a little more

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.3)

### New

#### Wildlife: birds, rats, hares, fish, ducks and dolphins

Birds, land animals and marine life inhabit the battlefield and react to nearby fighting.

[Watch: Fish swim together beneath the river surface. Recorded in the current build, October 2026.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.3) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.3/wildlife/fish-swimming.webm))

<details>
<summary>Explore this change</summary>

The battlefield has life of its own now. Birds feed in the fields and burst up at gunfire, crows and gulls wheel overhead, rats run along the walls in town, fish jump in the rivers, ducks paddle on the ponds and dolphins roll through the swell offshore. Settings > Graphics > Wildlife turns it down, or off.

- **In the fields:** flocks of sparrows and starlings feed on the tracks, yards and mud, hopping and pecking, and
  move on now and then. Pigeons gather about the town. Hares sit out in the grass and graze.
- **Overhead:** crows and buzzards turn circles in the sky, gulls along the coast, and their shadows sweep over
  the ground. At night bats flit about low down instead.
- **In the water:** fish swim under the surface of the rivers and ponds and now and then jump, ducks paddle about
  and upend to feed, and out at sea a pod of dolphins rolls up through the surface to breathe, one sometimes
  leaping clear.
- **They take fright:** a burst of fire or a shell landing sends the birds up all at once with a rush of wings,
  and soldiers and vehicles coming near flush them too. Rats bolt for a hole in the nearest wall, hares zigzag
  away across the field, fish dart off and ducks take to the air. Animals only react to the troops you can see,
  so they never give away a hidden enemy.
- **You can hear them:** birdsong, a pigeon's coo, crows and gulls calling, the rush of a flock going up, a rat's
  squeak and the splash of a jumping fish, on the ambience volume.
- **The time of day matters:** small birds and the soaring ones roost at night, when more rats come out. Fewer
  birds fly in the rain.
- **It costs little and is yours to set:** only the area round your camera is alive, so a bigger map costs no
  more. **Settings > Graphics > Wildlife** sets it to Plenty, Some or Off, and the quality presets choose for you
  (Off on Low, Some on Medium, Plenty on High and Ultra).

![Mallards on a pond, one upending to feed](changelog/v1.0.3/wildlife/ducks.jpg)

[Watch: Dolphins surface and leap through the ocean swell. Recorded in the current build, October 2026.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.3) ([Direct WEBM](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.3/wildlife/dolphin-leap.webm))

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.3/wildlife/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.3/wildlife/layout-after.jpg)

</details>

### Improved

#### The website gets a Play button, and a page for your account

Launch the game, browse live battles and manage your account from dedicated website pages.

![Play: launch the game, find a match, or download it](changelog/v1.0.3/website-pages/play.jpg)

<details>
<summary>Explore this change</summary>

The Frontline website is more than one long page now: Play opens the game on your computer (or gets it for you), the live battles have a page of their own, and your account page is where you rename yourself and pick your insignia.

- **Play**, at the top of every page, opens the game you have installed, or Find Match straight away. If nothing opens, the page tells you how to get the game going the first time.
- **Live battles** have their own page, and the header says how many are on. A friend's invite link from the game opens it, with their battle at the top.
- **Your account** shows your rank and record, lets you change your callsign, and holds your insignia collection. The menu on your insignia in the header takes you there, or signs you out.
- On a phone, the site's links fold into a menu, and the Play page tells you the game needs a computer.

![Your account: your rank, your callsign and the insignia you wear](changelog/v1.0.3/website-pages/account.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.3/website-pages/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.3/website-pages/layout-after.jpg)

</details>

## v1.0.2: I don't even know

*17 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.2)

### New

#### Frontline on the Mac

Play Frontline on Apple silicon and Intel Macs, with multiplayer, updates and trackpad camera controls.

<details>
<summary>Explore this change</summary>

Frontline now comes for macOS too, on Apple silicon and Intel Macs: the whole game, multiplayer included, and it keeps itself up to date like the others. On a MacBook, the trackpad drives the camera.

- **Getting it:** download it from the website, unzip it and move Frontline into Applications, where it can update
  itself.
- **The first time:** Apple hasn't notarized the game yet, so macOS won't open it at first. Open System Settings >
  Privacy & Security and choose **Open Anyway**; after that it opens like any other app.
- **Join links** on the website open the Mac game too.
- **On a trackpad:** scroll with two fingers to drag the map, pinch to zoom, and hold Option to turn and tilt the view
  instead. Shift and two fingers turn what you're placing. On a Magic Mouse, **Settings > Interface > Two-finger
  scroll** makes scrolling zoom instead.
- Keys are named the Mac way: the Command key shows as **Cmd**.
- Needs macOS 13 or later on Apple silicon, or macOS 11 or later on an Intel Mac.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/mac-build/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/mac-build/layout-after.jpg)

</details>

#### Play in your browser

Play solo Frontline in your browser without installing the game; multiplayer remains on desktop.

![An AI battle in a browser tab](changelog/v1.0.2/play-in-a-browser/browser-battle.jpg)

<details>
<summary>Explore this change</summary>

Frontline now comes as a browser build too: the same game, played alone, with nothing to download or install. Multiplayer still needs the desktop game.

- **What you can play:** Play vs AI, Missions and Watch AI Battle, plus the Field Manual, Settings, and signing in to
  keep your service record.
- **Multiplayer and co-op** need the Windows, Mac or Linux game: a browser can't make the direct connections a battle
  between players runs over. The menu links to the downloads instead.
- **It looks a little different:** there's no screen-space lighting, volumetric fog or dust trailing behind flung
  earth, which the browser's renderer can't draw. Settings it can't use are hidden.
- The battlefield takes about 30 seconds to lay out, a stage at a time, with the loading screen showing how far it's
  got. After that the battle runs about as fast as it does on the desktop.
- **The first battle takes a while:** the first time, the browser also prepares the game's graphics, so the page
  holds for about a minute before the battle appears (if the browser asks, choose Wait). It keeps them, so after that
  a battle only waits for its map.
- **Lighter on effects:** particles run on the processor, and explosions, muzzle flashes and fires don't light up
  their surroundings, so nothing stalls the battle the first time it happens.
- Each release comes with the browser build alongside the Windows, Mac and Linux downloads.

![The menu in the browser: multiplayer points you to the desktop game](changelog/v1.0.2/play-in-a-browser/browser-menu.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/play-in-a-browser/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/play-in-a-browser/layout-after.jpg)

</details>

#### Sign in with GitHub

Use GitHub to create an account and sign into the game through the Frontline website.

![Sign in with GitHub sends you to the website, and waits for you there](changelog/v1.0.2/sign-in-with-github/sign-in.jpg)

<details>
<summary>Explore this change</summary>

Sign in with your GitHub account: the game opens the Frontline website, you sign in with GitHub there, and the game signs in by itself. The first time makes your account, named after you on GitHub.

- **Sign in with GitHub** (on the main menu, or at the end of a battle) opens the website. Sign in with GitHub there, let your browser open Frontline, and the game is signed in. You never type a password into the game.
- **Your first sign-in makes your account**, with your GitHub username as your callsign. Rename it in the game whenever you like.
- **The website has it too**: sign in there with GitHub to see your rank and pick your insignia.
- **The game and the website sign in separately**, so signing out of one leaves the other signed in.
- **Closed the game while you were signing in?** The website starts it again, signed in.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/sign-in-with-github/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/sign-in-with-github/layout-after.jpg)

</details>

### Improved

#### Smoother battles as the ground changes

Changing terrain causes less disruption as the host updates routes around new walls, damage and fire.

<details>
<summary>Explore this change</summary>

When walls go up, buildings come down or fires take hold, the host now updates the map soldiers and vehicles plan their routes on about ten times faster, so a big battle spends far less of each moment on it.

- **What changed:** every change to the ground used to cost the host several milliseconds of re-planning, on about
  a third of all of the game's updates in a big battle. It now redoes only what the change can reach: a fraction of
  a millisecond as a rule.
- **What didn't:** the routes. Soldiers and vehicles go exactly the way they did before, and a replayed battle plays
  out the same.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/faster-route-repairs/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/faster-route-repairs/layout-after.jpg)

</details>

#### Battles use less memory

Battles use less memory for route planning while units follow the same routes.

<details>
<summary>Explore this change</summary>

Route planning keeps much less of the map in memory at once, so a battle needs about 120 MB less. Units find exactly the same routes as before.

- A battle now takes about 120 MB less memory, which matters most in the browser, where a page can't use more than
  2 GB.
- Units take exactly the same routes as before.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/lighter-pathfinding/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/lighter-pathfinding/layout-after.jpg)

</details>

#### An ocean that swells, and a sea for every weather

Boats ride waves shaped by the weather, with water quality options for less powerful hardware.

[Watch: A patrol ship pitches and rolls as waves pass beneath it. Recorded in the current build, October 2026.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.2) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.2/ocean-swell/ocean-swell.mp4))

<details>
<summary>Explore this change</summary>

Real waves roll in off the sea now: a long swell crossed by the wind's chop, which boats ride. The weather sets the sea, from glassy at dawn to a storm in the rain, and a new Water quality setting keeps it quick on slower machines and in the browser.

- **Waves you can see:** a long swell rolls in off the open sea in sets, and the wind's own shorter waves run across it. The crests come up sharp and the troughs broad, and boats rise, pitch and roll on the same waves.
- **The weather sets the sea:** glassy at dawn, dusk and golden hour, a moderate sea by day, choppy under cloud, and a storm sea in the rain, with whitecaps tearing off the crests and streaks of foam down the wind.
- **The surf** now rises as it comes in over the shallows before it breaks on the beach.
- **Light on the shallows:** the ripples throw dancing light onto the sand under clear water.
- **In the browser,** the sun glitters on the water as it does on the desktop.
- **Water quality** (Settings > Graphics): Low skips the see-through water for speed, Medium is the full sea, High adds the light on the shallows and the wind's streaks, and Ultra a finer swell. The browser starts on Medium.

![The patrol ship riding a sunlit swell, the sun's glitter broken up along the waves](changelog/v1.0.2/ocean-swell/swell.jpg)

![A storm sea in the rain](changelog/v1.0.2/ocean-swell/storm.jpg)

![Glassy water at dawn](changelog/v1.0.2/ocean-swell/calm-dawn.jpg)

![Before and after: a sunny sea and an overcast one](changelog/v1.0.2/ocean-swell/before-after.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/ocean-swell/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/ocean-swell/layout-after.jpg)

</details>

#### Gunfire that looks like the real thing

Gunfire uses quicker flashes, finer tracers and more natural smoke to make the action easier to read.

![Rifles firing over a wall: before, every round threw up a big white cloud; now a tight flash that lights the wall and a quick puff of stone dust](changelog/v1.0.2/realistic-gunfire/rifles-before-after.jpg)

<details>
<summary>Explore this change</summary>

Muzzle flashes, tracers, bullet impacts and gun smoke are now sized and timed to life: small, quick, bright flashes, thin tracers that glow at night, and smoke that billows and shades itself instead of hanging in round puffs.

- **Muzzle flashes at real size:** a rifle's is a hand's breadth of flame, a .50's a forearm's, an autocannon's a
  man's height, each gone in a frame and split into petals by the flash hider (or thrown out sideways by a heavy
  gun's muzzle brake). Seen from high up they still twinkle, so you can tell who's firing.
- **Burning gas:** a shot's gas glows for an instant before it cools into a breath of smoke. A tank's gun throws
  out a fireball that rolls into a cloud hanging in front of it; rockets and mortars do the same at the tube.
- **Tracers** are thin, bright threads at night and fainter and shorter by day, as they really look.
- **Bullet impacts** are small and quick: a crown of dust and soil off the ground, a puff of stone dust and chips
  off a wall, a dry burst off sandbags, instead of the big bursts of before.
- **Smoke billows:** gun smoke and dust are shaded as clouds, lit on the sun's side and in their own shadow on the
  other, and no two come out round.

![A tank's main gun: a fireball of burning gas that rolls into smoke](changelog/v1.0.2/realistic-gunfire/tank-fireball.jpg)

![The smoke a tank's gun leaves: round puffs before, one billowing cloud now](changelog/v1.0.2/realistic-gunfire/tank-smoke-before-after.jpg)

![At night every shot lights up what's round it](changelog/v1.0.2/realistic-gunfire/night.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/realistic-gunfire/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/realistic-gunfire/layout-after.jpg)

</details>

#### A tactical survey map behind the menus

Menus sit over a calmer tactical map with labelled contours, heights and a numbered grid.

![The main menu in v1.0.0 (left) and now](changelog/v1.0.2/survey-map/before-and-after.jpg)

<details>
<summary>Explore this change</summary>

The living map behind the title, menu and loading screen is now a tactical survey sheet with lettered contours, spot heights and a numbered grid. It's calmer, the view pans slowly as clouds drift over, and now and then a burst of interference turns up a contact or a plan.

- **A survey sheet:** the map is drawn like a military survey of hill country seen from high up. Fine contours with a heavier index contour every fifth line, lettered with its height; spot heights on the summits; and the map grid numbered round the edges, with a ruler in the margins.
- **Calmer:** the lines are about as faint as the map on the splash screen, and the ground drifts at a quarter of its old speed, so it stays in the background.
- **The view pans:** the map slides slowly by as the view moves east, new ground is surveyed in from the right, and clouds drift over it, casting soft shadows.
- **It follows you:** instead of a hill rising under the cursor, the whole map leans a little after it. A click sends a faint ring across the map instead of a ripple.
- **The map at work:** every few seconds a burst of interference flashes across the map, and what it passes turns up for a few seconds: an enemy contact with its grid reference, a unit moving off along its track, or an axis of advance pencilled in to an objective.

![The main menu, after a survey has turned up a contact, a unit and an axis of advance](changelog/v1.0.2/survey-map/menu.jpg)

![A burst of interference crossing the map](changelog/v1.0.2/survey-map/interference.jpg)

![The title, just after the map wakes](changelog/v1.0.2/survey-map/title.jpg)

![The loading screen](changelog/v1.0.2/survey-map/loading.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/survey-map/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/survey-map/layout-after.jpg)

</details>

### Fixed

#### Boats come about for a destination astern

Boats ordered behind themselves turn toward the destination instead of continuing the wrong way.

<details>
<summary>Explore this change</summary>

A boat sent somewhere straight behind it now turns round and goes there, instead of sailing off the other way with its men still aboard. Wheeled vehicles turn round sooner for a point behind them too.

- An RHIB, gunboat or patrol ship lying still and sent back the way its stern points could hold its course and keep
  going the wrong way for good, so a landing party never reached its beach. Now it puts the helm over and comes
  round, the enemy's boats as well as yours.
- Trucks, cars and other wheeled vehicles sent somewhere behind them turn round on full lock straight away, rather
  than rolling on ahead before they start to turn.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/boats-come-about/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/boats-come-about/layout-after.jpg)

</details>

#### The Field Manual opens over the account card

The Field Manual and Settings stay above the account card, keeping their controls accessible.

![The Field Manual from the menu, its search and Close button in the clear](changelog/v1.0.2/field-manual-on-top/field-manual.jpg)

<details>
<summary>Explore this change</summary>

Opened from the menu, the Field Manual and Settings now cover everything behind them, so the account card no longer hides the manual's side filter, search and Close button.

- The account card and the menu's notices sat on top of the Field Manual and Settings when they were open from the
  main menu. Both now come to the front as they open (a join invitation still shows over them).

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.2/field-manual-on-top/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.2/field-manual-on-top/layout-after.jpg)

</details>

## v1.0.1: Tons of stuff 2

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.1)

### New

#### Ranks and insignia

Earn experience in signed-in battles, climb 50 ranks and unlock patches for your callsign.

![Your insignia: the patches you've unlocked, and the ones still to come](changelog/v1.0.1/ranks-and-insignia/collection.jpg)

<details>
<summary>Explore this change</summary>

Sign in and every battle you fight earns XP. Climb 50 ranks from Recruit to General of the Army, and each one unlocks a military patch to wear beside your callsign.

- **XP:** every battle you fight while signed in counts, the longer the better, and a win is worth half as much again. Leaving early still earns half. Battles under two minutes, and battles you only watch, don't count.
- **50 ranks:** Private, Corporal, Sergeant, Staff Sergeant, Master Sergeant, Lieutenant, Captain, Major and Colonel, five grades each, then the five grades of general. The first comes in a battle or two.
- **Insignia:** you start with ten patches, one for each branch of the army, and every rank adds its own, from subdued training patches up to the generals' gold stars. Another 100 are on show but locked for now: medals, badges, ribbons, and company patches in the style of the Vietnam war.
- **Wear one:** click the patch on the account card at the top right of the main menu to open your collection and pick one. Players in the lobby see it beside your name, and the after-action report shows what each battle earned.
- **On the website:** the Insignia section shows the same collection, and lets you pick your insignia there too.

![A promotion in the after-action report, and the patch that comes with it](changelog/v1.0.1/ranks-and-insignia/promotion.jpg)

![All 160: starter and rank patches, then the awards and unit patches still locked](changelog/v1.0.1/ranks-and-insignia/all-insignia.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.1/ranks-and-insignia/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.1/ranks-and-insignia/layout-after.jpg)

</details>

#### Error reports

Optional automatic error reports help developers diagnose failures and crashes.

![The switch, at the bottom of Settings > Interface](changelog/v1.0.1/error-reports/send-error-reports.jpg)

<details>
<summary>Explore this change</summary>

When something goes wrong in the game, or it crashes, it now tells the developers what failed and where, so it can be fixed. Nothing about you is sent, and Settings turns it off.

- **What's sent:** what went wrong and where in the game's code, the game's version, your operating system and
  graphics card, and whether you were in the menus or a battle.
- **What isn't:** your name, callsign, account, files or address. Paths on your computer are taken out before
  anything is sent.
- **Crashes** are sent the next time you start the game.
- **To turn it off:** Settings > Interface > Send error reports.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.1/error-reports/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.1/error-reports/layout-after.jpg)

</details>

#### Rejoin a battle you dropped out of

Return to your side and surviving force after a dropped connection, crash or accidental departure.

![Back on the main menu after dropping out: Rejoin gets you back into the battle](changelog/v1.0.1/rejoin-a-battle/rejoin-card.jpg)

<details>
<summary>Explore this change</summary>

Lost your connection, crashed or left by mistake? The main menu now offers Rejoin for as long as the battle lasts, and you're back on your side with whatever of your force is still fighting.

- **Rejoin from the main menu:** after a lost connection, a crash or Leave Battle, a card in the corner says whose battle you left and when, with **Rejoin**. It's still there after you restart the game, and **Forget** clears it.
- **Your own place back:** the same side and colour, and your squads and vehicles that are still fighting, including units you'd queued that came out while you were gone.
- **While you're away** your teammates command your forces, or the AI if nobody is left on your side. When you come back, an AI that was only standing in for you hands everything back.
- **Closed battles too:** a battle closed to new players, behind a password or with every seat taken still lets its own players back in, without asking for the password again.
- **In missions** you get your share of the force back.
- **One record for the whole battle:** the after-action report and your service record count what you did before and after you dropped out as one, and if the battle ended while you were away, you get its report when you rejoin.
- **After a crash** you can rejoin straight away: the host lets your old connection go as soon as you're back, instead of waiting a minute or more for it to time out.
- **HQ reserves** go to a commander who is still in the battle, not to one who has left.
- Playing online needs this version on every computer in the battle.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.1/rejoin-a-battle/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.1/rejoin-a-battle/layout-after.jpg)

</details>

#### A server browser, and a lobby that shows who's coming

Browse online and local battles, then see teams, available seats and player readiness before starting.

![Joining a battle and the lobby, before and after](changelog/v1.0.1/server-browser/before-and-after.jpg)

<details>
<summary>Explore this change</summary>

Find any battle being hosted, online or on your own network, in a proper server browser. Hosting sets up co-op, versus or a mission (with a password if you like), and the lobby shows who's on which side, the seats left, who's connecting and who's ready.

- **Server Browser** (it replaces Join Game) lists every battle being hosted: its name, host, mode (and side or
  mission), players and seats, whether it's waiting in the lobby or already running, and how good the connection
  should be. Search it, filter it, sort it by any column; it keeps itself up to date. Double-click a battle to join.
- **Battles on your own network** show up there too, marked LAN, even with no internet.
- **Host a Battle** (it replaces Host Multiplayer): pick co-op against the AI, versus, or a mission; your side; how
  many seats; the time of day; and who can join: anyone, friends with a password, or only your network.
- **Host Co-op on a mission** now lists it in the server browser, so friends can find it without your IP address.
- **The lobby** shows both sides with every player, where the AI will play, the open seats, anyone still connecting,
  and who's ready. Players press Ready; the host can change the settings, remove a player and start when they like.
  You hear a chime when someone arrives, and the taskbar flashes if the game is in the background.
- **Copy invite link** in the lobby gives a link to send a friend: it opens the battle on the website, and Join
  there starts the game and brings them in.
- **Joining shows each step** as it happens, asks for the password if there is one, and says plainly what went wrong
  if it can't get in.
- Players with the same name get a number, so two "Commander"s can tell themselves apart.

![The server browser: every battle being hosted, with its mode, players, status and connection](changelog/v1.0.1/server-browser/browser.jpg)

![Hosting: co-op against the AI, versus or a mission, and who can join](changelog/v1.0.1/server-browser/host.jpg)

![The lobby: both sides, the seats still open, who's ready, and an invite link](changelog/v1.0.1/server-browser/lobby.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.1/server-browser/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.1/server-browser/layout-after.jpg)

</details>

### Improved

#### Battles and the game start sooner

Spend less time waiting for the game to launch and for the host to prepare a battle.

<details>
<summary>Explore this change</summary>

The host lays out a new battle about a second faster, and the game is ready about half a second sooner after you launch it.

- **New battles:** the routes soldiers and vehicles plan across the map are now worked out on all of your
  processor's cores at once, instead of one.
- **Launching the game:** its sounds are made in the background while the menu comes up, instead of holding it up.
  Each sound is now the same every time you play.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.1/faster-start/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.1/faster-start/layout-after.jpg)

</details>

## v1.0.0: Tons of stuff

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v1.0.0)

### New

#### Battle statistics and the after-action report

Review the battle at a glance, then explore commanders, units and the moments that changed the fight.

![The end of a battle: the result, and your rating](changelog/v1.0.0/after-action-report/victory.jpg)

<details>
<summary>Explore this change</summary>

Hold Tab for your side's figures as the battle goes. When it ends, the result slams onto the screen, your rating fills its bar, and the after-action report shows the whole battle: both sides head to head, every commander rated, every unit, and how the fight swung.

- **Hold Tab** for the battle statistics; a tap still opens the tactical map. **Esc > Battle Statistics** keeps them open. Until the battle is over, the enemy's figures are classified.
- **The end of a battle** greys out the battlefield behind a banner: VICTORY or DEFEAT lands with a hit, your rating fills its bar, and the report rises into place. Click to skip.
- **Summary:** the two sides head to head on kills, losses, vehicles, buildings, the value of what each destroyed, accuracy, prisoners, FOBs and towns taken, wounded saved and supply; honours such as Most valuable, Marksman and Tank hunter; and the soldiers with the most kills.
- **Commanders:** every player and AI gets a rating out of 100, mostly what they destroyed against what they lost, then their marksmanship and their share of the fight. Click one to see how it was made, and everything they did.
- **Units:** every squad and vehicle with its kills, losses, men still standing, time in action and fate.
- **Timeline:** men, vehicles, kills and supply over the whole battle, with FOBs, towns, vehicles lost and fire missions marked. Hover for the figures at any moment.
- Every tab comes in row by row: numbers count up, bars and dials fill, honours land one at a time, and the lines draw themselves.
- Kills go to whoever did them, fire support and mines included, even when a wounded man bleeds out later.

![The after-action report: head to head, honours and the soldiers who stood out](changelog/v1.0.0/after-action-report/report-summary.jpg)

![Every commander rated, and what the rating is made of](changelog/v1.0.0/after-action-report/report-commanders.jpg)

![How the battle swung](changelog/v1.0.0/after-action-report/report-timeline.jpg)

![Hold Tab in a battle for your side's figures so far](changelog/v1.0.0/after-action-report/battle-statistics.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/after-action-report/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/after-action-report/layout-after.jpg)

</details>

#### A changelog for every release

Find out what each release changes through notes on the website, linked from the game's update notice.

![An update downloaded and ready, with a link to what's in it](changelog/v1.0.0/changelog/whats-new.jpg)

<details>
<summary>Explore this change</summary>

Every release now comes with a changelog: what changed and why it matters, with screenshots. It's on the website, and the game's update notice links straight to it.

- **The website's new Changelog page** lists every release, newest first: its name, the date, a summary, and each change with its screenshots. The front page shows what's new in the latest.
- **What's new in the game:** the update notice has a button that opens the changelog for the version it's installing.
- **The release notes on GitHub** are the same changelog.
- **Updates check the Frontline server first** for the latest version, so the game, the website and the server always agree on what's current.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/changelog/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/changelog/layout-after.jpg)

</details>

#### Field defences rebuilt, and four new ones

Build more recognizable fieldworks, including new HESCO walls, barricades, camouflage nets and ammo caches.

![Wire, tank traps, minefields and concrete walls, before and after](changelog/v1.0.0/field-defences/before-and-after.jpg)

<details>
<summary>Explore this change</summary>

Sandbags, wire, tank traps, minefields, walls, nests, pits, bunkers and towers all look like the real thing now. New: HESCO walls, Rebel barricades, camouflage nets and ammo caches.

- **Sandbags** are stacked the way soldiers really lay them, and each side fills its own: tan and olive bags for the Coalition, hessian and white feed sacks for the Rebels.
- **Barbed wire** is now three coils of razor wire on steel pickets (wooden stakes for the Rebels). **Tank traps** are steel hedgehogs standing on three legs.
- **Minefields** are buried under loosened earth inside a taped cordon with red warning triangles. Only your own side ever sees them.
- **Concrete walls** are now rows of T-wall slabs. Mortar pits, AT posts, bunkers and watchtowers get proper weapons, bracing, ladders, roofs and earth banked against their walls.
- **New: HESCO barrier** (Coalition): earth-filled cells, chest high. Stand and fire over it. It stops even a .50 cal, and vehicles can't get through.
- **New: Barricade** (Rebels): drums, tyres, rubble and scrap, chest high. Stand and fire over it. A tank shoves it aside, and the tyres burn with thick black smoke.
- **New: Camouflage net** (both sides): put it over a gun pit, a mortar or a parked vehicle. Enemies on the ground or in the air have to come twice as close to spot what's under it. It doesn't stop bullets.
- **New: Ammo cache** (both sides): men within 7 m top up their rounds, grenades and rockets until it runs dry, and soldiers out of ammo head for it before the FOB. If it's destroyed, it explodes, and rounds keep going off for a few seconds.
- The computer opponent builds all four.

![Two new chest-high walls: the Coalition's HESCO barrier and the Rebels' barricade](changelog/v1.0.0/field-defences/hesco-and-barricade.jpg)

![A camouflage net over a parked car](changelog/v1.0.0/field-defences/camouflage-net.jpg)

![An ammo cache behind a minefield's marker tape, beside an MG nest](changelog/v1.0.0/field-defences/ammo-cache.jpg)

![MG and .50 cal nests](changelog/v1.0.0/field-defences/gun-nests.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/field-defences/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/field-defences/layout-after.jpg)

</details>

#### Change any key

Find and change any keyboard action, with two bindings per action and individual resets.

![Settings > Controls: every action by category, with two keys each](changelog/v1.0.0/rebindable-controls/controls.jpg)

<details>
<summary>Explore this change</summary>

Every key the game uses can now be changed in Settings > Controls: grouped by category, two keys per action, with a search box and a reset for each.

- **Every action, by category:** camera, saved views, orders, abilities and fire support, building, control groups, co-commanders, interface, and the observer's controls. The mouse's own controls are listed at the end.
- **Two keys for each**, including combinations with Ctrl, Shift or Alt, a modifier on its own, and the mouse's side buttons. Click a key and press the new one; Esc cancels, right-click clears it.
- **A key that's already taken** moves to the new action, the page says which action lost it, and Undo puts it back.
- **Search** for an action or a key, reset one action, or reset everything.
- **The hints follow your keys:** the command card, the controls help (F1), tooltips and the loading screen's tips all show the keys as you've set them.
- **Two new optional keys:** one to ping at the cursor (hold it for the ping wheel), and one to step through your co-commanders' views.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/rebindable-controls/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/rebindable-controls/layout-after.jpg)

</details>

#### Interface themes, and the living map in battle

Choose an interface palette that suits you, with matching menus and a tactical frame over the battlefield.

![Night Vision, Thermal, Arctic and Dusk](changelog/v1.0.0/interface-themes/themes.jpg)

<details>
<summary>Explore this change</summary>

Pick a theme for the whole interface in Settings > Interface: Field Brass, Night Vision, Thermal, Arctic or Dusk. Panels get a new tactical frame, and the living map now shows through behind the menus in a battle.

- **Five themes:** Field Brass (the original), Night Vision, Thermal, Arctic and Dusk. Each recolours the interface and the living map's contour lines; green, red and yellow still mean what they always did.
- **Changes live:** the interface recolours as soon as you pick a theme, and the map's colours flow into the new ones.
- **A tactical frame:** panels have accent brackets on their corners, like the crosses on the map's grid, and a faint glow. The button under the cursor glows too.
- **The map in battle:** the Esc menu, the help, the settings and the end of the battle sit over a see-through version of the living map, with the battlefield showing through. At the end of a battle a wave wakes it from the middle of the screen.

![The Esc menu in a battle, over the map (Night Vision)](changelog/v1.0.0/interface-themes/battle-menu.jpg)

![The end of a battle (Thermal)](changelog/v1.0.0/interface-themes/victory.jpg)

![Choosing a theme in Settings > Interface (Dusk)](changelog/v1.0.0/interface-themes/settings.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/interface-themes/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/interface-themes/layout-after.jpg)

</details>

#### A living map behind the title and menu

A moving topographic map brings the title, menus and loading screen to life.

![The title, just after the wave has woken the map](changelog/v1.0.0/living-map/title.jpg)

<details>
<summary>Explore this change</summary>

The title screen, the main menu and the loading screen now sit on a living topographic map: its ground slowly shifts, its contour lines glow in changing colours, and it reacts to your cursor.

- **The map moves:** hills slowly drift, merge and part, and the contour lines slide up and down the slopes.
- **The colours change:** the lines turn through brass, ember, rose, violet, blue and jade over a minute and a half, blending across the screen.
- **It follows you:** the ground rises in a hill under your cursor, and a click sends a ripple across the map.
- **The title comes alive:** it starts exactly as the splash screen looks, then a wave runs out of the emblem and wakes the map. The title lifts away and the menu glides in. Click or press a key to skip it.
- **The loading screen:** a survey beam sweeps the map and the view closes in on the ground, then dives into it as the battle fades in.
- The menu's 3D gun position is gone; the map replaces it.

![The main menu, with a hill rising under the cursor](changelog/v1.0.0/living-map/menu.jpg)

![The loading screen, closing in on the ground](changelog/v1.0.0/living-map/loading.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/living-map/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/living-map/layout-after.jpg)

</details>

#### A service record, and a sign-in you can find

Sign in from the main menu to keep a battle history and reopen past after-action reports.

![The account card on the main menu](changelog/v1.0.0/service-record/account-card.jpg)

<details>
<summary>Explore this change</summary>

Sign in from the account card at the top right of the main menu. Signed in, every battle you fight goes on your service record, and you can open any of their after-action reports again.

- **Signing in** is now at the top right of the main menu, with **Create account** beside it. The end of a battle offers it too. You still don't need an account to play.
- **Your service record** keeps every battle you fight as a commander: what it was, your side, the result and length, your rating, kills and losses.
- **Service Record** on the main menu shows your career (battles, wins, kills, K/D, average rating and time in battle) and every battle, newest first. Click one for its after-action report.
- **Battles fought signed out** or offline wait on your computer (the last ten) and go on your record when you sign in.

![Your service record: your career, and every battle](changelog/v1.0.0/service-record/service-record.jpg)

![Any battle's after-action report, opened again](changelog/v1.0.0/service-record/past-report.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/service-record/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/service-record/layout-after.jpg)

</details>

### Improved

#### Gunfire that hits hard

Read a firefight through muzzle flashes, recoil, tracers and impacts that respond to the surface they hit.

![A tank and an IFV firing at night: the flashes light up the vehicles and the ground, and the shell's tracer streaks to its target](changelog/v1.0.0/gunfire-effects/night-armour.jpg)

<details>
<summary>Explore this change</summary>

Muzzle flashes, tracers, recoil and bullet impacts are rebuilt from scratch: every shot flashes and kicks, tracers glow in each side's colour, and what a round hits decides what flies off it.

- **Muzzle flashes:** a white-hot burst with a tongue of flame thrown out ahead, bigger for a machine gun and bigger
  again for a .50 or an autocannon. Each one lights up its surroundings for a moment, which is striking at night,
  and leaves a breath of smoke. Spent cases spin out of the rifle and pile up round a machine gun.
- **Recoil on every shot:** rifles kick back into the shoulder and the muzzle climbs, mounted guns jump on their
  mounts, and a tank's turret jolts back when the main gun fires.
- **Tracers** glow red for the Coalition and green for the Rebels, and stay visible however far out you zoom.
- **Impacts depend on what's hit:** earth spurts up with clods raining down, stone walls throw grit and chips,
  sandbags burst into dust, wood splinters, hedges and trees shed leaves, steel throws sparks, and water throws up
  a white splash. The impact shows when the round arrives, and now and then a round ricochets off and goes
  whining away.
- **Tank guns** fire with a blinding flash, a fireball, burning flecks, a rolling cloud of smoke and dust blasted
  off the ground. **Rockets** kick up a back-blast behind the launcher.
- Heavy firefights run about as fast as they did before.

![A tank's main gun by day](changelog/v1.0.0/gunfire-effects/tank-gun.jpg)

![Rounds landing in a field: earth spurting up, grit flying, dust hanging](changelog/v1.0.0/gunfire-effects/rounds-landing.jpg)

![The same moment before and after](changelog/v1.0.0/gunfire-effects/before-after-night.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/gunfire-effects/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/gunfire-effects/layout-after.jpg)

</details>

#### Water that looks like water, and sea battles to match

Fight across rolling water with breaking surf, boat wakes and vessels that visibly sink when destroyed.

[Watch: A burning boat settles into the sea as foam spreads around its hull. Recorded in the current build, October 2026.](https://web-production-5a4c1.up.railway.app/changelog/#v1.0.0) ([Direct MP4](https://raw.githubusercontent.com/Dynasty9/Frontline/main/changelog/v1.0.0/water-and-sea-battles/boat-sinking.mp4))

<details>
<summary>Explore this change</summary>

The sea rolls in and breaks on the beach, you can see the sand through the shallows, and boats leave real wakes. A boat that's sunk now goes down burning and leaves an oil slick, instead of just vanishing.

- **The sea:** a swell rolls in off the open sea, and boats rise and roll on the waves you see. Breakers spill along the beach, run up the sand and drain back, leaving it dark and wet.
- **See into the water:** sand shows through the shallows and the sea turns turquoise, then deep blue farther out. Rivers and ponds are murky.
- **Light on the water:** the sky and clouds reflect in it, the sun glitters off the ripples (a moon path at night, only a sheen under cloud), and rain dimples it with rings.
- **Wakes:** boats churn up white water astern and push a bow wave out in a V; fast boats throw spray. A boat hidden in the fog of war hides her wake too.
- **Sinking:** a boat that's sunk blows up, lists over and goes down by the bow or the stern, burning until the water closes over the fire. Foam boils up where she went, and an oil slick spreads with wreckage drifting in it.
- **Fire on the water:** shells throw up a column of spray and leave a ring of foam, bullets kick up white spouts, and a shell that hits a boat bursts in flame instead of a splash.

![Gunboats off the beach: their wakes, the swell, and the shallows going from turquoise to deep blue](changelog/v1.0.0/water-and-sea-battles/sea-battle.jpg)

![The patrol ship lying off the beach while a boat burns in the surf](changelog/v1.0.0/water-and-sea-battles/patrol-ship.jpg)

![The harbour: clear shallows over the sand, surf running up the beach](changelog/v1.0.0/water-and-sea-battles/harbour.jpg)

![Before and after: the harbour and the river](changelog/v1.0.0/water-and-sea-battles/before-after.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/water-and-sea-battles/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/water-and-sea-battles/layout-after.jpg)

</details>

#### Towns in the help and loading tips

Learn how towns are captured and supplied through in-game help and loading tips.

<details>
<summary>Explore this change</summary>

The in-game help (F1) now explains towns: how to take one, what holding it gives you, and that you can click a dump for its details.

- **F1 help:** a new Towns line covers taking a town, what it gives you, and clicking its dump. The Supply line points at the income shown in the top bar.
- **Loading screen:** two new tips point new players at the villages, and warn that a town shelled to ruins gives far less.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/towns-in-help/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/towns-in-help/layout-after.jpg)

</details>

### Fixed

#### No network error when more players join

Additional players can join a multiplayer battle without triggering network errors for everyone else.

<details>
<summary>Explore this change</summary>

In a battle with three or more players, everyone else's game reported a network error each time another player joined. It no longer does.

- **More players:** a third or later player joining no longer sets off an error on the other players' games.
- **Long map builds:** every player's connection to the host still waits patiently while the host lays out the map,
  so nobody is dropped before the battle starts.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v1.0.0/joins-with-more-players/layout-before.jpg)

![After: new changelog layout](changelog/v1.0.0/joins-with-more-players/layout-after.jpg)

</details>

## v0.1.8: Co-commanders

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.8)

In co-op you can see what the other commanders on your side are doing: where they're looking, what they've selected and what they're about to order. Pings and map sketches let you talk without typing.

### New

#### See what your co-commanders are doing

See teammates' selections, attention and planned actions so you can coordinate attacks and fire support.

![Two commanders: one aiming artillery, one digging a trench line, with their views, pings and the Command Net](changelog/v0.1.8/co-commanders/co-commanders.jpg)

<details>
<summary>Explore this change</summary>

Each commander on your side gets a colour, and you see where they're looking, their cursor, what they control and what they're about to commit to, so two of you don't shell the same wood or storm the same house.

- **Where they're looking:** a viewfinder on the ground labelled with their name, a wedge on the minimap, and a marker at the edge of your screen when they're looking elsewhere. Click it to look there.
- **Their cursor**, with a tag saying what they're doing: "Digging a trench line", "Aiming 155 mm Artillery", "Ordering an attack".
- **What they control:** their name and colour in the order of battle, their initials on their units' symbols, and a ring round whatever they have selected.
- **What they're about to do:** the building they're placing, the line they're dragging out, or a fire mission's target area with a hazard sign.
- **The Command Net** (top right) lists each teammate's latest move, with buttons to look at their view or follow it live.
- When a teammate builds, calls in support, trains a unit or starts research, the rest of the side is told, so everyone knows where the shared supply went. Settings > Interface can turn all of this off.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.8/co-commanders/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.8/co-commanders/layout-after.jpg)

</details>

#### Pings and map sketches

Point out threats, request help and sketch plans directly on the shared battlefield and minimap.

<details>
<summary>Explore this change</summary>

Mark an enemy, a unit or a spot with a ping, pick a call from the ping wheel, or draw on the map for your side.

- **Ping:** Alt + click on the battlefield or the minimap. A ping on an enemy sticks to him while he's in sight.
- **Ping wheel:** hold Alt and the left button, then let go on attack, on my way, need support, danger, defend or look. "On my way" draws a line from your units to the spot.
- **Sketch:** Alt + right-drag draws a line your side can see, on the battlefield or the minimap.
- **Space** jumps to the newest alert or ping. Pings chime and go in the message log.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.8/pings/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.8/pings/layout-after.jpg)

</details>

## v0.1.7: Window Size

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.7)

The game opens at the window size you chose, and the squad card fits even at the largest interface scale.

### Fixed

#### The game opens at the window size you chose

Frontline opens at your chosen window size, or maximizes when that size will not fit your screen.

![A 4:3 screen at the default and largest scales](changelog/v0.1.7/window-size/four-three.jpg)

<details>
<summary>Explore this change</summary>

Settings > Display > Window size was saved but ignored at launch, so the game always opened small. Now it opens at your size, and maximises if that doesn't fit your screen.

- The window opens at the size you picked, so the interface (which follows the window) is the size you expect from the start.
- If the size doesn't fit your screen with its title bar, the window is maximised instead of being pushed off the top.

![An ultrawide screen at the largest scale](changelog/v0.1.7/window-size/ultrawide.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.7/window-size/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.7/window-size/layout-after.jpg)

</details>

#### The squad card fits a narrow panel

Attack stages and squad orders remain readable together at the largest interface scale.

<details>
<summary>Explore this change</summary>

At the largest interface scale, an attack's PLAN › MOVE › ASSAULT › SECURE steps were drawn over the squad's orders. Now they move to a line of their own when there's no room.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.7/squad-card/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.7/squad-card/layout-after.jpg)

</details>

## v0.1.6: Towns and Supply

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.6)

The town and every village now have a supply dump worth fighting for. Hold one and it sends trucks of supply to your nearest FOB; lose it and the enemy gets them.

### New

#### Capturable towns that give supply

Capture settlements to produce supplies, then protect the trucks bringing them back to your FOB.

![A village's supply dump, flying the holder's colours](changelog/v0.1.6/towns/village-dump.jpg)

<details>
<summary>Explore this change</summary>

Each village and the town has a named supply dump. Hold the ground round it and the place is yours: it produces supply, and its own truck drives it to your nearest FOB.

- **Eleven places to take:** the town and ten villages, each with a name. Nobody holds them at the start.
- **Taking one:** have men inside its ring with none of the enemy's. A squad takes a village in about 30 seconds and the town in about 50, faster with more men. With both sides inside, the capture freezes, and the holder is warned as soon as the enemy starts.
- **Supply:** a held village makes 24 a minute and the town 60. Shelled or burnt houses cut that. Whatever's in the dump changes hands with the town.
- **The town's truck** drives each load to your nearest FOB on a road of its own, which can be ambushed or blocked like any supply road. A destroyed truck loses its load.
- **More reasons to hold them:** you can build a FOB near a town you hold, your men refill ammunition at its dump, and it gives you sight around it. Prisoners can tell you about towns and their trucks.
- **The AI goes for them too:** it sends squads to take towns from the start, holds them, and counts enemy-held towns as targets.

![Selecting a dump: who holds it, its stock, and its truck](changelog/v0.1.6/towns/village-selected.jpg)

![The town square, before and after](changelog/v0.1.6/towns/town-square.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.6/towns/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.6/towns/layout-after.jpg)

</details>

### Improved

#### A clearer supply picture

See which towns support your force, how much they produce, and where their delivery trucks are going.

<details>
<summary>Explore this change</summary>

The top bar shows your income per minute and how many towns you hold, and the order of battle lists each town's stock, rate and truck.

- **Top bar:** income per minute beside your supply, and **TOWNS 3 / 11**.
- **Town lines** beside the FOB lines show each town's stock and rate and where its truck is going. A town being taken, or whose truck was destroyed or blocked, gets a red line of its own.
- **On the minimap** each town is a flag in its holder's colour inside its ring, and the ring fills with the colour of whoever is taking it.
- **On the battlefield** each town has a name plate, its ring is drawn on the ground when the camera is near, and a capture bar shows over the dump.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.6/supply-picture/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.6/supply-picture/layout-after.jpg)

</details>

## v0.1.5: Roaring Fires

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.5)

Fires roar and crackle instead of surging like surf, and many explosions at once no longer distort.

### Fixed

#### Fires roar instead of surging

Burning buildings produce a steady roar and crackle instead of a repeated swell and fade.

<details>
<summary>Explore this change</summary>

Burning buildings had the same rolling-surf sound the wind used to have. Now a fire is a steady roar with crackles on top.

- The roar sits in the middle of the range instead of a low rumble, at the same loudness as before.
- It loops without a dip or a jump.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.5/fire-sound/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.5/fire-sound/layout-after.jpg)

</details>

#### No more distortion when shells land together

Overlapping explosions no longer overload the sound output and distort.

<details>
<summary>Explore this change</summary>

When several explosions went off at once the sound could clip. A limiter on the master volume now holds it just under the top, and everyday levels are unchanged.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.5/explosion-clipping/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.5/explosion-clipping/layout-after.jpg)

</details>

## v0.1.4: Reconnaissance

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.4)

You can see what your side can see: the fog of war is drawn on the battlefield and the minimap. Aircraft spot as they fly, and recon flights, overwatch drones and manned watchtowers push the fog back.

### New

#### A fog of war you can see

See where your side has eyes on the ground and where enemy positions are only last-known reports.

![The fog of war in a bridgehead battle](changelog/v0.1.4/fog-of-war/fog-of-war.jpg)

<details>
<summary>Explore this change</summary>

Ground your side can't see right now is drawn darker on the battlefield and the minimap, so you know where your vision ends and where you need eyes.

- The edge is soft, aircraft overhead aren't darkened, and at night it's lighter because everything is dark already.
- **What you see darkened is exactly what's hidden from you:** enemies inside it don't show.
- **Last-known positions:** an enemy anyone on your side has seen stays marked where it was last seen for 90 seconds, with how long ago.
- The new eye button in the map layers turns the fog off.

![The same moment before: nothing showed where your vision ended](changelog/v0.1.4/fog-of-war/before.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.4/fog-of-war/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.4/fog-of-war/layout-after.jpg)

</details>

#### Aircraft that spot, recon flights and overwatch drones

Use aircraft and overwatch drones to reveal ground ahead of your troops.

![A recon pass lights a strip over the Rebel positions](changelog/v0.1.4/recon-flights/recon-pass.jpg)

<details>
<summary>Explore this change</summary>

Every aircraft now reveals the ground it flies over. New fire-support calls fly recon passes along a line you draw, or put a drone overhead to watch one spot.

- **Aircraft spot as they fly:** bomb runs, gun runs, gunships and armed drones all reveal what's around them. The minimap shows every aircraft.
- **Recon passes** (from minute two): the Coalition's A-149 Gryphon flies fast and high, the Rebels' Caesar spotter flies slow and low. Drag out a line; the strip they fly over stays lit for six seconds.
- **Overwatch drones** (from minute four): an unarmed drone circles a spot for about a minute and shows what's around it.
- **Watchtowers** see further, and further still with a lookout up them. Placing one shows its reach.
- **The Rebels get a drone too:** the AR-2 Tayran quadcopter, at the Helipad.
- The enemy is warned when a recon flight or overwatch drone comes over, and the AI calls recon flights before it attacks ground it can't see.

![The Caesar spotter plane](changelog/v0.1.4/recon-flights/spotter-plane.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.4/recon-flights/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.4/recon-flights/layout-after.jpg)

</details>

## v0.1.3: Soundtrack

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.3)

A synthesised orchestral soundtrack that follows the fighting, a volume slider for each kind of sound, and wind that sounds like wind.

### New

#### A soundtrack that follows the fighting

The score builds with the fighting, relaxes during quieter moments, and responds to victory or defeat.

<details>
<summary>Explore this change</summary>

Music, made in code like everything else: a theme for the menu, and a battle score that builds as the fighting heats up and eases off in the lulls.

- **Instruments:** strings, horns, a wordless choir, piano, timpani, a war drum and a snare, played through a concert-hall reverb.
- **The menu** has a two-minute theme in D minor.
- **In battle** the score comes in layers: strings and a few piano notes when it's calm; a low-strings pulse, drums and horns as the fighting grows. After a long stretch at full intensity it eases off, and in quiet spells it rests.
- **Victory and defeat** each get a short sting.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.3/soundtrack/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.3/soundtrack/layout-after.jpg)

</details>

### Improved

#### A volume slider for each kind of sound

Balance music, effects, ambience and interface sounds separately, or mute the game while it is in the background.

![Settings > Audio](changelog/v0.1.3/audio-settings/audio-settings.jpg)

<details>
<summary>Explore this change</summary>

Settings > Audio has separate sliders for music, effects, ambience and the interface, plus a switch for music in battle and one to mute the game in the background.

- **Master, Music, Effects, Ambience and Interface**, each on its own slider.
- **Music in battle** can be switched off while keeping the menu music.
- **Mute in the background** silences the game when you switch away.
- The sliders follow your ears: halfway sounds about half as loud.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.3/audio-settings/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.3/audio-settings/layout-after.jpg)

</details>

### Fixed

#### Wind that sounds like wind, not surf

Hear irregular gusts and distant fighting instead of a repeating surf-like ambience.

<details>
<summary>Explore this change</summary>

The ambience used to sound like waves breaking. Now it's rushing air with gusts that come and go, over far-off artillery and gunfire.

- The wind no longer swells and fades on a fixed four-second cycle, or gets louder as you zoom out.
- The distant battle is far-off thumps and bursts instead of a low rumble.
- Wind, rain and the distant battle loop without a seam.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.3/wind/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.3/wind/layout-after.jpg)

</details>

## v0.1.2: Fire and Smoke

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.2)

Things catch fire now: woods, hedgerows, timber roofs and wrecks burn and spread it downwind. Explosions and smoke are bigger and look the part.

### New

#### Fire that spreads

Fire spreads through nearby flammable scenery, with the wind influencing where it takes hold next.

![A hedgerow and a grass fire, with smoke drifting downwind](changelog/v0.1.2/fire/fire-day.jpg)

<details>
<summary>Explore this change</summary>

Shells, bombs and burning wrecks set things alight. Fires take hold, roar, spread to whatever will burn nearby (much more readily downwind), and burn themselves out.

- **What burns:** trees, hedges, crates, watchtowers, log dugouts, tents and plank huts, timber roofs and parked cars. Stone, brick, concrete, earth, sandbags and steel don't.
- **What sets it off:** blasts (a shell or bomb often, a grenade rarely), cars that have been badly shot up, and destroyed vehicles, which now burn where they died.
- **Grass fires:** a heavy round in long grass or undergrowth can start a ring of low flames creeping outward over blackened ground.
- **Spreading:** at full blaze a fire jumps to what's nearby, so a hedgerow or a wood can go up one tree after another.

![The same fires at night](changelog/v0.1.2/fire/fire-night.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.2/fire/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.2/fire/layout-after.jpg)

</details>

### Improved

#### Bigger explosions and smoke

See the force of an explosion in its fireball and debris, followed by a continuous column of drifting smoke.

![Explosions before and after](changelog/v0.1.2/explosions-and-smoke/before-and-after.jpg)

<details>
<summary>Explore this change</summary>

Explosions throw a proper fireball and debris, and smoke rises as one billowing column instead of a string of puffs.

- Fireballs last long enough to see, and the bigger the round, the bigger the blast.
- Smoke from fires and wrecks rises as a continuous column and drifts with the wind.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.2/explosions-and-smoke/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.2/explosions-and-smoke/layout-after.jpg)

</details>

## v0.1.1: Interface Scale

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.1)

The interface grows with your window, stays sharp at any size, and can go much bigger without panels running into each other.

### Improved

#### An interface that's big enough, and stays sharp

Make the interface larger without blurring text or pushing essential controls into one another.

![Before and after, at 1080p](changelog/v0.1.1/interface-scale/before-and-after.jpg)

<details>
<summary>Explore this change</summary>

Interface scale now follows the size of your window, text and symbols stay crisp at any scale, and it goes much bigger without the panels overlapping.

- **Follows the window:** at 100% the interface takes the same share of the screen at any resolution, so it's bigger at 1440p and 4K than before.
- **Sharp at any size:** text and map symbols are drawn at the scale they're shown, not stretched.
- **Goes bigger:** the slider reaches the largest scale your window has room for (2× at 1080p, 2.67× at 1440p).
- **No collisions:** the minimap, selection panel and command card make room for each other, and the Field Manual and observer bar stay on screen.
- It follows window resizes and fullscreen switches as they happen.

![The largest scale, with Settings open](changelog/v0.1.1/interface-scale/largest.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.1/interface-scale/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.1/interface-scale/layout-after.jpg)

</details>

## v0.1.0: First Release

*16 October 2026* · [Release on GitHub](https://github.com/Dynasty9/Frontline/releases/tag/v0.1.0)

The first build you can download and play: the whole game as it stands, now with online play through Find Match, missions, camera controls from other RTS games, restyled soldiers, and a game that keeps itself up to date.

### New

#### Online play: Find Match and a list of battles

Find an open battle or host one for others to join, usually without configuring your router.

![Join Game: the battles being hosted, and connect by address](changelog/v0.1.0/online-play/join-a-battle.jpg)

<details>
<summary>Explore this change</summary>

Press Find Match to drop into an open battle, or host one for the next player to find. Join Game lists every battle being hosted, and most home routers need no setup.

- **Find Match** joins the best open battle (ones still in the lobby first, then the fullest). If there isn't one, it hosts a battle and lists it for others.
- **Join Game** shows every battle being hosted: its commander, how many are in it, and whether it's still in the lobby or already fighting.
- **No port forwarding for most players.** Your game and the host's are introduced to each other and connect directly; the game traffic never goes through a server. A few strict networks (some mobile and campus ones) can't be reached this way, and the lobby says so.
- **Join by address** still works for LAN and VPN games.
- **Accounts are optional.** Sign in beside your callsign and it's yours: no one else can register it, and battles you host show a tick.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.0/online-play/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.0/online-play/layout-after.jpg)

</details>

#### Missions

Play five objective-driven operations alone or with friends, with radio updates guiding the action.

![Kingpin, one of the missions](changelog/v0.1.0/missions/kingpin.jpg)

<details>
<summary>Explore this change</summary>

Five short operations with objectives and radio traffic, to play alone or in co-op.

- Each mission sets a side, a goal and a time of day, and ends in **Mission accomplished** or **Mission failed**.
- Play them alone, or host one for friends to join in co-op.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.0/missions/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.0/missions/layout-after.jpg)

</details>

#### The game keeps itself up to date

Get new versions in the background and restart when you are ready to play them.

![An update downloaded and ready](changelog/v0.1.0/self-updating/update-ready.jpg)

<details>
<summary>Explore this change</summary>

When a new version comes out, the game downloads it in the background, checks it, and asks you to restart. Quitting works too: the next launch is the new version.

- The menu shows the download's progress, then **Restart**.
- Every download is checked against the checksum published with the release before it's installed.
- If the game's folder can't be written to, it links to the download instead.
- The version you're running is shown at the bottom right of the menu.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.0/self-updating/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.0/self-updating/layout-after.jpg)

</details>

#### The Frontline website

Find live battles, join them in the game, and download Frontline from one website.

<details>
<summary>Explore this change</summary>

The battles being hosted right now, a Join button that opens the game and connects you, and the latest download.

- **Join from the browser:** click Join on any battle and the game opens (or the one you have open takes over) and connects you.
- **Downloads** for Windows and Linux, always the latest version.
- Start the game once after downloading, so your computer knows how to open the site's Join links.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.0/website/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.0/website/layout-after.jpg)

</details>

### Improved

#### Camera controls from other RTS games, and a clearer minimap

Keep your focus while zooming, orbit the battlefield, and use the whole minimap without buttons covering its edges.

![The new camera, tilted over a village](changelog/v0.1.0/camera-and-minimap/camera.jpg)

<details>
<summary>Explore this change</summary>

The mouse wheel zooms towards the cursor, middle-drag turns and tilts, and the minimap's edges aren't hidden under buttons any more.

- **Zoom toward the cursor:** whatever you aim at stays under the mouse.
- **Middle-drag** turns (left and right) and tilts (up and down). **Alt + middle-drag** grabs and drags the map.
- **Shift** pans faster, and panning eases in and out.
- **Backspace** (or the compass on the minimap) resets the view, **Ctrl + F** follows the selection, and **Ctrl + F5 to F8** save views that **F5 to F8** recall.
- Jumps to alerts, bases and groups glide instead of cutting.
- The minimap's buttons moved off the map, so its top row and right-hand column are visible.

![The minimap before and after](changelog/v0.1.0/camera-and-minimap/minimap.jpg)

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.0/camera-and-minimap/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.0/camera-and-minimap/layout-after.jpg)

</details>

#### Restyled soldiers

Recognize soldiers and their roles more easily from the battle camera, with clearer silhouettes and equipment.

<details>
<summary>Explore this change</summary>

Soldiers have a new look, after the early Metal Gear Solid games: chunkier, clearer silhouettes that read well from the battle camera.

- New proportions and gear for both sides, so riflemen, gunners and engineers are easier to tell apart at a glance.

</details>

<details>
<summary>Compare changelog layouts</summary>

Changelog presentation comparison, not gameplay: the top 1,000 pixels of this entry at the same 900-pixel viewport width. Open either image to inspect it.

![Before: old changelog layout](changelog/v0.1.0/restyled-soldiers/layout-before.jpg)

![After: new changelog layout](changelog/v0.1.0/restyled-soldiers/layout-after.jpg)

</details>
