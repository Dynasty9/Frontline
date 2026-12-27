# Recast and Detour against our own routes

A trial, not a change: nothing here is in the game. Recast builds a mesh of the ground men can walk on, Detour finds
routes over it, and DetourCrowd steers men round each other.

## 27 December 2026: leave it

**Keep our routes.** Detour finds the short ones much faster, but ours are cheaper to walk, already run between ticks,
and take changing ground more evenly. **Don't take DetourCrowd either**, but it showed up a real fault: men on the
march walk inside each other. **Look at Recast again if men are ever to walk about upstairs**, which our grid can't do.

### How it was measured

Recast 1.6.0, on a 4-core cloud machine. Two battles were recorded on 2 km maps: every route asked for, and every cell
that changed. Both sides then searched for the same routes over the same ground, one at a time, best of three.

- **Combat:** `--scenario=stress --units=480 --vehicles=20 --stress-mode=combat --stress-generated --seed=3`, 60 s.
- **AI battle:** `--aivai --seed=7`, 200 s. Small: 214 routes, and 45 men who moved.

Detour got our ground costs (in steps of 25 %) and each side's danger map. Its tiles were 32 m, on our own 1 m cells
unless it says so. "Cost to walk" is the length times what our grid says the ground costs.

### Routes

| Combat, mean us a route | how many | ours | Detour | Detour's cost to walk, against ours |
| --- | --- | --- | --- | --- |
| men, under 64 m | 3,757 | 297 | 22 | 30 % dearer (median of all routes 10 %) |
| men, over 800 m | 46 | 2,368 | 2,698 | 9 % dearer |
| vehicles, over 800 m | 11 | 2,137 | 1,274 | 23 % dearer |
| 600 random trips, those both found | 360 | 3,595 | 7,120 | 8 % dearer |

- **Short routes are 98 % of what a battle asks for, and Detour is 13 times faster at them.** That time is on other
  threads, about 0.7 ms a tick in all here, so the tick would gain little. It does say our own short routes could be
  much quicker: a man going 20 m pays for the costs to every entrance of the clusters at both ends.
- **Detour gave up on 79 of the 439 random trips that have a way**, by running out of search nodes. 65,535 is the most
  it can hold. No route in either battle hit that at these settings.
- **On 1 m cells 27 % of its routes cut into a blocked cell**, since it straightens the mesh's edges. Following the
  edges exactly stops that, and takes 6 ms a tile for men and 90 MB.
- **From the walls' true shapes on 25 cm cells** it found every man's route, as long as ours, in 65 us. A tile then took
  4.6 ms to rebuild, and the men's mesh alone 47 MB. The cost to walk wasn't compared there.

### Ground that changes

Combat, 60 s: 9,975 cell changes, 907 of them to what can be walked on. The rest only changed what it costs.

| ms a tick, on one thread | mean | p99 | worst |
| --- | --- | --- | --- |
| ours (`Nav.update_hier`) | 1.12 | 3.6 | 5.1 |
| Recast, every change | 1.43 | 14.5 | 25.2 |
| Recast, only changes to what can be walked on | 0.14 | 3.1 | 10.9 |

Recast's work wasn't spread over ticks or threads here, and could be. The last row needs the costs of fires and craters
looked up during the search instead of built into the mesh. DetourTileCache, its add-on for moving obstacles, wasn't tried.

### Men squeezing past each other

30 men in six squads swap sides through a 3 m gap. (0.4 m apart counts as inside each other.)

| | half across by | last across | man-seconds inside another |
| --- | --- | --- | --- |
| the game | 22.9 s | 34.2 s | 28 |
| DetourCrowd | 22.7 s | 30.2 s | 0.3 |

(The game's men form up, and walk at their own paces. DetourCrowd's all go at 3.4 m/s, so don't compare the times closely.)

- **In a crush it jams**: with 240 men the last took 56 s, and men still ended up inside each other.
- **It costs the tick**: 2.7 ms for 480 men marching over the combat map, 4.9 ms for 900.
- **The fault it shows is ours.** `Soldier._apply_sep` moves men apart only at a halt, so nothing keeps two men on the
  same way apart. Of moving men, 24 % in the AI battle and 5.5 % in combat had another within 0.4 m. One pair walked 495 m
  that way, for 150 s.
- **A push apart on the march looks enough.** A rough model of it, outside the game, took 240 men from the same gap to
  13.7 s for the last one, with under a third of DetourCrowd's overlap, at 0.09 ms a tick. Two men stuck on the
  wall's corner, which the game's own replanning would have to catch. It would change how battles play out.

### Buildings with floors

Upper floors are scenery now. Men reach a roof or a tower by a climb of their own (`Vantage`), to one of four places.
Our grid has one height per cell, so it can't hold a floor over another.

Recast can. A made-up three-storey house with stairs took 20 ms to build on 10 cm cells, held 9 kB, and gave the way from
the street to the top back room in 5 us. Eight men going up and eight coming down 1 m stairs all got there, in 39 s.
Godot already has Recast built in, so houses could have small meshes of their own beside our grid. The larger work would be
the rest: stairs and rooms in the models, and sight, cover, orders and the AI on each floor.
