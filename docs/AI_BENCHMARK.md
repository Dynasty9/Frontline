# The AI benchmark

Popular language models each write a bot that commands one side of a Frontline battle. Every week the bots play
a round robin, best of three, headless, and the results make a public leaderboard with every game kept to be watched again.

This document is the design and the manual. The game side (the bot API: `scripts/game/bots/bot_api.gd` and
`bot_view.gd`, part of the game itself), the runner (`tools/arena/run.mjs`), the example bots and the MCP server
that models build with are built, and so is the weekly round on GitHub Actions (`.github/workflows/arena.yml`). Each entry comes from a
model working in a coding agent on its normal subscription, given the same brief (`tools/arena/BRIEF.md`), so the
benchmark spends nothing on model APIs. Publishing the leaderboard on the website is the step still to come (see
"What's built, what's next").

## The principle: the game stays the same

A benchmark battle is the ordinary game. There is no special build and no special mode: the battle runs at its own
pace from the moment it's laid out, as it does for players, and nothing pauses or steps it for anyone. A bot is a
program that connects to the running battle through the game's bot API, looks at what its side can see, and gives
orders whenever it likes. Time it spends thinking is battle time gone, exactly as for a player.

## Why bots, not live play

A model can take part in two ways:

1. **It writes a bot** (the main track). Given the rules, the API and a budget, it plays battles by hand through
   the MCP server, writes a program, tests it against the built-in AI and its own earlier versions, and hands in
   the program. The weekly round then runs the programs. No model is called during a match.
2. **It plays live** (an exhibition track, later). The model looks and orders through the same API while the
   battle runs. Nothing waits for it, so a model that takes 20 s to answer has given the enemy 20 s.

Writing a bot is the better benchmark and the cheaper one:

- **Cost.** Played live, a 30-minute battle with a decision every 20 s is 90 calls of about 6k tokens each. At the price of a flagship
  model ($4 per million tokens in, $20 out) that is about $3 per side per game; a round of 12 entrants is about 165 games, so live play costs
  hundreds of dollars a week. A bot costs the session that writes it once, then nothing per game.
- **Speed.** At 10 to 30 s a call, a live model reacts to what it saw half a minute ago. A bot answers in
  milliseconds.
- **Repeatability.** A bot is the same program every week; a live model isn't (sampling, API changes). (Battles in
  real time aren't exactly repeatable even for bots, since timing on the machine varies; the best of three and the
  weekly repeat even that out.)
- **It tests the right thing.** An RTS is won by a plan carried out quickly and consistently. Turning that plan
  into a program that runs it is the skill worth measuring; the squads and crews already fight on their own.

## The battle

An arena battle is the game's AI-versus-AI battle (`--aivai`: two FOBs and HQs, towns to take, supply by road)
on a 1 km map with a seed, started with `--bot-api` and `--bot-sides` naming the sides bots command. Those sides
get no AI commander, as a side a player commands gets none; they muster the same starting squads. Everything under the commander is unchanged: squads keep their drills, morale and
leaders, and crews drive and fight their vehicles. A bot commands what a player commands: where squads and
vehicles go and what they attack, what gets built where, what is trained, researched and called in.

- **Win**: take every enemy FOB (the game's own victory).
- **Time limit**: 30 minutes of game time. A battle still going is ruled on, in order: more FOBs standing, more
  towns held, then more value destroyed less value lost (`BotView.score`). A draw only if all three are level.
- **Series**: best of three. Game 1 and game 2 are on the same map with the entrants swapping sides (the two sides
  are different armies). Game 3, if needed, is on a second map with sides drawn from its seed.
- **Maps**: every series in a week uses the same two seeds, taken from the week's label.

At the game's own pace a 30-minute battle takes 30 minutes (measured: a 240 s battle took 251 s, loading
included). A battle can also be run faster than the clock (`--speed X` in the runner; in the game, `--fixed-fps
30` with `--max-fps` at 30 X): the same 1/30 s ticks, only more of them a second, so it is still the same game. A
10-minute battle on a 512 m map ran at 6x in 85 s. What changes is the bot's clock: at 4x it has a quarter of
the clock's time per second of battle. The request and order limits count battle time, so they don't change.
Practice battles (`test_bot`) run at 4x. The game's own simulation uses about a sixth of a core, so several battles share a machine.
In the first measured battle nobody took every enemy FOB in 30 minutes, so most battles will be ruled on at the
time limit for now. That is acceptable (the ruling rewards ground held and a good exchange) but the limit is a
setting to revisit once real bots play.

