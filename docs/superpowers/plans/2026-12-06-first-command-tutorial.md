# First Command Tutorial Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A first-launch playable tutorial mission, "First Command", with a coach overlay that spotlights what to use, which a new player cannot fail.

**Architecture:** The tutorial is an ordinary mission (`MissionList` key `tutorial`) on a hand-laid 512 m arena, its content in `tutorial_mission.gd`. `MissionDirector` learns to note what the player did (orders through `World.execute_cmd`, screen-only actions as a `tut` command) and gains a `do` objective kind; each objective may carry a coach entry that rides to the client in `mission_info`, where a new `HudCoach` draws the prompt and spotlight. The menu offers it once on a fresh install.

**Tech Stack:** GDScript (Godot 4.7), Node test port tests (`tests/`), `tools/launch.py` for renders.

**Spec:** `docs/superpowers/specs/2026-12-05-first-command-tutorial-design.md`

## Global Constraints

- Tabs; explicit types where not obvious; comments say why, in plain language.
- Gameplay runs only on the host; gameplay randomness from `world.rng`; nothing gameplay hangs on `Time.*`.
- Map size from `MapDims`, never literals.
- Interface follows Signal (`docs/UI.md`): `UiKit` tokens and fonts, capitals for labels, mono for keys and figures, rules and corner ticks, no colour literals where a token fits, `reduce_motion` honoured.
- No keycode is named outside `Keys`: prompts use `{action}` tokens.
- The menu and autoloads never name a game class; load through `GameScripts`.
- The battle is never paused by the tutorial; no prompt needs dismissing.
- No fail state, no deadline, in mission `tutorial`.
- Existing installs, test launches, headless runs and launches that start or join something never see the offer.
- Changelog entry in `changelog/unreleased/`; never edit versions or `CHANGELOG.md`.

## Review Focus

1. Player kills a beat's target before the beat starts (mortars the farm early): the beat completes at once, the mission does not hang. Test in Task 2.
2. Player skips ahead (orders the village taken during beat 3): later beats still complete in order without the earlier action being needed twice. Test in Task 2.
3. A rebound or unbound key in a prompt: the prompt shows the new label, or "unbound" rather than an empty key cap. Test in Task 3.
4. A coach target that is not on screen or does not exist (the FIRES row before support is on call, a dead squad): no spotlight, the prompt still shows, no script error. Test in Task 3.
5. A settings file from before this change: `tutorial` reads 1 (never offered). A fresh install reads 0. Test in Task 4.

---

### Task 1: The mission hears what the player does, and can keep his men alive

**Files:**
- Modify: `scripts/game/missions/mission_director.gd`
- Modify: `scripts/game/core/world.gd` (`execute_cmd`, new `spare_team`)
- Modify: `scripts/game/soldiers/soldier.gd` (`take_damage`)
- Test: `tests/unit/tutorial_rules.gd`

**Interfaces (produces):**
- `MissionDirector.noted: Dictionary` (what -> count), `note(what: String, d := {}) -> void`, `on_cmd(peer: int, d: Dictionary) -> void`.
  `on_cmd` ignores peers not in `owners`; notes `String(d.t)` for every order, and for `t == "tut"` notes `"tut:" + String(d.did)` only when `did` is one of `pan, turn, zoom, select`. `support` orders also note `"support:" + kind`; `train` notes `"train:" + kind`.
- Objective kind `"do"`: extra `want: String`, optional `check: Callable(d: Dictionary) -> bool` run on the noting command, optional `also: Callable() -> bool` (a world state that completes it too). Completes on the first matching note made while ACTIVE, or when `also` is true.
- Objective extra `coach: Dictionary` (`{"title", "text", "target", "report": Array}`); `info()` appends it as row index 8 (`{}` when absent). `set_coach(id: String, coach: Dictionary)`.
- `MissionDirector.safe: bool` from `def.get("safe", false)`: skips the wiped-out failure, and a `hold`/`guard` objective that would fail restarts its `lost_t` instead.
- `World.spare_team: int = -1`, `World.spare_floor: float = 15.0`: in `Soldier.take_damage`, a soldier of `spare_team` who is ALIVE never drops below `spare_floor` hp (suppression and reactions still apply); a DOWNED one does not exist because he never goes down.
- `World.execute_cmd`: after the team/winner check, `if mission: mission.on_cmd(peer, d)`.

