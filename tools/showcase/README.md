# Present changes so players can understand them

Read the [presentation skill](../../.agents/skills/changelog-presentation/SKILL.md)
when authoring changelog evidence. Choose the medium before recording. A clear
text explanation is preferable to an irrelevant image, silent audio demo or
invented benchmark. The website and generated history show one outcome and one
lead artifact; original notes and supporting media remain under **Explore this change**.

## Reusable stages

| Stage | Use | Inputs |
| --- | --- | --- |
| Native media | Website changelog; source images with HTML captions | Shared shadcn Card, Button, Badge and Dialog |
| Archive plate | Standalone exports only, not embedded website cards | Title, takeaway, source image, attribution |
| Archive pair | A genuine, matched before/after view | Explicitly reviewed pair, same subject and conditions |
| Controlled motion | Traverse, propulsion and muzzle geometry | `tests/fixtures/vehicle-motion-clips.tscn`; matched main/PR recordings |
| Controlled capture presets | Tanks, boats and aircraft | `stages.json`: fixture, duration, simulation rate and cue |
| Helicopter flight in the world | A real Ghost Hawk flight (lift-off, climb-out, banked turn, approach, landing) over the showroom battlefield on the High preset, path traced | `helicopters` / `helicopters-chase` / `helicopters-crash` / `helicopters-wrecks` (close-ups of the wrecks): `tests/fixtures/helicopter-world-clips.tscn`, seed 712, fixed 30 Hz, Forward+ (`--renderer forward_plus`) |
| Vehicle wrecks | One of each hull (tank, tracked IFV, 8x8, MRAP, technical, truck, helicopter) knocked out together on the showroom battlefield, High preset: the row and each wreck close up while burning (14 s) and burnt out (116 s) | `tests/fixtures/vehicle-wreck-clips.tscn`: `--frames=DIR` (`burning-*.png`, `out-*.png`), `--label`, `--kinds=a,b`; seed 712, `--fixed-fps 30`, off-screen window |
| Helicopter flight, flat field | The same flight on a plain test field, for quick checks | `tests/fixtures/helicopter-flight-visual.tscn`: `--camera=wide\|chase`, `--cam`/`--look`, `--caption`, `--seconds`; record with `--fixed-fps 30 --write-movie` |
| Mounted guns in the world | Every vehicle's mounted guns: models close up, then laid and fired | `mounted-guns`: `tests/fixtures/mounted-gun-clips.tscn`, a firing line in the showroom battlefield, seed 712, fixed 30 Hz, Forward+. Stills: run the scene with `--clip=mounted-guns-stills --frames=DIR [--kinds=a,b]` for close-ups of each armed vehicle alone on the same spot, and where a man works its gun the vehicle side-on, him from behind and the gun swung left and back (`--crew-views` frames those on a build from before gunners) |
| Armament effects | Grenade, HE, fuel, tracer and impact timing | `armaments`: real effect pools, seed 712, 10 m ground marks, fixed 30 Hz |
| Audible explosions | Separate grenade, HE and fuel reports | `explosions`: real explosion events at 1, 5 and 9 seconds; use `--write-movie` for audio |
| Material impact close-ups | Dirt, stone and metal debris without obscuring fuel smoke | `impacts`: four seconds per material, fixed 30 Hz, normal speed |
| Illumination flares | Parachute descent, wind, sparks and smoke | `flares`: same effect code at night, following camera, fixed 30 Hz |
| Battlefield effects reel | All armaments over real terrain, followed by a night flare | `battlefield-effects`: 28 seconds, showroom seed 712, fixed 24 Hz, Forward+ |
| Rain and lightning | Rings in puddles, drops on a deck, water down a wall, then two placed strikes seen low | `rain`: showroom on map seed 3, fixed 24 Hz, Forward+, lens on (drops on the glass in the low shot); `FL_DEBUG_LIGHTNING=1` logs each strike's distance and when its thunder arrived |
| Battlefield blast | Earth and dust against real terrain and cover | `blast-close` / `blast-rts`: showroom seed 712, day, fixed 24 Hz |
| Cloud intersections | Fuel inside tank armor and HE against stone cover | `blast-cover`: two four-second shots, showroom seed 712, fixed 24 Hz |
| Ground damage and blast timing | Immediate flash, lighter dust and actual crater aftermath | `blast-ground`: two six-second HE shots, open ground and stone cover, fixed 24 Hz |
| Text | Reliability, compatibility, unrecorded sound or unmeasured performance | Short player outcome and original detail |
| Vehicle surfaces | Fixed-light roster sheets, close-ups and material swatches | `vehicle-surfaces.tscn`; `--surface-out`, `--surface-kinds`, `--surface-team`, `--surface-single`, `--surface-swatches`, `--surface-offset` |
| Ruined room finish | Default 55 m / 48° command-camera scale and a matched native-model room-side orbit; fixed studio light | `ruin-room-motion.tscn`; `--review-out=DIR`, `--review-label=BEFORE_OR_AFTER`, `--review-sample` (two stills), `--review-command-only` (15 command-scale frames) |
| Building surfaces | Fixed-light building sheets, close-ups and the shared construction parts; matched before/after framing | `building-surfaces.tscn`; `--building-out`, `--building-kinds` (subjects, `kind:side[:variant]`), `--building-single`, `--building-rear`, `--building-night`, `--building-components`, `--building-match=capture.json`, `--offscreen` |