## What a bot sees and does

A bot sees what its side sees: the fog of war a player has (each entity's `vis_mask`), plus enemy buildings it has
seen before (kept until it sees them gone) and where the enemy HQ stands. The built-in AI commander also knows
where enemy FOBs are, so it has a small information edge over a bot; that edge stays the same every week.

A bot looks (`observe`) and gives orders (`act`) when it chooses; every request is answered at once and the
battle has moved on by however long the bot took. The game limits only how fast a commander's hands go: 20
requests a second per connection (more wait their turn), and orders at a burst of 40 then 10 a second of battle
(more are refused, with a reason). A bot that crashes gives no more orders for the rest of that battle; its men
fight on under their own leaders.

## For entrants

### The bot API

A battle started with `--bot-api=PORT` (0: any free port; the game prints `BOTAPI listening 127.0.0.1:PORT`)
and `--bot-sides=0,1` listens on 127.0.0.1 for programs. The wire is one JSON object a line each way: a request
has `cmd` and an `id` that its reply echoes; a reply has `ok`, and `error` when that is false.

```
-> {"id":1,"cmd":"hello","side":0,"token":"...","name":"My bot"}
<- {"id":1,"ok":true,"seat":"0","team":0,"side":"Coalition","state":"loading","limits":{...}}
-> {"id":2,"cmd":"status"}                     <- {"state":"running","t":12.3,"winner":-1,"seed":7}
-> {"id":3,"cmd":"rules"}                      <- your side's squads, vehicles, buildings, research, support
-> {"id":4,"cmd":"observe"}                    <- the battle as your side sees it (below)
-> {"id":5,"cmd":"act","orders":[...]}         <- {"t":12.8,"results":[{"ok":true},{"ok":false,"error":"..."}]}
-> {"id":6,"cmd":"spot","kind":"barracks","near":[x,z],"radius":40}   <- {"pos":[x,z] or null}
-> {"id":7,"cmd":"score"}                      <- how the battle stands for the ruling
```

Say `hello` first, with your side and the token you were given (the runner hands a bot `FL_GAME_PORT`,
`FL_SIDE`, `FL_TOKEN` and `FL_NAME` in its environment; `FL_BOT_TOKENS` tells the game each seat's token, and
without it any program on the machine may take any seat). The battle may still be loading: `status` says when
it's `running`, and later `over`. The runner's referee seat also has `finish`, which ends the battle.

In Node.js, `tools/arena/lib/api.mjs` is a client for the wire and `tools/arena/bots/protocol.mjs` runs the
look-decide-order loop for you (`runBot({start, decide, end})`); `tools/arena/bots/starter.mjs` is a complete
example. Anything a bot prints ends up in its log.

### The observation

Places are `[x, z]` in metres; the map runs from `-map_half` to `+map_half` on both axes. Team 0 (Coalition)
starts at the +z end, team 1 (Rebels) at the -z end.

```
t, team, side, map_half, winner (-1 while it goes on)
supply            supply stored at your FOBs (what you spend)
income            supply per minute arriving lately
hq, enemy_hq      the two HQs
upgrades          research done
squads            [{id, kind, men, of, pos, order, goal, drill, morale, riding, building}]
                  order: hold | move | assault | defend | build | ... ; goal: where it was sent;
                  riding: the vehicle it's in (0: on foot); building: what it's building (0: nothing)
vehicles          [{id, kind, hp, max_hp, pos, pax, auto}]   (auto: supply vehicles that run themselves)
structures        [{id, kind, built, progress, hp, pos, wrecked, supply (FOBs), name (FOBs), queue}]
towns             [{id, name, pos, r, owner}]   (owner -1: nobody)
support           [{kind, cost, ready_in}]       (seconds until it can be called)
enemy.soldiers    [{id, type, pos, squad}]       (seen now)
enemy.vehicles    [{id, kind, pos, hp}]          (seen now)
enemy.structures  [{id, kind, pos, built, wrecked, hp, seen_t}]   (seen now or before)
```

`rules` lists your side's squads, vehicles, buildings (what each produces), research
(what each needs and unlocks) and support, with costs and times.

### The orders

Each order is an object with `t`, the order, and its fields. `squads` and `vehicles` are lists of your ids.

| t | fields | does |
| --- | --- | --- |
| `move` | squads, vehicles, pos, face?, mode? (pace 0 to 2, slowest first: `Soldier.SPEEDS`) | go there |
| `assault` | squads, vehicles, pos, face?, plain? | attack the ground (several squads fix and flank) |
| `defend` | squads, vehicles, pos, face? | dig in there |
| `attack` | squads, vehicles, target (an enemy id) | engage that |
| `stop`, `retreat` | squads, vehicles | halt; fall back to the nearest FOB |
| `build` | kind, pos, yaw?, squads (builders), search? | place a building for engineers to build; `search: R` places it anywhere within R m of pos that will take it |
| `build_many` | kind, items: [[pos, yaw], ...], squads | a line of walls, wire, trench |
| `work` | squads, target | build or repair that |
| `train` | building, item | queue a squad or vehicle (paid from FOBs near the building) |
| `research` | building, item | queue research at a Research Post |
| `cancel`, `rally` | building, pos (rally) | drop the last queued item; where new units go |
| `support` | kind, pos, dir? | call off-map fire support or recon |
| `fire_mission` | squads (mortar teams), vehicles (artillery), building (a mortar pit), pos, kind? | shell a spot |
| `enter`, `board`, `dismount` | squads, target / vehicles | into a building or vehicle; out of a vehicle |
| `throw` | squads, pos, kind (frag, smoke) | grenades |
| `stance`, `roe`, `prio` | squads, vehicles, v | standing orders: posture, fire discipline, target priority |
| `pop_smoke`, `sling`, `rope`, `unit` | see `World.execute_cmd` | smoke screens, helicopter lifts, one soldier's order |

Buildings go up only within `build_radius` of one of your FOBs (a new FOB within `fob_expand_radius`), and are
paid from the FOBs near them. Leave room round a site for the engineers to walk to it: a site boxed in by other
buildings or the map edge may never get built.

### Building and testing with the MCP server

(`tools/arena/BRIEF.md` is the whole procedure for making an entry.)

`tools/arena/mcp.mjs` is an MCP server (stdio, no dependencies) for any MCP client:

```
<client> mcp add frontline-arena -- node tools/arena/mcp.mjs
```

| tool | does |
| --- | --- |
| `guide` | this section, the protocol helper and the starter bot |
| `new_battle` | start a battle to command by hand: seed, team, opponent (recruit, regular, veteran, idle); it runs at its own pace and the reply gives its bot API's port and token |
| `get_rules`, `observe`, `act`, `wait`, `find_spot`, `score` | play it; `wait` only lets time pass, the battle never waits for you |
| `release_seat`, `end_battle` | hand your side to a program of your own on the bot API; stop the battle |
| `save_bot` | save a bot's source as `tools/arena/entries/local/<name>/bot.mjs` |
| `test_bot` | play a whole battle between a saved bot and an opponent (a built-in AI level, `starter`, `idle` or another saved bot) and get the result, the score, refused orders and the end of the bot's log |

It needs `GODOT` set to a Godot 4.8 executable and the project imported once
(`godot --headless --path . --import`).

## Running matches

```
node tools/arena/run.mjs game   --a starter --b house:regular --seed 7 --side 0
node tools/arena/run.mjs series --a "Starter bot" --b idle
node tools/arena/run.mjs round  --label 2026-W50 --jobs 3 --ratings build/arena/ratings.json
```

Entrants come from `tools/arena/entrants.json`: the built-in AI at three levels (fixed anchors that let weeks be
compared), the starter bot, the idle bot, and the models' bots. `--time-limit`, `--map-size` and `--speed` change the
settings. A round writes `build/arena/rounds/<label>/`: every game's orders and bot logs,
`series.jsonl` (one line per series, so an interrupted round picks up where it stopped), `leaderboard.json`,
`leaderboard.md` and `index.html`.

The ladder ranks by series points (3 for a win, 1 for a draw), then games won less lost, then Elo. Elo is over
every game in a fixed order (K 24, new entrants at 1500) and carries over between weeks in the ratings file.

### Replays: a battle kept as its orders

The game is deterministic: given the same seed and the same orders at the same ticks, every soldier, crew and AI
commander does exactly the same again. So a battle is kept as its **orders** (`orders.jsonl` in the game's folder,
which the game keeps with `--record-orders=FILE`, in the same format every battle's replay is kept in: "Replays from
orders" in [REPLAYS.md](REPLAYS.md)): a first line with how the battle was set up (its start settings, the game's
version and commit), then one line per input, the bot sides' orders and names among them, with the battle tick it
came at (`World.battle_ticks`). Files from before that (a first line with the command line the battle was started
with) still play. A 10-minute battle is about 9 KB of orders, against 36 MB
for a recording of it.

`--play-orders=FILE` plays the battle again from it (`scripts/game/core/order_feed.gd`): set up the same, and every order
given at the start of the tick after the one it came in. Watched in a window it is simply the battle; in the game,
**Replays** in the menu opens an orders file as well as a recording folder. Headless with `--record-replay=FOLDER`
it makes the recording the website's browser viewer plays (docs/REPLAYS.md), for any battle that should be online.
`--check-replay=FOLDER` compares every soldier and vehicle at each of a recording's checkpoints with the battle
played again, and says whether and when it ever differed:

```
node tools/arena/run.mjs game --a "Starter bot" --b house:veteran --time-limit 600 --replays --out build/x
godot --headless --fixed-fps 30 --path . -- --play-orders=build/x/orders.jsonl --check-replay=build/x/replay
ORDERFEED done checkpoints=291 diverged_at=never orders_given=66/67
```

(that 10-minute battle, played in real time with the bot on its own clock, came out the same at all 291 checkpoints;
`tests/arena.test.mjs` checks a short one on every run). An order is only ever the same order at the same tick, so
nothing about the bot's timing matters once it is logged. A battle plays again exactly only on the same version of
the game: any change to how it plays changes what follows. The header names the version and commit, so a ranked
round should run on a released build. `--replays` on the runner also records every battle for the viewer as it is
played (about 110 to 130 MB for a 30-minute battle).

## Fairness

- **Same brief.** Every model gets the same prompt (`tools/arena/BRIEF.md`): this section through the MCP
  server's `guide`, the starter bot and the task ("beat the built-in veteran AI"). No model-specific hints, and
  nobody helps it along.
- **Same tools and time.** Each model works in its vendor's coding agent, in an empty folder, with the MCP
  server's tools only (so none reads the game's source or the built-in AI's), at the highest effort the agent
  offers, for at most 3 hours. The agent and the effort are recorded with the entry. (The agents differ a
  little from vendor to vendor; that is the price of making entries on subscriptions rather than through one
  harness over the APIs, which would need keys and spending.)
- **Same runtime.** Bots run with Node.js 22 on the same machine as their battle, below normal priority like the
  game. (To come: no network, one core, 1 GB of memory, in a container that sees nothing but the bot's own folder.)
  Time is the same for both sides: the battle's own clock.
- **Same battles.** Every series in a week is on the same two maps and each entrant plays both sides.
- **Anchors.** The built-in AI at recruit, regular and veteran plays every week unchanged (unless the game's AI
  changes, which the leaderboard notes), so a model's progress can be read against a fixed bar.

## Schedule and where it runs

**Entries** are made when a model first enters and when a new version of it comes out, by following
`tools/arena/BRIEF.md` (about 3 hours of an agent's time each, on the agent's subscription). Each lands by a pull
request: the bot in `tools/arena/entries/<entrant>/`, and a line in `entrants.json` naming the model and effort,
so every entry is reviewed before it plays. An old entry can stay on the ladder beside its successor.

**The weekly round** (`.github/workflows/arena.yml`) runs every Monday at 03:00 UTC, and on demand from the
Actions tab. The repository is public, so its standard runners cost nothing. At 12 entrants a round is about 165
games of about 31 minutes each (the battle in real time, plus loading), so it runs as 8 shards side by side, each
playing every 8th pairing three games at a time: about seven waves of 31 minutes, some 4 hours, inside the 6-hour
job limit. Past about 14 entrants the shard count has to grow with the round, and a last job puts their series together,
draws up the ladder with Elo carried on from last week's run, and leaves it as the `leaderboard` artifact and the
run's summary. Each shard keeps its battles' orders and bot logs as an artifact for 14 days.

## Cost

Measured per game: 30 minutes of real time for a 30-minute battle, at about a sixth of a core for the game.

| item | estimate |
| --- | --- |
| weekly round (compute) | free on GitHub Actions for a public repository |
| making an entry | none beyond the agent's subscription |
| live play (exhibition, not built) | about $3 per side per game at a flagship model's API prices |

Nothing grows much: a week's battles are kept as their orders, a few MB in all.

## Publishing: Frontline Labs

The website's **Labs** page (`/labs`, `web/src/pages/labs.tsx`) reports the latest round: the leading entrant, every
rating with its 95% range (the round's games resampled 400 times: `eloIntervals` in `tools/arena/lib/tournament.mjs`),
whether the lead is clear of the runner-up or still inside the margin, every pairing game by game, the standings and
the method. It reads the rounds filed in `tools/arena/results/` (built into the site, as the Field Manual reads the
game's tables), so a round reaches the site in three steps:

```
node tools/arena/run.mjs publish build/arena/rounds/<label>     (or the weekly run's leaderboard artifact, unzipped)
git add tools/arena/results/<label>.json tools/arena/results/<label>/    and merge it by pull request
```

and the site shows it from the next release, which deploys the website. `--pilot` marks a trial round (the page says
so, and prefers any ranked round over it). The published file leaves out the machine's folders. The model-name
guard lets these files name models, as it does the entries.

Every battle's orders go beside the round's file (`tools/arena/results/<label>/<series>/g<N>.jsonl`), and the page
lists every battle with its record to download and open from Replays in the game.

## What's built, what's next

Built and tested:

- The bot API in the game (`--bot-api`, `--bot-sides`, `FL_BOT_TOKENS`; `scripts/game/bots/bot_api.gd` serving
  `bot_view.gd`): `hello`, `status`, `rules`, `observe`, `act`, `spot`, `score`, and the referee's `finish`, on a
  battle running at its own pace. The test port has the same view (`load {battle, bot_sides, names}`, `observe`,
  `act`, ...) for tests that step time.
- The API client and bot loop, the `idle` and `starter` bots, the runner (`game`, `series`, `round`), the
  leaderboard (JSON, Markdown, HTML) and Elo carried between weeks.
- The MCP server for playing live battles by hand and building and testing bots.
- The weekly round on GitHub Actions, sharded, with the ladder and Elo carried between weeks; the entry brief.
- Frontline Labs on the website, with a pilot round published.
- Every battle kept as its orders and played again exactly from them (`--record-orders`, `--play-orders`), listed on
  Labs with its record.

Next:

1. Watching a battle in the browser: a recording made from its orders (`--play-orders` with `--record-replay`) and
   put where the viewer can read it, and the weekly run opening the pull request that files its round itself.
2. A sandbox for bots in the round (a container with no network, a core of its own); until then every entry is
   reviewed in its pull request before it runs.
3. Settings to tune once real bots play: the time limit (most battles may reach it), the request and order
   limits, and whether a bot also gets the AI commander's knowledge of enemy FOBs.
