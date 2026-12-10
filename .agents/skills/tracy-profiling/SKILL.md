---
name: tracy-profiling
description: Find out where Frontline's frame-time spikes and stutters come from with the Tracy profiler, and prove a performance fix with a before and after. Use for any performance work (a stutter, a hitch, a slow frame, a frame-rate drop, "is this faster"), before guessing at a cause or claiming a speed-up.
---

# Performance testing with Tracy

Godot compiled with `profiler=tracy` records every frame on every thread. That covers the
engine's own work (physics, `RenderingServer::sync`, drawing, waits on the graphics card)
and **every GDScript function by name, with its file and line**. It's the tool that answers
"what was this spike made of". The game's own timers only see what someone has already
wrapped in a timer.

Tracy times every script call, which inflates GDScript time by about 1.5-3x. **Compare runs
with each other. Never quote Tracy's numbers as real frame times.** Ranks and call paths are
right; absolute milliseconds are high.

## Where the Tracy build is

- **The reference PC (BLD, RTX 3090): `D:\tracy-godot`.** It holds:
  - a Godot 4.7.2 release template with Tracy compiled in (no D3D12, screen-reader driver
    or SDL gamepads, since the PC's Windows SDK is old; the game uses Vulkan);
  - Tracy 0.13's `tracy-capture`, `tracy-csvexport` and the viewer
    (`tracy\profiler\build\Release\tracy-profiler.exe`).

  Captures go in `D:\tracy-godot\run\<name>\`. Work on **D:**, because C: is nearly full.
  Reach the PC through Remote Control; the owner has approved its use for any thread.
- **Linux and Windows builds from CI.** `.github/workflows/tracy.yml` builds the editor
  binary with Tracy plus both command-line tools, caches them and uploads the artifacts
  `godot-tracy-linux` and `godot-tracy-windows`. It runs nightly, by hand (Actions > Tracy
  > Run workflow), and on pushes to main that change it. **Never on pull requests**: the
  first build takes about 45 minutes.
- **Don't compile Godot in a cloud session.** Use the CI artifact.

## Capturing a run

`tools/tracy_run.py` starts `tracy-capture`, runs a command with the Tracy build (`{godot}`
in the command stands for it), and when the game closes writes three files to `--out`:

- `capture.tracy` (open it in the viewer);
- `zones.tsv`;
- `summary.txt`: the busiest zones, then the slowest frames each as a tree, including the
  time no child zone covers.

```sh
python tools/tracy_run.py --tracy-dir PATH --out build/tracy/x -- \
    {godot} --headless --path . -- --scenario=stress --units=300 --stress-mode=combat --quit-after=40
```

Re-summarize a capture with `python tools/tracy_run.py --summarize DIR`.

- **One process per capture.** A Tracy client listens on one port (8086, `--port`). A battle
  with a separate simulation process (solo `--local-server`, or a hosted `--relay`) has a
  second client, which needs its own `tracy-capture` on its own port (set `TRACY_PORT` for
  the child).
- **Measure what players see.** Frame spikes live in the rendered game process, so profile a
  rendered client on the PC, not a headless run. The reference run is a hosted battle:
  `--relay`, 2560x1440, High preset, 2048 m map, seed 3, about 150 s of capture. Skip the
  load (about 35 s) when you count.
- **Don't pass `--perf-at`** (or use `tools/benchmark_scaling.py`) for a capture meant to show
  what players get. A measured run builds the town's decor all at once before the battle
  (`world.gd`, `Decor.build`), so the lazy decor and structure streaming that players see
  mid-battle never happen in it.
- **Nothing else heavy on the machine.** Check that no other Godot is running before a
  capture.
- **Captures are big.** About 0.5 GB for the game and 0.2 GB for the simulation per 150 s.
  An unwrapped CSV (`tracy-csvexport -u`) of one runs to gigabytes, so delete it when you're
  done. Keep the `.tracy` files and the summary.

## A before and after

1. Build both sides from the same base: the base commit, and the base with your branch
   merged in. That way your change is the only difference. If the PR has merged, "before"
   is the commit just before it.
2. Capture each with identical settings, one after the other.
3. Report, for the in-battle window of each run:
   - frames over 33 ms and over 50 ms;
   - p50, p95 and p99 frame times;
   - how many spikes contain the code you changed;
   - the top call paths of the spikes that remain.

   Leave out frames that are the harness's own (a screenshot's `save_png`).
4. Put the table in the pull request, and say that Tracy inflates script time.

## What it has found so far

- **Town decor (PR 588).** Decor built during a battle was in almost every spike:
  - paving boxes were read back from the renderer (`BoxMesh.get_mesh_arrays`), now made on
    the CPU;
  - a chunk's whole merge and shadow proxy happened in one frame, now spread across frames.

  Spikes over 33 ms went from 93 to 44.
- **What's left in decor.** Single heavy pieces (sheds, fences, awnings, lamp glass), where
  merging reads a part's mesh back (`Mats._flat` → `_arrays` → `surface_get_arrays`). Also
  a few `RenderingServer::sync` waits just after load.
- **A reliable lead.** Any `surface_get_arrays` or `get_mesh_arrays` during a battle makes
  the frame wait on the renderer. Look for those first. `FL_DEBUG_READBACK=1` counts every mesh merging still reads back, by type and caller.