The website uses the main site’s Signal tokens and shadcn/Radix components.
Do not embed a branded presentation frame inside the changelog layout: it duplicates
headings and makes the evidence too small. Source media, HTML captions and thin rules
provide the presentation. Archive plates are opt-in standalone exports.

Archive stages use HTML/CSS to compose the original evidence without retouching it.
Images are contained, not cropped. The render checks text overflow and loads the
project fonts. Do not infer a before/after pair from arbitrary words in captions:
“after-action report” is a screen name, not evidence of an after state. Different
map sizes, populations or machines are not controlled performance comparisons.

```sh
# npm ci and npx playwright install chromium in web/ first
node tools/showcase/render-archive.mjs              # registered standalone exports (none by default)
node tools/showcase/render-archive.mjs fog-of-war   # optional entry-path filter
python3 tools/showcase/audit.py
```

For a controlled motion stage, set `GODOT` and `FFMPEG` (or put them on PATH), then:

```sh
python3 tools/showcase/capture.py boats --output /absolute/scratch/boats
```

Inspect the capture log and beginning/action/end frames before keeping a clip.
Without a full ffmpeg, the small build Playwright installs (`ms-playwright/ffmpeg-*`) still encodes VP9 WebM, but
it reads only JPEG on a pipe: convert the PNG frames and feed them with `-f image2pipe -c:v mjpeg -i pipe:0`.
A before/after pair is the same stage run on both builds, with the frames stacked before encoding.
To repeat the low sandbag shot, pass `--clip=blast-sandbag` to `blast-world-clips.tscn`.
For synchronized sound, run the `armament-effects-clips.tscn` fixture with
`--fixed-fps 30 --write-movie /absolute/scratch/explosions.avi` before `--`, and
`--clip=explosions` after it. Encode the AVI with its audio track retained.
The PNG sequence from `capture.py` is silent and cannot demonstrate sound.
Reject unclear subjects, broken materials, debug overlays and unlabelled speed
changes. Preserve the generated `capture.json` with the catalog's capture record.
Use fixed simulation timing when encoding image sequences so rendering speed
cannot turn an advertised real-time comparison into a time-lapse. New gameplay scenario presets require a reviewed capture before registration.
A current-build demonstration is not automatically a historical comparison.
The controlled-motion fixture has its own fixed 60 Hz integration and 12 fps output.

## Generated environment views

`tests/fixtures/environment-views.gd` loads the real battlefield once, holds its simulation at
two seconds, then captures the highest playable ridge close and wide, the hillside forest,
and the whole valley. It records each camera in a JSON sidecar. Use the same fixture on the
before and after revisions; differences in source revision must be recorded in the catalog.

```sh
godot --path . --resolution 1600x900 --script tests/fixtures/environment-views.gd -- --aivai --seed=3 --offscreen --nohud --set=perf:0 --preset=high --mood=day --focus=0,0 --capture-prefix=build/terrain/review
```

Use `--capture-set=hq-roadside` for labeled command-height and close views of
both generated HQ variants, framed from their roadside entrances. Add
`--capture-orbit --capture-clip=all --capture-frames=30 --fixed-fps 15` for
two seconds of matching camera motion per view. Keep `--fixed-fps` before `--`
as an engine argument. This holds simulation at two seconds without moving
structures or changing the generated map.

