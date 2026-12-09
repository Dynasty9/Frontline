# First Command: a playable tutorial for new players

Design, 2026-12-05. Status: awaiting approval.

## Intent

A player who has never seen Frontline should come out of their first ten
minutes having *done* each thing the game depends on, once, in a fight that
felt like the game. Today nothing on `main` teaches anything: Play vs AI opens
on a full battlefield with no direction, and the missions assume the controls.

The owner asked for a tutorial "the way a AAA game would" do it, chose to start
fresh rather than build on the open pull request #192 (Boot Camp), and chose a
playable prologue mission over hints in a real battle or Field Manual drills.

## Goals

- A first launch offers the tutorial before anything else; one click starts it,
  one click skips it, and it is never offered again after either.
- Every beat teaches one skill, shows exactly where to click or what to press
  (the player's own key binding), and waits until the player has done it.
- It plays as one short scripted fight with rising stakes, about 8 to 10
  minutes, not a list of drills on a range.
- A new player cannot lose it, and cannot get stuck.
- It loads in a second or two, not the full battlefield's half minute.
- It plays itself headless, so CI can prove it is completable.

## Non-goals

- Teaching everything. Vehicles, engineers' building, the XO and delegation,
  doctrine, control groups, the tactical map and naval play are named on the
  closing card and left to the Field Manual and the missions.
- Hints inside ordinary battles ("your supply is piling up"). The coach
  overlay built here is what those would use; they are a follow-up.
- Co-op. The tutorial is solo only.
- Voice acting. The instructor is text on the radio, as in the missions.

## Anti-goals

- Walls of text, or a modal the player must read before they may touch
  anything. A prompt is one sentence and one highlighted thing.
- Taking control away. The battle is never paused and the player is never
  locked out: prompts sit over a live game.
- A tutorial that existing players, test runs or CI trip over at launch.
- A second way of doing things the game already does (objectives, radio,
  markers, key names). The tutorial extends those.

## Constraints (from the code as it is)

- **The player's game is a client.** On desktop a solo mission runs in a
  headless child process (`LocalServer`); the mission (`MissionDirector`) runs
  there, and the player's process only draws. The mission cannot see the
  camera, the selection or which panel is open, and the HUD cannot see the
  mission except through `world.mission_info`.
- **The mission sees no orders today.** `MissionDirector` only polls world
  state. `World.execute_cmd` is where every order arrives.
- **Missions get the full map.** `MapDims.configure` allows the 256/512 m
  arenas only for scenarios.
- **A paused battle evaluates nothing.** Pausing a solo game freezes the
  host's tick, so a mission cannot complete a step while held, and only the
  client can pause. This design does not pause (see "Not dying").
- **Nothing is invulnerable**, and there is no player-facing "reinforce":
  supply is spent on buildings, on squads at a barracks, and on fire support.
  Missions today zero the FOB's supply and use it only for support.
- **Settings** persist only keys declared in `Settings.v`; a missing settings
  file is the only sign of a first launch. Pull request #387 uses the same sign
  for its graphics preset and will overlap in `Settings._load`.
- **Signal** (docs/UI.md) governs how the interface looks. **Keys** owns every
  binding: prompts ask it for the label and never name a key themselves.
- The menu and autoloads must not name game classes (`GameScripts`).

## Approaches

1. **A playable prologue mission, with a coach overlay** (chosen). Guarantees
   every new player has done each critical thing once. Costs the most: the
   overlay, a way for the mission to hear about screen-only actions, a small
   hand-laid map, and the mission.
2. **Hints inside the first Play vs AI battle.** Cheaper and never blocks, but
   a real battle is unpredictable: a new player can lose before the lesson.
3. **Short drills launched from Field Manual pages.** Good reference; nothing
   pulls a first-time player through it.

The owner picked 1. The overlay is built so 2 can reuse it later.

Within 1, two calls of the builder's making (the owner left the how to us):

- **Screen-only actions reach the mission as a command**, `{"t": "tut", "did":
  "<what>"}`, sent by the HUD when the player first pans, turns, zooms or
  selects during a step that wants it. The alternative, decoding the
  co-commander presence stream on the host, was dropped: it is unreliable
  transport and a headless host does not store it.
- **The tutorial cannot be failed**, rather than restarting failed beats from
  checkpoints. Restoring a fight to an earlier state is a large mechanism for
  one mission; a squad that cannot be wiped out, plus a relief section if the
  last fight goes badly, gives the same experience.
- **Nothing pauses** (builder's call, after review). An earlier draft held the
  battle while a prompt was read. Because the player's men cannot die while
  they are learning, there is nothing to protect them from by stopping time,
  and a frozen host cannot complete steps.

## The design

### What the player sees

**First launch.** When the menu first appears on a fresh install (no settings
file, not a test launch, not headless), a panel takes the centre of the menu in
Signal's style:

```
┌ FIRST COMMAND ──────────────────────────────────┐
  New to Frontline? Take a section through its
  first fight. About ten minutes.

  [ BEGIN ]                    Skip, I know the drill
└──────────────────────────────────────────────────┘
```

Begin starts the tutorial. Skip closes it. Either way it is not shown again
(`tutorial` setting: 0 not yet offered, 1 skipped, 2 finished). The tutorial is
also the first row under Missions, always.

**In the mission**, three things carry the teaching:

- **The instructor on the radio** (the existing radio line): one or two short
  transmissions per beat, in the missions' voice. Why, not which key.
- **The coach prompt** (new): one sentence and the key or mouse action,
  anchored beside the thing it is about, with a spotlight on that thing.
- **The objectives panel** (existing): the beat as an objective, ticking off.

```
                                   ┌ ATTACK-MOVE ──────────────┐
   ╔═══════════╗ ◄──────────────── │ Send 2 Section round the  │
   ║  [X]      ║   (the rest of    │ flank. They fight what    │
   ║ Attack-   ║    the screen     │ they meet.                │
   ║  move     ║    dims)          │  [ X ]  then click  Ⓑ     │
   ╚═══════════╝                   │                    5 / 9  │
                                   └───────────────────────────┘
```

A spotlight is a dim scrim over the screen with the target cut out, corner
ticks pulsing on the target. Targets are a HUD part (a command-card button, a
FIRES row, the minimap, the supply figure, the objectives panel), a unit, or a
place on the ground (the existing lettered ring, plus an arrow at the screen
edge when it is off screen). Reduce motion: no pulse, no fade.

### The beats

Set on a 512 m arena: a lane from the player's FOB, past a stone wall and a
farm, to a small village on a rise. Working title "First Command"; the
instructor is the platoon sergeant. Names are the builder's to settle.

| # | Beat | The player does | Done when |
|---|------|-----------------|-----------|
| 1 | Look around | pans, turns, zooms | each has been done once (no enemy is on the map yet) |
| 2 | Take command | selects 1 Section | it is selected |
| 3 | Move into cover | right-clicks the wall; the green/yellow/red dots are pointed out | the section is at the wall |
| 4 | Contact | nothing new: a picket in the farm opens fire, the section returns it; the prompt explains suppression | the picket is pinned, or 20 s have passed |
| 5 | Flank | selects 2 Section (arriving), attack-moves it to the farm's flank | the farm is clear |
| 6 | Fire support | calls mortars from FIRES on a dug-in machine gun covering the lane | the gun is destroyed |
| 7 | Take the village | orders both sections into the village | the village is taken; supply starts to arrive |
| 8 | Reinforce | selects the barracks at the FOB, trains a rifle section with the supply | the section is trained |
| 9 | Defend | puts the sections on Defend at the village edge; holds a counterattack | held for 90 s; mission won |

After the win, the usual end banner, then a closing card: what was not covered
and where to find it (Field Manual, the key for it), and two buttons, Play vs
AI and Missions. Finishing sets the setting to 2.

Safety: from the start until beat 9 none of the player's men can be killed
(per man: hits still suppress, and wound down to a floor). Beat 9 lifts that,
so the last fight has stakes; if the defence is down to its last few men a
relief section arrives and the hold completes. The missions' two automatic
failures (force wiped out, a held place lost) are off for this mission. There
is no fail state and no deadline. A beat whose target is lost (the player levels the
farm with mortars early, say) completes rather than hangs: every beat's "done
when" is a state of the world or an action, never a script position.

A player who already knows RTS games can move fast: a beat completes the
moment its condition is met, and no prompt ever has to be dismissed.

### How it works

**The mission** is an ordinary `MissionList` entry (`key: "tutorial"`, first in
the list, `solo: true` so the menu offers no co-op, `arena: 512`) with its
content in a file of its own beside `missions.gd`, dispatched from
`Missions.setup` and `Missions.drive` like the others. Its map is hand-laid the
way `MapGen.scenario` lays its set pieces; `MapDims` accepts the arena size for
a mission whose entry asks for it.

**Steps the mission cannot see.** `MissionDirector` gains a note of what the
player has done: `World.execute_cmd` passes every command to the mission
(`mission.on_cmd(peer, d)`), which covers real orders (move, attack-move,
support, train, defend) and the new `tut` reports (pan, turn, zoom, select).
A new objective kind, `do`, completes when its wanted action has been noted,
optionally with a check on the order (which squad, where). On autopilot the
director notes the screen-only actions itself.

**The coach.** Each objective may carry a coach entry: the prompt text with key
actions as `{attack_move}` tokens, a target id (`card:Attack-move`,
`fires:mortar`, `top:supply`, `minimap`, `squad:<eid>`, `struct:<eid>`,
`ground`), and which screen-only actions it wants reported. It rides to the client in `mission_info`. A new HUD
part, `HudCoach`, draws the prompt and spotlight, resolves target ids to screen
rectangles through one new HUD function (`Hud.rect_of(target)`), fills key
tokens through `Keys` (one new helper; rebinding updates a prompt on screen),
and sends the `tut` reports. It
knows nothing about this mission: any mission, and later ordinary battles, can
use it.

**Not dying.** A world-level guard the mission sets and clears: while it names
a team, damage to that team's soldiers stops at a floor. Server only.

**First launch.** `Settings` gains the `tutorial` key and knows a fresh
install; the menu shows the offer when the key is 0 on a fresh install and
writes it on either answer. Existing installs (a settings file without the
key) load as 1: they are never interrupted. Test launches, headless runs and
`--` switches that start anything never show it.

**The browser build** hosts in-process; the same path works. The offer follows
the same rule there as on desktop: only on a plain launch to the menu, never
when a link or a switch starts or joins something (builder's call).

### Testing

- Unit: `do` objectives and `on_cmd` noting; key-token filling; the damage
  floor; the settings key's three states and the fresh-install rule.
- `tests/tutorial.test.mjs` on the test port, loaded with `play: true`: each
  beat waits for the player (stepping time alone does not advance it), then
  advances on the order or report; an early kill of a beat's target does not
  hang it.
- A scenario-expectation style row: the mission on autopilot wins, every
  objective done, no script errors (short enough on the arena to run in CI,
  unlike the other missions).
- A HUD fixture that renders the coach at each kind of target, for the layout
  test and the screenshots.
- Renders (`tools/launch.py shot`, and Compatibility) of the first-launch
  offer, three or four beats, and the closing card; a short clip of one beat
  for the changelog entry.

### Also changes

`docs/FEATURES.md` (the tutorial, the coach, adding a coached step), README
("Your first battle" points at it), `docs/DEVELOPMENT.md` (test port: `tut`
reports), a changelog entry with the screenshots, and `Net.NET_VERSION` if the
mission list or `mission_info` change breaks old pairs.

## Left to the builder

- The exact ground: where the wall, farm, gun and village sit so each beat's
  fight reads from the default camera.
- The instructor's lines and every prompt's wording (sentence case, one
  sentence; docs/UI.md for the rest).
- Whether the FOB's barracks is pre-built or the beat-8 supply needs the
  missions' "supply pays only for support" rule relaxed for this mission, and
  whether the mission HUD shows train buttons today.
- How "the picket is pinned" is measured (suppression level over a time), with
  a time limit so beat 4 always moves on.
- The numbers: the damage floor, how few men trigger the relief, timings.
- Whether `NET_VERSION` needs the bump.

## Risks

- **#387 overlap** in `Settings._load`: whichever lands second rebases a few
  lines.
- **#192** adds a `do` objective kind and key tokens of its own. It should be
  closed if this lands; the two cannot both merge cleanly.
- **Spotlights on drawn parts.** Some HUD parts draw inside one `_draw` and
  expose no rectangle (the supply figure, ORBAT rows). `rect_of` needs each
  such part to publish the rectangle it drew.
