# Battle viewing and recordings

The browser viewer is the Godot client renderer, running without simulation,
player commands, networking presence, rank progress, or result submission.
The same observer reads local recordings and public broadcasts.

There are two kinds of replay. **Every battle** is kept as its orders (below),
StarCraft's way: a few kilobytes that play the battle again exactly. A battle can
also be saved as an **observer recording** of what everything did, which the
viewer plays and the website streams, when asked for (below).

## Replays from orders (.flr)

The game is deterministic, so a battle is its start settings (seed, map, sides,
who played) plus every input a person or program gave, at the tick it reached
the host. `BattleOrders` (`scripts/game/core/battle_orders.gd`) writes those as the
battle goes, for every player's battle (not test runs unless `--record-orders=FILE` or
`--record-replay` asks): beside the recording as `orders.flr`, or
`user://replays/<time>.flr`. At the end of a hosted battle the host sends every
player the file with the after-action report, and they keep it too.

What's kept: orders as `World.execute_cmd` takes them (logged at the doors they
come in by: `send_cmd` on the host, `_rpc_cmd`, the bot API, the test port, never
inside `execute_cmd`, which the AI, missions and the tutorial also call); a
player's hands on a vehicle or his commander (`Pilot.take_input`; the host's own
player's ticks are given after the vehicles' own, `World.late_hook`, where he
gave them); pings an AI ally answers (`CoCommand.take_ping`, after the wall-clock
rate limit); players joining, leaving and coming back (`BattlePlayers.joined` and
the rest, with a local battle's reclaim); the length of each tick when the
battle's speed changes (`@dt`); the ticks a local battle held before it began
(`@idle`); a note every 5 s (`@at`), and the end (`@end`). The AI commanders and
everything soldiers and crews do on their own come from the seed.

The file is JSON lines: a header (`frontline_orders`: 2, the version, protocol,
commit when the build knows it, whether the native extension was there, and the
settings as `var_to_bytes` in base64), then `[tick, peer, kind, input]` with
the input as base64 `var_to_bytes` (JSON loses floats' last digits and whether a
number was whole: either is a different battle a minute later), or plain JSON for
the file's own notes, or `[tick, peer, "@pilot", eid, ticks, own]`.

`--play-orders=FILE` (`scripts/game/core/order_feed.gd`) starts the battle from its
settings offline and drives it itself (`World.driven`): one tick a physics frame
(the sim's rays see the physics world as stepped since the last tick, so several
ticks to a step diverge), each as long as when it was played, every input given
at the start of the tick after the one it came in. Headless with `--fixed-fps 30`
that's as fast as the computer goes: a small battle about ten times real time.
`--check-replay=FOLDER` compares every soldier and vehicle with the battle's
observer recording at each checkpoint; `tests/replay-orders.test.mjs` plays a
single-player and two hosted battles (in the host's game, and relayed from a
process of its own as the menu hosts) as a person would (`scripts/test/orders_test.gd`:
orders, a ping, speed changes, a commander and a tank driven by hand, a dropped
connection) and expects them the same at every checkpoint.

**Fingerprints.** Every 60 ticks (2 s) the orders hold `@sum`, the battle's
`BattleOrders.fingerprint` as played: an MD5 over every live soldier's and
vehicle's snapshot (as players are sent them), the battle's RNG state, the live
count and the clock, cut to 48 bits. `OrderFeed` compares each as playback reaches
its tick, prints `ORDERFEED drift at t=...` at the first that differs and ends with
`fingerprints=M/N drift=never|T`; it writes `verify.json` beside the recording,
which the viewer shows ("Matches the battle as played (N checks)", or when it
stopped matching). So any replay checks itself, with no recording to compare.
Measured: a 15-minute 2 km battle (a bot against the house AI) matched 450/450; the
same file with one order taken out stopped matching at the next fingerprint.

**Watching.** `main.watch_orders` (the menu's Replays, or `--watch=FILE`) starts a
headless copy of the game playing the file with `--record-replay` into
`user://replays/watched/<md5>/`, and opens the viewer on that recording while
it's made: the viewer plays from the start, its timeline as long as the battle
was, a bar showing how far it's been simulated; anything simulated can be seeked
at once (its checkpoints are the keyframes). The last six watched are kept, so
watching one again opens at once. Closing the viewer stops the simulation.

**Versions.** A replay plays exactly only in the build it was played in, with the
native extension present or absent alike (it does the battle's sums; the script
fallback rounds differently). The menu marks another version's replays and says
which release to get (`main.replay_mismatch`). Windows, Linux and Mac builds all
ship the extension; the browser has none, so its battles replay only in a browser.

Known gaps: a hosted battle's host with a window steps physics four times a tick
(120 Hz) where its replay steps once; nothing seen so far depends on that, but it
isn't covered by a test. A player who leaves a hosted battle before its end gets
no copy.

## Online

A signed-in player's game puts every battle it kept online (`scripts/autoload/orders_sync.gd`, `Online.orders`): a pass
20 s after launch, every 5 minutes, at sign-in and 15 s after a battle ends, one file every 2 s, newest first. A file
still being written (no `@end`) waits until it has sat 10 minutes. What has gone up is noted in
`user://replays/online.json` (file -> key, or `""` for a file the matchmaker refused), so each goes once. Test runs
(`Online.record_battles` off) and helper processes never upload.

The matchmaker (`matchmaker/src/orders.js`) keeps a battle once, under its key: the first 32 hex digits of the SHA-256
of the file's header line, which `BattleOrders.key_of` works out the same way. Every player's copy of a battle has the
same header, so the same key; the host's report carries it (`orders_key`) and the player's service record keeps it as
`report.orders`, which the website's battle page turns into **Watch in the game** (`frontline://watch/<key>`) and
**Download replay**. Files go to the Supabase storage bucket `battle-orders` (`<key>.flr.gz`), what they say to the
`battle_orders` table; only the service key reaches either. Without it the matchmaker keeps the last 300 in memory.

The menu's **Replays > Online** lists those the running version plays (`GET /orders?version=`); a pick is fetched to
`user://replays/online/<key>.flr` and watched like any other. A battle played on another kind of computer says so,
since it can drift as it plays until "Across computers" below is done.

## Players

- Observer recordings are made only when asked for: `--record-replay[=FOLDER]`, or
  the environment variable `FL_RECORD_BATTLES=1` (a solo battle's own process
  inherits it). A recording runs to megabytes a battle, and saving every one
  filled players' disks. Without one there is no broadcast to the website either.
  Every player's battle is still kept as its orders.
- A recording is saved in `user://replays/` as `index.json` and numbered chunk
  files; keep the folder together when sharing it. **Replays** in the desktop menu
  lists the battles kept as orders; Open file opens a recording folder too.
- Listed, unlocked battles upload automatically when the matchmaker enables
  recording storage. Unlisted, LAN-only, and password-protected games stay local.
- The site's **Battles → Watch** section lists broadcasts and recordings.
  Completed account reports link to their replay when the host had successfully
  started broadcasting before the battle ended.
- Pause, playback speed, and the scrubber affect only the viewer. The host's
  match continues normally. “Latest” seeks to the newest publicly available moment.
- Each uploaded chunk is withheld for one second after receipt, even if the host
  says the match has ended. Two-second chunks, immediate uploads, and half-second viewer polling aim for roughly 3–5 seconds behind play on a healthy connection. Loading and slow networks can add delay.
- If the host closes the game or loses its connection before uploading everything,
  the public recording can be partial. Returning to the menu lets queued uploads
  finish; local chunks remain available even if the public upload fails.

## Deployment

The existing static website alone cannot serve a Godot viewer. Build the web
service with repository-root context and `Dockerfile.web`; it builds the Godot
Web export and React site together, then serves both with nginx. Keep Railway's
`PORT` setting and set build argument `VITE_MATCHMAKER_URL` for a non-production
matchmaker. The viewer uses WebGL 2, the Compatibility renderer, and no threads.
`/game/viewer.json` identifies the supported recording format and network protocol.
Absent or incompatible builds show an explanation instead of an unusable launch.

Mount a persistent volume on the matchmaker and set `REPLAY_DIR` to its directory
(for example `/data/replays`). Without this setting the API reports recording
disabled. The same single matchmaker instance serves recordings through HTTP;
no WebSocket dependency or account/database migration is needed. Requests and
chunks are bounded; uploads require a public active lobby's host token, then a
separate recording token. Neither token is returned by public read endpoints.

Public storage is limited to 500 recordings, 5 GiB total, 256 MiB per recording,
and four hours per battle. Recordings expire after seven days. Expiration is
applied at startup and when recordings are listed or created. Retention and
capacity are deliberately fixed for this first implementation. Local files are
not automatically deleted; each local recording has the same size/duration cap.

## Format and seeking

Format 1 stores independent checkpoints every two seconds, with ten observation
samples per simulated second between them (static entities update once per second).
The first chunk includes the ground, water, scenery, and initial match settings.
Checkpoints contain entity properties and their existing network state; following
frames contain spawns, removals, property changes, effects, and state updates.
Unchanged scenery records and observer packets are cached in small entity-ID blocks; dirty scenery, active buildings, spawns and removals refresh those blocks. Snapshot timestamps are refreshed for each sample. Completed immutable chunks are serialized and compressed by one worker; only finished files enter the manifest. The next chunk and shutdown join any pending worker, bounding memory without dropping samples.

Each chunk is a bounded, zstd-compressed Godot Variant encoded as base64 in JSON.
Decoding never permits objects or scripts. The viewer checks structure, entity
types, and packet boundaries before handing data to the existing renderer.

Saved replays download and validate every part before playback begins. Loading
progress, the timeline, pause, speed, and camera controls are all inside the game
UI. The viewer keeps compressed parts in memory, so playback and scrubbing need
no further chunk downloads. Live broadcasts continue streaming as new parts arrive.

Seeking reconstructs the observer world from the preceding checkpoint and advances
its state to the target. This also clears transient effects. It can take a few
seconds on a large battlefield; the controls show loading and reject overlapping
seeks. Cosmetic debris and effects that occurred before a seek are not reconstructed.
The camera is independent of the recording. Sequential playback keeps the world
and applies the next chunk without rebuilding it.

Public access is via `GET /replays`, `GET /replays/:id`, and
`GET /replays/:id/chunks/:sequence`. The host uses `POST /replays` with
`X-Lobby-Token`, then `POST /replays/:id/chunks` with the recording bearer token.
Chunk retries are idempotent; conflicting or out-of-order chunks are refused.
Metadata and chunks survive service restarts on the persistent volume.

## Verification is separate

Recordings keep ordered player command attempts, joins and disconnects with their
simulation tick, plus the initial settings and checkpoint RNG states. They do
**not** certify determinism or authenticity, and the API always reports
`verified: false`. State checkpoints are observer checkpoints, not full simulation
saves. A future verifier still needs full deterministic simulation coverage,
version-pinned headless builds, a trusted command source, and state-hash comparison.

## Checks and local use

From the repository root:

```text
godot --headless --fixed-fps 30 --path . -- --scenario=attack --seed=3 --quit-after=30 --record-replay=build/example
godot --path . -- --replay=build/example
godot --path . -- --replay=https://your-matchmaker/replays/RECORDING_ID
godot --headless --fixed-fps 30 --path . -- --replay-test --no-stun
python .github/scripts/viewer_build.py web/public/game
```

That exports the browser build as the website serves it (the game, and its photographs in packs beside it: see
"Battle viewer" in `web/README.md`); set `GODOT` to your Godot executable. Then run Vite with `VITE_MATCHMAKER_URL`
pointing to the local matchmaker. The standalone iframe URL is
`/game/index.html?replay=<URL-encoded recording API URL>`.
`tests/replay.test.mjs` checks recording, commands, rewind, forward seek, unit
positions, and malformed input. Matchmaker tests cover authorization, delayed
reads, restart persistence, ordering, retries, and expiry. Website stories cover
available, delayed, unavailable, and expired recordings.

## Across computers

A replay from orders is exact on the same kind of computer it was played on
(a 15-minute 2 km battle: 450 of 450 fingerprints on Windows after Windows, and
on Linux after Linux). Between Linux and Windows it isn't yet: the two build a
different map from the same seed (the landform's heights differ in the last
bits, so a different number of buildings is placed), and soldiers' facings
differ in the last bits from the first tick. The systems' maths libraries round
sine, cosine, powers and the like differently; arithmetic itself is the same.

Making them agree goes in pieces, each measured by `.github/workflows/crossplatform.yml`:
it plays `tests/fixtures/xplat/battle.flr` on Linux and Windows runners with
`--state-dump=DIR` (`scripts/game/core/state_dump.gd`: the generated map's arrays and
structures, then every soldier and vehicle each tick, as exact bits) and
`tools/xplat/compare.py` names the first thing that differs; the Windows run's
`fingerprints=M/N` says how far into the battle it still matches.

1. The check itself (this workflow).
2. Map generation from exact maths.
3. The battle's maths, a few systems at a time, first differences first.
4. Physics (Jolt), in its cross-platform deterministic mode or around it.
5. Mac.

**Our own build of Godot** (`engine/portable-math.patch`, `.github/workflows/portable-engine.yml`)
does pieces 2 to 4 at once, in the engine rather than the game: every `Math::` function from one
portable library, and Jolt in its cross-platform deterministic mode. Measured in CI (10 Dec 2026):
the fixture played on Linux and on Windows with it is identical to the bit, map included, and a
10-minute 2 km AI battle played on Linux replayed on Windows at 299 of 299 fingerprints. The sim
runs at the same speed as stock Godot built the same way (480 men and 20 vehicles in combat, four
runs each in turn: tick p50 35.99 ms against 35.87, inside the runs' own spread). The game's
releases don't use it yet.

To compare two computers by hand: play the same file on each with
`--play-orders=FILE --state-dump=DIR --quit-after=12`, then
`python3 tools/xplat/compare.py DIR_A DIR_B`.

**Without Windows.** `tools/xplat/wobble.sh [ORDERS] [SECONDS] [TICKS]` plays the
same orders twice on Linux, once with `tools/xplat/wobble_libm.c` preloaded:
every answer from the system's maths library (sin, cos, pow, exp, log, atan2...)
one bit off, as another computer's library would be. Where the two dumps differ,
the game leans on the system's maths there; `scripts/game/xmath.gd` (XMath) is
the maths that doesn't. It finds in a minute what the Windows run finds in
twenty, though Windows stays the judge (its compiler and physics can differ in
other ways too).