Add `--capture-set=town` for street detail, the town entrance, an overview and a
residential driveway. `--capture-set=roads` frames country shoulders close and
at tactical distance, followed by the town entrance. `--capture-set=road-types`
captures gravel, asphalt, the town entrance, a supply track, a concrete driveway
and the road bridge at larger review scales. It rebuilds the starting supply
network after navigation is ready. Use the identical fixture for both revisions;
`--mood=rain` checks the same surfaces wet. `--capture-set=foliage` frames the same broadleaf tree from
both sides and at stand distance, with wind held still. Captures wait for scenery
residency and batching to settle. `--capture-set=river-boundary` frames seed 3's
northern river crossing close up and across the valley. Both revisions must use
the same capture fixture. `--capture-set=coast --mood=night` checks the sky and reflected cloud lighting over the sea.
Add `--capture-set=rain --mood=rain` to check distant rain, town splashes and elevated ground. With `--fixed-fps 30`, `--capture-clip=close` also saves six seconds of full-frame PNGs beside the close still; encode them at 30 fps.
Use `--capture-set=shoreline` for the beach beside seed 3's coastal town, with
near-ground and waterline views. `--fixed-fps 30 --capture-clip=waterline` saves
six seconds of rolling surf. Keep the same fixture on both shader revisions so
wave phase, camera and scenery warmup match; record any resource-pack overrides.

The camera uses the normal terrain clearance, so a low requested zoom may raise the lens
above a neighbouring ridge. This is a visual review stage, not a performance benchmark.

### Record the two-ridge Abrams film

Run the fixture from the repository root to capture a complete seeded encounter with stereo sound. On macOS the editor binary can record its render target directly with no visible game window. The local debugger initializes the embedded driver. No editor session or remote debugger is needed.

```sh
godot --embedded --debug --ignore-error-breaks --path . --fixed-fps 30 --write-movie /tmp/abrams-ridge.avi res://tests/fixtures/ridge-duel.tscn -- --ridge-fps=30
```

On other platforms omit the three macOS embedded-mode switches. For a live presentation on macOS, omit them as well. The showcase capture tool and opt-in renderer tests select embedded mode automatically on macOS. Set `FL_SHOW_WINDOW=1` to see those runs. For a manually launched standalone Compatibility fixture, pass the same size in `FL_CAPTURE_SIZE` and `--resolution` (for example, `1280x720`). Godot 4.7.2 can report an empty OpenGL drawable until an editor host sends a resize.

Add `--ridge-seed=13` after the final `--` to see a different route and winner. Each crew chooses among supply posts, relay posts and a forward objective. The west ridge uses the game’s Abrams rig and the east ridge its T-55A. The film reads the same named markers returned by `Entity.camera_mounts()` that F10 cycles in the game. Model-specific views attach to the animated part in its local coordinates. The opening overlook shows their separation. The optical insert uses a camera on the Abrams turret and filters the soundtrack while the eyepiece is on screen. The camera follows their decisions, and the capture ends after the winning shot. The one-minute movie uses the 30 fps capture above. Pass `--verify-ridge-duel` after the final `--` to log camera cuts, discharges and tracer arrivals in 60 Hz simulation ticks. The film uses each vehicle’s game cooldown. The pose export records each shot’s flight time for the Cycles cut. Keep the pose export at 30 fps.

The native stage defaults to seed 712. The exporter below records the current AI run for a fresh Cycles render. The eyepiece glass and the game’s relit explosion sprites are part of the native Godot recording.

#### Rebuild the Cycles cut

Record the stage with Godot 4.7.x using a fresh scratch directory. This
exports the displayed mesh instances, wheel and shoe transforms, camera,
tread prints and effect cues. Packing the ground marks needs NumPy and Pillow. The cut check decodes the
recording and compares its picture changes with the exported camera. Replay
the impact and final wide shot with sound as well.

```sh
FL_RIG_CACHE=/tmp/abrams-take godot --path . --fixed-fps 30 --resolution 640x360 \
  res://tests/fixtures/ridge-film-export.tscn -- --ridge-fps=30
python3 tools/showcase/ridge_film/pack_ruts.py /tmp/abrams-take
python3 tools/showcase/ridge_film/check_cuts.py /tmp/abrams-take /tmp/abrams-ridge.avi
```

