# Contact shadows: Godot 4.8's own against ContactShadowFx

**Keep ContactShadowFx.** On this Mac it costs half as much as the engine's and looks better on men. On buildings, the road edge and sandbags the two can't be told apart by eye at command range.

MacBook, M4 Pro, Metal, Forward+, Godot 4.8 stable, main at b84035fc9, Cinematic (`film` profile; `look` is High), 1920x1080, seed 3. Engine settings at their defaults (ray length Medium, surface thickness 0.01). An RTX 3090 may give a different ratio; it wasn't available.

## Cost

Town shot, battle held, each version switched off and on in place within one run, GPU time from the renderer.

| | Cost, each valid run | Frame with it on (median / p95) | Wall-time check |
| --- | --- | --- | --- |
| ContactShadowFx | 0.51, 0.50, 0.51 ms | 40.2-40.5 / 40.5-40.8 ms | 0.39-0.47 ms |
| Engine | 1.03, 1.05 ms | 40.6-40.9 / 40.9-41.1 ms | 0.93-0.98 ms |

The spread within a run was 0.02-0.10 ms. The control (render scale 100% against 50%) cost 18.5-18.9 ms.

- Metal does have a working GPU timer on 4.8: it read 40 ms and followed wall time.
- Four engine runs read exactly 0.00 ms and are left out. In the two logged frame by frame, the hidden window had stopped drawing (0.5 ms frames, one repeated timer value); the first two show the same frozen value. An exact zero with zero spread from `--gpu-bench` on a Mac means this, not a free effect.

## Looks

The strips are 480x270 crops of the 1080p frame, doubled with nearest neighbour: own, engine, none.

- **Infantry** (`infantry.png`, 42 m): the engine adds a grainy dark patch beside every man, filling the gap between his legs and blurring the outline of his shadow. Ours leaves the shadow's shape alone and adds a small dark spot at each boot.
- **Where the light goes** (`infantry-darkening.png`, x4): ours goes to boots and the foot of grass tufts. The engine's goes mostly to the false patch beside each man. Pixels darkened by more than 24/255 around the men: 302 ours, 2,200 engine.
- **Building foot, road edge, sandbags** (45 m): no difference I can see between own, engine and none. The sandbag shot is at golden hour, the others by day. There are no kerbs in these scenes, so the road edge and building foot stand in.
- **Halos, missing shadows**: none seen in these shots.
- **Shimmer**: not tested with a moving camera. With a still camera in a bare test scene the engine's pattern was identical from frame to frame.
- **Other lights**: in that test scene the engine's version changed only the directional light, and only with its shadow map on. An omni and a spot light changed by no pixels, with or without shadow maps. Not checked in a night battle.

## Does the engine's setting take effect?

Yes, through the game's own `light()` too. In matched frames, pixels changed by more than 24/255 against "none":

| Shot | None again (noise) | Engine |
| --- | --- | --- |
| Lineup | 2 | 16,958 |
| Town | 1 | 10,076 |

## How far to trust the pictures

- `--aivai` without `--focus` can't be compared between runs: the spectator camera picks its own subject. These use fixed cameras.
- Grass sways differently from run to run, so most cross-run pixel counts are noise. The infantry strip uses separate runs whose grass matched. The other strips switch the versions within one held run, where two "none" frames still differ in 0.8-1.5% of pixels; judge them by eye. The own sandbag frame is also slightly brighter overall because it was taken first, while the picture was settling.

## Tooling found wanting (not changed here)

- `tools/launch.py` can't render hidden on a Mac with Godot 4.8: `--embedded` now needs `--remote-debug`, `--wid` and `--editor-pid`. `--window minimized` works.
- `--gpu-bench-only=contact_shadows` prices only the control: the setting isn't in the bench's list. `gpu-bench-used.patch` is the local change used here (adds it, logs raw readings, takes the held-frame shots).

## Commands

```sh
S="--scenario=town --seed=3 --mood=day --static --nohud --focus=-8,-12 --zoom=45 --pitch=-38"
E="--setting rendering/lights_and_shadows/contact_shadow/enabled=true"
# cost (with the patch; FL_BENCH_REVERSE=1 prices the shadows before the control)
python3 tools/launch.py film --window minimized --res 1920x1080 --max-fps 0 --priority normal -- $S --gpu-bench --gpu-bench-at=4 --gpu-bench-only=contact_shadows
FL_NO_CONTACT_FX=1 python3 tools/launch.py film --window minimized --res 1920x1080 --max-fps 0 --priority normal $E -- $S --gpu-bench --gpu-bench-at=4 --gpu-bench-only=engine_contact
# the other shots
#   lineup: --scenario=lineup --mood=day --focus=0,2 --zoom=42
#   works:  --scenario=works --mood=golden --focus=-38,6 --zoom=45
```
