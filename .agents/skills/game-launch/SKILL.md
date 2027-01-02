---
name: game-launch
description: Launch Frontline for testing with the least machine it needs, and without disturbing whoever is using the computer. Use whenever you run the game to check a change - a scenario, mission, AI battle, test-port session, screenshot, render comparison, browser-look check, recording, camera or key test - instead of calling godot directly. Picks a profile per kind of test (sim: headless logic; shot: quick low-graphics render; look: high-quality render; web: the browser renderer; live: a visible window), renders on a hidden desktop so no window appears or takes focus, mutes sound, and runs below normal CPU priority.
---

# Launching the game for a test

Run the game through `tools/launch.py` (stdlib Python, from the repository root). It
chooses engine flags, graphics, window and priority for the kind of test, and passes
everything after `--` to the game as usual (`main.gd` lists the switches; see
docs/DEVELOPMENT.md).

```sh
python tools/launch.py PROFILE [options] -- GAME SWITCHES
```

| Profile | For | What it costs |
| --- | --- | --- |
| `sim` | game logic: AI, scenarios, missions, `--stats` counters, `--test-port`, host/client | headless: no window, no graphics card, no sound; `--fixed-fps 30` |
| `shot` | a quick look: screenshots, UI layout, `--cam-test`, `--keys-test`, "does it draw at all" | hidden window, **Low** preset, 1280x720 |
| `look` | judging visuals for yourself: lighting, materials, effects | hidden window, **High** preset, 1600x900 |
| `film` | anything a player or reviewer will see: changelog and pull request clips, before/after pairs, website footage | hidden window, **Cinematic** preset, 1600x900 |
| `web` | the browser build's look (WebGL 2); never for changelog or PR footage unless the change is to the browser build / Compatibility renderer itself | hidden window, Compatibility renderer, per-vertex lighting, ANGLE on Windows |
| `live` | the user wants to watch it themselves | normal window with sound, normal priority |

Pick the cheapest one that can show what you need: if the question is "did the behaviour
happen", that's `sim` (a counter in `--stats`, or the test port), never a render.

## What every profile but `live` does

- **No window on the user's screen.** On Windows a rendered profile runs the game on a
  separate desktop that is never shown (CreateDesktop): the GPU draws it normally and
  screenshots and `--write-movie` recordings come out whole, but nothing appears, nothing
  takes the focus, and the user's typing and mouse never reach it. Linux uses `xvfb-run`
  when installed; macOS Godot's `--embedded`. `--window minimized` is the old fallback
  (minimized window moved off-screen by `--offscreen`; it can flash for a moment).