- [ ] **Step 1: Failing unit tests** in `tests/unit/tutorial_rules.gd` (pattern: `tests/unit/air_defence.gd`'s `Field extends World`):
  - `test_do_completes_on_noted_order`: a `do` objective wanting `"assault"`; `on_cmd(owner, {"t": "move"})` leaves it ACTIVE; `on_cmd(owner, {"t": "assault"})` then `_evaluate` makes it DONE.
  - `test_do_ignores_notes_before_start`: note made while HIDDEN does not complete it once started.
  - `test_do_check_filters`: `check` returning false keeps it ACTIVE.
  - `test_do_also_completes`: `also` returning true completes it with nothing noted.
  - `test_tut_reports_whitelisted`: `{"t": "tut", "did": "pan"}` notes `tut:pan`; `did: "win"` notes nothing.
  - `test_foreign_peer_ignored`: a peer not in `owners` notes nothing.
  - `test_coach_in_info`: row 8 of the objective equals the coach dictionary.
  - `test_safe_never_fails`: `safe` director with no soldiers alive does not set `over` after `_evaluate` past 5 s.
  - `test_spared_soldier_keeps_floor`: soldier of `spare_team` with 100 hp takes 500 damage: `hp == 15.0`, life ALIVE, suppression rose; with `spare_team = -1` the same hit kills or downs him.
- [ ] **Step 2:** `FL_UNIT=tutorial_rules node --test unit.test.mjs` in `tests/`: fails (missing members).
- [ ] **Step 3:** Implement the interfaces above.
- [ ] **Step 4:** Same command: passes. `godot --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`: nothing.
- [ ] **Step 5:** Commit: "Missions can note what the player does, and spare his men".

### Task 2: The First Command mission

**Files:**
- Create: `scripts/game/missions/tutorial_mission.gd` (`class_name TutorialMission`)
- Modify: `scripts/game/missions/mission_list.gd`, `scripts/game/missions/missions.gd` (dispatch in `setup` and `drive`), `scripts/game/core/world.gd` (`_ready` map size, map build), `scripts/autoload/net.gd` only if `NET_VERSION` must rise
- Test: `tests/tutorial.test.mjs`

**Interfaces:**
- Consumes: Task 1.
- Produces: `MissionList` first entry `{"key": "tutorial", "title": "First Command", "op": "Operation First Light", "side": 0, "seed": 7, "mood": "day", "mins": 10, "solo": true, "safe": true, "arena": 512, ...}`.
- `World._ready`: when the mission's entry has `arena`, `map_size` is that value and `arena_ok` is true (every peer derives it from the replicated `mission` setting).
- Map build: an entry with `arena` calls `TutorialMission.ground(mgen)` in place of `mgen.generate()`.
- `TutorialMission.ground(mg: MapGen) -> void` (static): depots and FOBs as `MapGen.scenario` places them, a barracks at the player's FOB, the stone wall, the farm (two houses), a dug-in MG nest covering the lane, the village (a `key_points` village with its ring) on the rise.
- `TutorialMission.setup(d: MissionDirector) -> void`, `drive(d: MissionDirector) -> void`.
- Objective ids, in order: `look, select, cover, contact, flank, fires, village, reinforce, defend`. Beats per the spec's table; `contact` is a `timer` of 20 s with `also` = picket pinned or dead; `flank` is `clear` on the farm; `fires` is `destroy` on the MG nest crew/structure; `village` completes when the village key point's owner is `d.side`; `reinforce` is `do` wanting `train:rifle_squad` with `also` = a third player squad exists; `defend` is `hold` 90 s.
- `world.spare_team = d.side` from setup; set to `-1` when `defend` starts. Relief: during `defend`, when fewer than 4 of the player's men stand, one rifle squad spawns at the FOB with `order_assault` to the village (once).
- Support: `_support(d, ["mortar"], 300.0)` when `fires` starts (use the real support kind key from `Defs`); supply for `reinforce`: the FOB gets the cost of a rifle squad plus 50 when `village` completes.
- Autopilot `drive`: issues through `d.world.execute_cmd(d.owners[0], …)` the same orders a player would, so `on_cmd` notes them; notes `tut:*` itself.

- [ ] **Step 1: Failing tests** in `tests/tutorial.test.mjs` (pattern: `tests/attack.test.mjs`, `sharedGame()`):
  - `autopilot wins`: `load({mission: "tutorial"})`, step in 5 s chunks to at most 600 s: `winner === 0`, every objective state 2, `errors === 0`, map is 512 (`query("world")`).
  - `waits for the player`: `load({mission: "tutorial", play: true})`, step 30 s: objective `look` ACTIVE, `select` not shown.
  - `advances on reports and orders`: `order(0, "tut", {did, peer: 1})` for pan, turn, zoom completes `look`; `tut select` completes `select`; a `move` to the wall and stepping completes `cover`.
  - `nobody dies while learning`: through `contact`, the player's soldier count never falls.
  - `early kill does not hang` (Review Focus 1): destroy the MG nest by console/order before `fires` starts; `fires` completes within 2 s of starting.
  - `skipping ahead` (Review Focus 2): during `cover`, order both squads into the village and step until taken; the mission still reaches `reinforce` in order.
- [ ] **Step 2:** `node --test tutorial.test.mjs`: fails (unknown mission falls back to survey).
- [ ] **Step 3:** Implement. Lay the ground so each beat's fight is within 120 m of the last and reads from the default camera; check with `python tools/launch.py shot -- --mission=tutorial --screenshot=build/tut.png --shot-at=5 --quit-after=6`.
- [ ] **Step 4:** Tests pass; `python tools/launch.py sim -- --mission=tutorial --verbose --quit-on-win` prints `Mission accomplished`. Run seeds 1 to 4 of the autopilot (the fight is the only variable): all win.
- [ ] **Step 5:** Commit: "First Command: the tutorial mission".

### Task 3: The coach overlay

**Files:**
- Create: `scripts/ui/hud/hud_coach.gd` (`class_name HudCoach extends Control`)
- Modify: `scripts/autoload/keys.gd` (`fill`), `scripts/ui/hud/hud.gd` (create `coach`, `rect_of`), `scripts/ui/hud/hud_top_info.gd` (publish the supply row's rect), `scripts/ui/hud/hud_objectives.gd` (publish the panel rect)
- Create: `tests/fixtures/coach.gd` + `.tscn`; row in the matching `tests/scenes-*.test.mjs`
- Test: `tests/unit/keys_fill.gd`

**Interfaces:**
- `Keys.fill(text: String) -> String`: replaces each `{action_id}` with `Keys.label(action_id)`, or `unbound` when that is empty; unknown ids are left as written; `{pan}` gives the four camera keys as `W A S D` from their bindings.
- `Hud.rect_of(target: String) -> Rect2` (screen space; `Rect2()` when absent): `card:<order text>`, `fires:<kind>`, `minimap`, `top:supply`, `objectives`, `select` (the selection panel), `squad:<sid>` / `struct:<eid>` (projected bounds through `world.cam.cam.unproject_position`, empty when behind the camera), `ground:<label>` (the objective's ring).
- `HudCoach.show_step(coach: Dictionary, index: int, total: int) -> void`; `HudCoach.current: Dictionary`. Reads the first ACTIVE objective's row 8 from `world.mission_info` each change.
- Reports: while the current step lists `report`, `HudCoach` compares `world.cam.focus_pos` (moved > 4 m: `pan`), `yaw` (> 0.2 rad: `turn`), `dist` (> 10 %: `zoom`) with their values when the step began, and `world.input.sel_squads` non-empty (`select`), and sends each once: `world.send_cmd({"t": "tut", "did": what})`.
- Look: a scrim (`UiScrim`/token ink at low alpha) with the target rect cut out, corner ticks on the target pulsing unless `reduce_motion`; a prompt card (caps title, one sentence, key caps via `Hud._key_box`, `n / total` in mono) placed beside the target on the side with room, or bottom centre above the radio when there is no target; an edge arrow when a ground or unit target is off screen. Mouse filter ignore: it never eats a click.

- [ ] **Step 1: Failing tests.** `tests/unit/keys_fill.gd`: `test_fills_binding` (`"{attack_move} then click"` -> `"X then click"`), `test_rebound` (after rebinding to V -> `"V then click"`), `test_unbound` (Review Focus 3: -> `"unbound then click"`), `test_unknown_left` (`"{nope}"` unchanged). Fixture `tests/fixtures/coach.gd`: builds a `Hud`-less `HudCoach` with a stub rect provider and asserts: with target rect `Rect2(900, 500, 120, 60)` in a 1280x720 view the card lies fully inside the view and does not overlap the target; with an empty rect (Review Focus 4) the card shows bottom centre and no spotlight is drawn; `reduce_motion` gives a constant tick alpha.
- [ ] **Step 2:** Run both: fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Tests pass. Render each target kind in the real mission (`python tools/launch.py shot -- --mission=tutorial --mission-autoplay ...` at beats 1, 5, 6, 8) and with `--rendering-method gl_compatibility`; look at the images; fix what reads badly.
- [ ] **Step 5:** Commit: "A coach overlay: prompts that point at what to use".

### Task 4: The first-launch offer, the missions list, the closing card

**Files:**
- Modify: `scripts/autoload/settings.gd`, `scripts/ui/menu/menu.gd`, `scripts/ui/hud/hud.gd` (end screen) or `scripts/ui/hud/end_banner.gd`
- Test: `tests/unit/settings_tutorial.gd`; a menu row in the scenes test that already renders the menu, if one exists

**Interfaces:**
- `Settings.v["tutorial"]`: 0 not offered, 1 skipped, 2 finished. `_load(path)`: no file leaves 0; a file without the key sets 1.
- `Settings.tutorial_due() -> bool`: `int(v.tutorial) == 0` and not a web or desktop launch given any switch that starts or joins something, not headless, not a test launch (reuse whatever `main.gd` uses to know a test run; expose it rather than re-deriving).
- Menu: when `tutorial_due()` as the menu first shows, the offer panel (title `FIRST COMMAND`, the spec's two lines, primary `BEGIN`, quiet `Skip, I know the drill`). Begin: `set_v("tutorial", 1)`, then the solo mission path with key `tutorial`. Skip: `set_v("tutorial", 1)`. Missions panel: entries with `solo` hide the co-op button.
- End of mission `tutorial`, won: `Settings.set_v("tutorial", 2)`, and the end screen carries the closing card: "Not covered here: vehicles, engineers and building, your XO, doctrine, control groups, the tactical map. The Field Manual ({manual}) has them all."

- [ ] **Step 1: Failing unit tests** `tests/unit/settings_tutorial.gd`: `test_fresh_install_is_zero` (load from a missing path), `test_old_settings_read_one` (Review Focus 5: a cfg written without the key), `test_saved_value_kept` (cfg with 2 reads 2).
- [ ] **Step 2:** Run: fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Unit tests pass. Render the menu with a scratch `user://` that has no settings file and the offer forced by an `FL_DEBUG_TUTORIAL_OFFER` environment switch: the panel shows; without it on a test launch: it does not. Render the end screen of an autoplayed tutorial: the closing card shows.
- [ ] **Step 5:** Commit: "Offer the tutorial on a first launch".

### Task 5: Proof, presentation, docs

**Files:**
- Create: `changelog/unreleased/first-command-tutorial.md` and its folder of screenshots
- Modify: `docs/FEATURES.md`, `README.md`, `docs/DEVELOPMENT.md`; `scripts/autoload/net.gd` if needed

- [ ] **Step 1:** Read `.agents/skills/changelog-presentation/SKILL.md`; make the stills (offer, beats 3, 5, 6, closing card) and one short clip of beat 5 with the repo's showcase tools.
- [ ] **Step 2:** Write the changelog entry (player outcome first); `python .github/scripts/changelog.py check` passes.
- [ ] **Step 3:** FEATURES.md: the tutorial, the coach, how to add a coached step to a mission. README "Your first battle" points at it. DEVELOPMENT.md: the `tut` order on the test port.
- [ ] **Step 4:** `NET_VERSION`: bump if an old client paired with a new host (or the reverse) would misread `mission_info` or the mission list; say which in the commit.
- [ ] **Step 5:** Full check: import clean; `npm test` in `tests/` (after `python tools/build_native.py` and `--import`); `tests/determinism.test.mjs` passes; a `--host`/`--join` pair on mission `bridgehead` still prints `CLIENT entities=...` (replicated `mission_info` changed shape).
- [ ] **Step 6:** Commit: "First Command: changelog, docs".