[Bake the Blender 4.5 LTS smoke cache](../vfx/README.md#rebuild-the-ridge-films-wreck-smoke)
once. Pass `--render-grids` to its reader to keep the two volume channels
used by Cycles. The renderer defaults to CPU. On an Apple GPU add
`--device METAL`. Add `--frames 135,498,680` for a three-frame proof.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/vfx/read_ridge_fire.py -- \
  /tmp/ridge-fire/cache/noise /tmp/ridge-frames --render-grids /tmp/ridge-volumes
blender -b --factory-startup --python-exit-code 1 --python tools/showcase/ridge_film/render.py -- \
  /tmp/abrams-take /tmp/ridge-volumes /tmp/abrams-frames
```

Run from frame zero for a changed take. For an interrupted render of the
same take and settings, add `--resume`. Mux the numbered frames with the
matching stereo recording. Use the audio from the native recording of the same take.

```sh
ffmpeg -framerate 30 -i /tmp/abrams-frames/%04d.png \
  -i /tmp/abrams-ridge.avi -map 0:v:0 -map 1:a:0 \
  -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' -c:v libx264 \
  -crf 17 -preset slow -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -c:a aac -b:a 160k -movflags +faststart /tmp/abrams-cinematic.mp4
```

## Inventory and release process

New presentation records live in `entries/<entry-slug>.json`, one change per file.
See [the record format](entries/README.md). The audit and renderer combine these
with the legacy `catalog.json` in memory; do not regenerate or append to that file
for new changes. Independent PRs can then add records without editing the same array.
Existing PRs using the legacy array still work during the transition.
Archived sources are hashed so an asset change prompts a presentation review.
Register new entries as part of the PR; text-only entries still state why text is
sufficient. `audit.py` runs in changelog CI and follows unreleased entries when the
release process files them into a version directory. It checks coverage, assets
and provenance; it does not replace human visual review.

The historical refresh keeps all 87 entries' original detail and release metadata.
New summaries are an editorial overview, not a rewrite of which features shipped
when. Original stills stay in the expandable gallery. Existing clips retain their
“recorded in the current build” attribution. Audio/performance changes with no
recorded evidence stay textual rather than acquiring a misleading silent clip or
unmeasured chart.

After an explicitly requested history refresh, rebuild the derived outputs:

```sh
python3 .github/scripts/changelog.py build
python3 .github/scripts/changelog.py check
python3 tools/showcase/audit.py
python3 -m unittest discover -s .github/scripts -p 'test_changelog.py'
```

Normal feature work adds an unreleased entry; it does not edit release versions,
dates or historical claims. Preview the website at desktop and phone widths,
check keyboard disclosure, media controls, reduced motion and source-image zoom.

The armament stages run their engine clock at 30 Hz as well as recording at 30 fps.
They are controlled visual demonstrations, not performance benchmarks or a blast
physics reference. To render a matched historical comparison, use the same fixture
and `--legacy-effects` against the source revision; record that revision and the
fixture revision separately. Capture both sides with the same renderer.
Forward+ is the default (`--renderer forward_plus`); use `--renderer gl_compatibility`
only when the change being shown is to the Compatibility renderer itself. `--legacy-effects` selects the historical two-argument explosion API.
In the armament and battlefield fixtures it also holds shown legacy rig timestamps:
slow offline image readback must not let the old wall-clock pool cleanup truncate
particle programs advancing at fixed simulation Hz. The original particle
lifetimes remain intact. This capture-only timing control is recorded explicitly
in `capture.json`; it is not a change to the baseline game's effect code.
The range fixture also accepts `--night`, `--elevation=75` and `--quality=0` for
lighting, steep-camera and reduced-effects checks. Record those arguments with
any retained evidence.

The `impacts` stage uses a dedicated close camera and visits three separated target points.
The refreshed `flares` stage uses controlled moonlight and a closer following camera so
cloth and suspension lines remain legible. These are presentation-only settings; they
do not brighten the in-game night or enlarge the effect geometry.

The `battlefield-effects` stage keeps the real ground, vegetation, cover and vehicles
in view for every shot. It cuts between grenade (0 s), HE (4 s), fuel (9 s), dirt
(14 s), stone (16 s), metal (18 s) and the night flare (20 s; closer at 23 s).
It stages visual events without combat damage and uses ordinary effect sizes and
simulation speed. Capture it with `--renderer forward_plus`; the stage records
its camera/event script revision and uses constrained-quality VP9 to keep the
complete reel inside the changelog media limit. For composition checks only, the
fixture accepts `--preview` with engine `--fixed-fps 12` at a smaller viewport;
release evidence uses the registered 24 Hz preset.

`blast-cover` uses the same battlefield fixture for closer intersection checks.
For a matched shader-only comparison, the fixture accepts `--cloud-shader=/absolute/path/to/historical.gdshader`.
Record the historical shader's revision and hash, and the current fixture revision;
this is a controlled shader comparison, not a full historical build.

Battlefield blast stages now perform the terrain stamp normally called by Combat,
in addition to the visual event. They still do not damage entities. The full reel
also uploads terrain updates while its atmosphere clock is paused. `blast-ground`
holds the crater after the dust clears and moves closer to the open-ground bowl;
its `ground.json` records the resulting depths and fails if deformation is missing.
Historical captures made before this fixture correction contain only visual events.

If a battlefield reel is interrupted, the fixture can replay its fixed-step
schedule without rasterization using `--resume-frame=384` (or 192 with the 12 Hz
preview). Only the cut to the fresh stone-impact shot at 16 seconds is supported:
GPU particle history from skipped shots is not reconstructed. Preserve frames
before the cut, record the resumed command/ref separately, and validate the
assembled 672-frame reel. Never present a resumed segment as a separately matched
historical capture.

## Native environment motion

Use `environment-motion.gd` for a reproducible, current-PR camera demonstration.
It records two four-second views for `stones`, `shore` and `town`, or three views
for `environment`. The simulation is held at two seconds; camera, wind and water
remain animated. This is not a combat demonstration or a performance benchmark.
The normal camera clearance remains active. Inspect each view before publishing.

For bounded captures, `--motion-frames=N`, `--motion-fps=N` and
`--motion-warmup=N` control each view; match `--fixed-fps` to the motion FPS.
`--motion-defer-draw` finishes scenery preparation before enabling rendering.
Each view saves a checkpoint and its camera transforms; `--motion-only-view=N`
selects one view. Set `FL_CAPTURE_REF` to the rendering commit and keep each
revision's output directory separate. Match the recorded transforms, seed,
exposure and lighting before making a before/after clip.

`--motion-stage=utility` selects an actual farm transformer without a
pole-to-pole wire connection, then a separate generated connected roadside span.
It records the farm establishing view, transformer fittings and connected span;
it does not construct or infer an electrical network.

```sh
godot --path . --fixed-fps 30 --resolution 1280x720 --script tools/showcase/environment-motion.gd -- --aivai --seed=3 --offscreen --nohud --set=perf:0 --preset=high --mood=day --motion-stage=stones --motion-output=build/media-review
# Set FFMPEG if it is not on PATH; SHOWCASE_FONT can select a local TrueType font.
python tools/showcase/encode-environment-motion.py --entry realism-08-fractured-stones --source-ref <rendering-commit>
```

The encoder adds a 48-pixel label above the untouched native frame, writes a
seekable silent VP9 WebM, a JPEG poster, and a capture/provenance JSON sidecar.
Keep matched historical stills as comparisons; do not call the current-PR tour
before/after footage. Inspect the encoded opening, middle and closing frames and
run the changelog and presentation checks before committing media.


## Trench excavation and repair

The existing `tests/fixtures/environment-views.gd` stage accepts
`--capture-set=trenches` for a held network view and `--capture-set=trench-build`
for actual engineer orders. Both use `--scenario=trenches --seed=3`.
The construction stage simulates three 30 Hz ticks per saved frame (10 fps),
records 30 seconds and applies controlled damage at 18 seconds before repair.
Use engine `--fixed-fps 30` so animation and simulation advance together.
See [the trench review](../../docs/trench-realism-review.md) for exact commands,
matched baseline provenance and coverage limits. Raw frames belong outside Git.

### Weather cell boundary

`weather-drift.gd` loads the actual naval scenario, freezes the battle after one
simulated second, and fixes a low shoreline camera. Drawing is disabled while
scenery queues finish building; the stage rejects construction during capture.
It holds the weather still for 20 rendered frames, then steps the production grid
across a cell boundary for 60 frames at 30 fps. This controlled boundary crossing
is not a performance measurement. Use the identical script on both revisions and
compare `camera.json`, including the weather phase and scenery count, before encoding.

```sh
FL_DRIFT_CAPTURE=/tmp/weather-after godot --path . --rendering-method forward_plus \
  --resolution 960x540 --fixed-fps 30 --script tools/showcase/weather-drift.gd -- \
  --scenario=naval --static --seed=3 --preset=high --mood=dawn \
  --nohud --offscreen --set=perf:0,shadows:1,aa:0
```

The software diagnostic keeps volumetric fog and cloud shadows on, with 2048-pixel
shadows and AA off. It does not establish full-High image quality or hardware
speed. Keep raw frames outside the repository and leave exposure unchanged.

### Surface-history correction comparison

`ssgi-history-capture.patch` records the identical capture-only changes applied
to revisions `5aac3f1` and `959238e` for the isolated correction comparison.
Apply it to either historical checkout, import with Godot 4.7.2, then run:

```sh
FL_DEBUG_GI_CYCLE=/tmp/gi-before FL_DEBUG_GI_AT=1 FL_DEBUG_GI_MODES=ssgi2 \
FL_DEBUG_GI_POSES='close:tank:10:auto:2.4;command:tank:55:auto:2.4' \
FL_DEBUG_GI_PAN=1,0,60 godot --path . --rendering-method forward_plus \
  --resolution 960x540 --fixed-fps 30 -- --scenario=tank --static --seed=3 \
  --preset=high --set=perf:0 --mood=day --nohud --offscreen
```

It saves each full game frame and records the camera transforms. The historical
fixture logs an out-of-range pose during deferred quit after saving all 120
frames; the current harness prevents that extra callback. Current mainline
harness controls also retain the newer zoom/probe options. These historical
clips isolate the surface-history fix and do not validate later renderer edits.
Do not grade the comparison or use software capture time as GPU performance.

The ruin-room motion fixture also accepts `--review-intact` for an unchanged
intact-house comparison, and `--review-geometry-only` to write sorted transformed
triangle fingerprints for the ruined and intact subjects without drawing.
Set `FL_CAPTURE_REF` to record the material revision; `motion.json` records every
camera transform. Keep the same fixture on both checkouts for edge comparisons.

## Research-post cosmetic review

`building-surfaces.tscn -- --building-single --building-kinds=research:0
--building-seed=7 --building-review --building-out=OUTPUT` records three native
perspective views at 50, 23 and 21 metres, with a 35-degree field of view. Use
engine flags `--fixed-fps 12 --resolution 1600x900`; each view lasts three seconds.
The appearance seed is the preview entity ID (7 gives model RNG seed 55433).
The final view includes a small matched grazing-light sweep.

Use the same capture script on both source revisions and set `FL_CAPTURE_REF`.
The fixed cameras do not depend on model bounds. `review-capture.json` records
every camera and light transform, exposure, renderer and seed; each view also
saves an early checkpoint. This preview fixture uses the game's model code, without a world or
simulation. Label it as a fixture, preserve existing
stills, and keep raw frames outside Git.

### Stop and parking signs

`--building-single --building-kinds=stop_sign_face,stop_sign_worn,stop_sign_back,stop_sign_edge,kerbside_stop,stop_sign_full,parking_sign_face`
renders the stop sign's face in the sun (orthographic, 1 m high; `stop_sign_worn` is seed `WORN`'s, gouged
below the word), its back in the sun with the rails and clamps, the whole sign top to foot
(`stop_sign_full`, its collar), its edge
seen along the face (the folded rim), the face in its own shade at an angle, and the parking sign's face. Seed 3's
junctions from the game's camera come from `tests/fixtures/environment-views.gd` with `--capture-set=town` and
`FL_ONLY_VIEW="stop20,36.2,3.2,20,-39,0.25;stop55,27.8,-13.2,55,-44,2.9"` (several views separated by `;`).

### Stop-sign motion review

Use `--building-single --building-kinds=stop_sign_face --building-stop-review`
with `--fixed-fps 12 --resolution 1600x900` before the user-argument separator.
Set `FL_CAPTURE_REF` and `--building-out` separately for each checkout. The same
stage on both revisions captures 144 frames: a close angular view, a pullback
to 55 m at 44 degrees and 48-degree FOV, then an approach. The sign-center target
makes this a scenery fixture, not a town gameplay camera. The subject uses the
existing stage seed 5; light and exposure stay fixed. `motion-capture.json` records
every camera/light transform. Retain the first-frame checkpoint and compare those
records before encoding. A centered 800 by 450 crop from each 1600 by 900 frame
keeps the native pixel scale in a side-by-side clip. Default-distance evidence
shows the octagon and white word shape, not readable individual letters. (A review
stage: the stop-sign entry now ships stills only.)