- **No sound** (`--audio-driver Dummy`; the movie writer still records the game's audio).
- **Below-normal CPU priority**, held for the whole run (windowed Godot raises itself to
  above normal as it starts; the launcher lowers it again).
- **One turn at a time on the machine** (`tools/machine_queue.py`): rendered profiles wait
  for the machine-wide render slot (one on the whole computer, whichever session asks),
  `sim` for one of two sim slots, and both first for free memory (and video memory). While
  another session has the turn it prints `machine_queue: ... queued for the render slot behind
  <who>`: that is normal, let it wait. `python tools/machine_queue.py status` shows the queue.
  On Windows the run sits in a job object: below normal priority it can't raise, a hard CPU
  cap (render 50 % of the machine, sim 15 %), a memory cap, and it dies with the launcher, so
  no game is ever left running. All running jobs' caps together stay under 80 % of the
  machine, so a job can also wait `for CPU`. `--timeout` counts from the start of the turn,
  and a queued run without one is stopped after 30 minutes (`--timeout 0`: never), so a
  hung game can't hold everyone's turn. The launcher refuses a checkout without the native
  extension (`python tools/build_native.py`), where the game would hang at a parse error,
  and makes the folders of `--screenshot`/movie paths. `live` runs
  aren't queued; `--no-queue` skips the queue and caps (timing runs on a quiet machine only).
- **Its raw films and stills clear themselves away** (`tools/takes.py`): films a day after they
  were made, stills after three, sooner if they pass 3 GB or the disk has under 10 GB free, never
  in the first two hours. Cut and push the clip the same day, or add `--keep`.
- **`--max-fps 60`** on rendered profiles (`--max-fps 0` to lift it, e.g. for GPU timing).
- Rendered profiles add `--perf=0` (the user's settings may show the FPS overlay) and their
  `--preset`; your own switches after `--` win (they come last).

## Options

`--res WxH`, `--preset NAME`, `--max-fps N`, `--scene PATH` / `--script PATH` (a tool stage
instead of the main scene), `--engine=ARG` (repeatable: `--engine=--write-movie
--engine=build/x.avi`), `--priority normal`, `--import` (re-import first: after adding a
`class_name`), `--timeout S` (wall clock; exit 124), `--window minimized`, `--dry-run`
(print the command). Godot comes from `--godot`, `$GODOT`, the PATH, or
`build/tools/godot/` in this checkout or the main one.

## Examples

```sh
# behaviour: did the flank happen?
python tools/launch.py sim -- --scenario=tactics --seed=3 --stats=30 --quit-after=90
# an AI battle's late game
python tools/launch.py sim -- --aivai --seed=3 --stats=300 --quit-after=600
# a screenshot of a scenario
python tools/launch.py shot -- --scenario=roster --seed=3 --focus=-84,24 --zoom=34 --screenshot=build/roster.png --shot-at=6 --quit-after=7
# a before/after visual at quality
python tools/launch.py look --res 1920x1080 -- --scenario=roster --seed=3 --nohud --screenshot=build/after.png --shot-at=8 --quit-after=9
# what a browser draws
python tools/launch.py web -- --scenario=naval --seed=3 --screenshot=build/naval-web.png --shot-at=10 --quit-after=11
# a showcase stage (a scene of its own)
python tools/launch.py look --scene tools/showcase/building-surfaces.tscn -- --building-out=build/buildings --building-single
# a 10 s clip for the changelog or a pull request (always film: Cinematic)
python tools/launch.py film --engine=--write-movie --engine=build/clip.avi --engine=--quit-after --engine=300 -- --scenario=roster --seed=3
# camera test (needs a rendered window, not headless)
python tools/launch.py shot -- --mission=bridgehead --play --cam-test --shot-at=120
```

The exit code is the game's: a test run exits 1 if a script error happened anywhere
(`TESTRUN failed`, with `SCRIPT ERROR` lines in the output).

## Gotchas

- Anything heavy you run without the launcher (an encode, an import, a build, a tool's own
  Godot) goes through the same queue: `python tools/machine_queue.py run encode --label
  "hero clip" -- ffmpeg ...`, or `machine_queue.run(cmd, "render", "what it is", ...)` from
  Python (a drop-in for `subprocess.run`). Never start several renders side by side to save
  time: they queue anyway, and that's what kept locking the reference PC up.

- Relative output paths after `--` (`--screenshot=build/x.png`) are made absolute against
  the folder you ran the launcher from: Godot changes into the project folder (for `web`, a
  linked shadow of the checkout in the temp folder). `res://` and `user://` paths are left be.
- The checkout must be imported (`--import`, or `godot --headless --path . --import`) after a
  new `class_name`; the `web` shadow shares the checkout's `.godot`, so it never imports.
- `--write-movie` records at the project's 1600x900 whatever `--res` says (screenshots follow
  `--res`); scale the clip afterwards.
- Off-screen frames are slow (a few a second under load): leave several game-seconds
  between an event and its `--shot-at`.
- Runs take no port unless they `--host`/`--listen`/`--join`; give each such pair its own
  `--port` (other sessions hold 79xx; a taken port silently makes an observer).
- Stop a run with `--timeout`, Ctrl+C or TaskStop on its background task, never by image name
  (`taskkill /IM Godot*` kills other sessions' games).
- `npm test` in `tests/` already runs headless and below normal priority
  (`tests/lib/low-priority.mjs`; `FL_TEST_PRIORITY=normal` to opt out for timing).
- GPU timings (`--gpu-bench`, `--perf-at`) want `--max-fps 0`, `--priority normal` and a
  quiet machine; the hidden desktop itself doesn't change what's drawn.
