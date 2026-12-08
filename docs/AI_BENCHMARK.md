# The AI benchmark

Popular language models each write a bot that commands one side of a Frontline battle. Every week the bots play
a round robin, best of three, headless, and the results make a public leaderboard with a replay of every game.

This document is the design and the manual. The game side (`scripts/test/arena.gd`, served by the test port), the
runner (`tools/arena/run.mjs`), the bot protocol, the example bots and the MCP server that models build with are
built. The authoring step that has each model write its bot, the weekly schedule and the public page are designed
here and wait on decisions about money, keys and hosting (see "What's built, what's next").

## Why bots, not live play

A model can take part in two ways:

1. **It writes a bot** (the main track). Given the rules, the API and a budget, it plays battles by hand through
   the MCP server, writes a program, tests it against the built-in AI and its own earlier versions, and hands in
   the program. The weekly round then runs the programs. No model is called during a match.
2. **It plays live** (an exhibition track, later). The runner shows the model the battle every N seconds of game
   time and the model answers with orders. The game holds still while it thinks.

Writing a bot is the better benchmark and the cheaper one:

- **Cost.** A 30-minute battle with a decision every 20 s is 90 calls of about 6k tokens each. At Claude Opus 5.5
  prices that is about $3 per side per game; a round of 12 entrants is about 165 games, so live play costs
  hundreds of dollars a week. A bot costs its authoring session once, then nothing per game.
- **Time.** At 10 to 30 s a call, a live 30-minute battle takes 30 to 45 minutes of real time. A bot battle takes
  about 5.
- **Repeatability.** A bot plus a seed replays exactly; a live model doesn't (sampling, API changes).
- **It tests the right thing.** An RTS is won by a plan carried out quickly and consistently. Turning that plan
  into a program that runs it is the skill worth measuring; the squads and crews already fight on their own.

## The battle

An arena battle is the game's AI-versus-AI battle (`--aivai`: two FOBs and HQs, towns to take, supply by road)
on a 1 km map with a seed. For each side an entrant plays, the AI commander is taken off
(`Arena.seat_agents`). Everything under the commander is unchanged: squads keep their drills, morale and
leaders, and crews drive and fight their vehicles. A bot commands what a player commands: where squads and
vehicles go and what they attack, what gets built where, what is trained, researched and called in.

- **Win**: take every enemy FOB (the game's own victory).
- **Time limit**: 30 minutes of game time. A battle still going is ruled on, in order: more FOBs standing, more
  towns held, then more value destroyed less value lost (`Arena.score`). A draw only if all three are level.
- **Series**: best of three. Game 1 and game 2 are on the same map with the entrants swapping sides (the two sides
  are different armies). Game 3, if needed, is on a second map with sides drawn from its seed.
- **Maps**: every series in a week uses the same two seeds, taken from the week's label.

A battle at 30 minutes takes about 5 minutes of real time on one core (measured: `--aivai --seed=3`, 1800 s in
5 min 9 s). In the first measured battle nobody took every enemy FOB in 30 minutes, so most battles will be
ruled on at the time limit for now. That is acceptable (the ruling rewards ground held and a good exchange) but
the limit is a setting to revisit once real bots play.

## What a bot sees and does

A bot sees what its side sees: the fog of war a player has (each entity's `vis_mask`), plus enemy buildings it has
seen before (kept until it sees them gone) and where the enemy HQ stands. The built-in AI commander also knows
where enemy FOBs are, so it has a small information edge over a bot; that edge stays the same every week.

Each decision, every 2 s of game time (as often as the regular AI commander looks), the runner sends the bot
an observation and waits up to 2 s of real time for its orders. The game holds still meanwhile, so a slow bot
loses only the orders it was late with, never game time. Both sides look at the same moment, and whose orders go
in first alternates.

At most 40 orders per decision. A bot that crashes gives no more orders for the rest of that battle; its men
fight on under their own leaders.

## For entrants

### The protocol

A bot is a program in any language that reads JSON lines on stdin and writes JSON lines on stdout:

```
runner -> bot   {"type":"start","team":0,"side":"Coalition","seed":7,"rules":{...},"decision_seconds":2,"time_limit":1800}
runner -> bot   {"type":"observe","obs":{...},"results":[...]}
bot -> runner   {"orders":[...]}
runner -> bot   {"type":"end","winner":0,"score":[...]}
```

Answer every `observe` with exactly one line `{"orders": [...]}` (an empty list is fine). `results` says what
came of each of your previous orders: `{"ok": true}` or `{"ok": false, "error": "..."}`. Anything you print to
stderr ends up in your log. Lines on stdout that don't start with `{` are ignored. In Node.js,
`tools/arena/bots/protocol.mjs` does the wire for you; `tools/arena/bots/starter.mjs` is a complete example.

### The observation

Places are `[x, z]` in metres; the map runs from `-map_half` to `+map_half` on both axes. Team 0 (Coalition)
starts at the +z end, team 1 (Rebels) at the -z end.

```
t, time_limit, team, side, map_half, winner (-1 while it goes on)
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

`rules` (sent once, in `start`) lists your side's squads, vehicles, buildings (what each produces), research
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

`tools/arena/mcp.mjs` is an MCP server (stdio, no dependencies) for any MCP client:

```
claude mcp add frontline-arena -- node tools/arena/mcp.mjs     # Claude Code
codex mcp add frontline-arena -- node tools/arena/mcp.mjs      # Codex
```

| tool | does |
| --- | --- |
| `guide` | this section, the protocol helper and the starter bot |
| `new_battle` | load a battle to command by hand: seed, team, opponent (recruit, regular, veteran, idle) |
| `get_rules`, `observe`, `act`, `step`, `find_spot`, `score` | play it a step at a time |
| `save_bot` | save a bot's source as `tools/arena/entries/local/<name>/bot.mjs` |
| `test_bot` | play a whole battle between a saved bot and an opponent (a built-in AI level, `starter`, `idle` or another saved bot) and get the result, the score, refused orders and the end of the bot's log |

It needs `GODOT` set to a Godot 4.7 executable and the project imported once
(`godot --headless --path . --import`).

## Running matches

```
node tools/arena/run.mjs game   --a starter --b house:regular --seed 7 --side 0
node tools/arena/run.mjs series --a "Starter bot" --b idle
node tools/arena/run.mjs round  --label 2026-W50 --jobs 3 --ratings build/arena/ratings.json
```

Entrants come from `tools/arena/entrants.json`: the built-in AI at three levels (fixed anchors that let weeks be
compared), the starter bot, the idle bot, and the models' bots. `--time-limit`, `--decision`, `--think` and
`--map-size` change the settings. A round writes `build/arena/rounds/<label>/`: every game's replay and bot logs,
`series.jsonl` (one line per series, so an interrupted round picks up where it stopped), `leaderboard.json`,
`leaderboard.md` and `index.html`.

The ladder ranks by series points (3 for a win, 1 for a draw), then games won less lost, then Elo. Elo is over
every game in a fixed order (K 24, new entrants at 1500) and carries over between weeks in the ratings file.

### Replays

Every game is recorded with the game's own battle recording (`--record-replay`, docs/REPLAYS.md): a folder of
`index.json` and compressed chunks. Watch one with `godot --path . -- --replay=<folder>`, or in the browser viewer
the website already has once the recordings are uploaded (the matchmaker's `/replays` API takes uploads from a
host; a benchmark upload path is part of the hosting step below). A recording takes about 20 MB for the first 5 minutes (the map) and about 18 MB for every 5 minutes after, so
about 110 to 130 MB for a 30-minute battle and some 20 GB for a week's 165 games.

## Fairness

- **Same brief.** Every model gets the same prompt: this section, the starter bot and the task ("write a bot
  that beats the built-in veteran AI"). No model-specific hints.
- **Same tools and budget.** The MCP server's tools only, run through one neutral harness per vendor API (the
  Anthropic Messages API and the OpenAI Responses API, the same tool loop, the same system prompt), with the same
  caps for everyone: tokens in and out, tool calls (e.g. 300), `test_bot` battle-minutes (e.g. 240) and wall time
  (e.g. 3 hours). Models with thinking run at a stated effort level, recorded on the leaderboard.
- **Same runtime.** Bots run with Node.js 22, no network, one core, 1 GB of memory, 2 s per decision, in a
  container that sees nothing but the bot's own folder. A bot that times out often is still judged on its battles.
- **Same battles.** Every series in a week is on the same two maps, each entrant plays both sides, and the order
  in which two bots' orders apply alternates every decision.
- **Anchors.** The built-in AI at recruit, regular and veteran plays every week unchanged (unless the game's AI
  changes, which the leaderboard notes), so a model's progress can be read against a fixed bar.

## Schedule and where it runs

**Authoring** happens when a model first enters, when a new version of a model comes out, and then monthly (or
weekly, if the budget allows). Each authoring session writes `tools/arena/entries/<label>/<model>/` (the bot,
its transcript and token counts) and is added to `entrants.json` by a pull request, so every entry is reviewable.

**The weekly round** runs on GitHub Actions on a schedule (the repository is public, so standard runners cost
nothing): about 165 games of about 5.5 minutes at 12 entrants is about 15 CPU-hours, so the round is split into a
matrix of jobs by pairing (each under the 6-hour job limit), and a last job gathers the series, draws up the ladder
and publishes it. Godot, the native extension and the import are cached the way `check.yml` already caches them.

**Model calls happen only in authoring**, so API keys are only needed there: as repository secrets
(`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`) used by a manually started authoring workflow, never by pull-request CI.

## Cost

Measured per game: about 5 minutes of one core for a 30-minute battle. Tokens, from the published prices
(Claude: Opus 5.5 $4/$20 per million tokens in/out, Sonnet 5.5 $2/$10, Haiku 5.5 $0.10/$0.50, Fable 5.2
$8/$40; OpenAI as of November 2026: GPT-6.2 Astra $8/$40, GPT-6.2 Sol $2/$10, GPT-6.1 Terra $1/$5, GPT-6 Luna
$0.10/$0.50):

| item | estimate |
| --- | --- |
| weekly round (compute) | free on GitHub Actions for a public repository |
| one authoring session, capped at 3M tokens in and 200k out | up to $16 (Opus 5.5), $32 (Fable 5.2, GPT-6.2 Astra), $8 (Sonnet 5.5, GPT-6.2 Sol), $4 (GPT-6.1 Terra), under $1 (Haiku 5.5, GPT-6 Luna); much less with prompt caching |
| eight models authoring | up to about $115 a round, probably $30 to $60 with caching |
| live play (exhibition) | about $3 per side per game at Opus 5.5 prices |

Authoring monthly rather than weekly cuts that to a quarter, and the weekly round costs nothing in tokens either way.

## Hosting the leaderboard

The round writes a static `index.html` that can be published as it is (GitHub Pages from the workflow, at no
cost). The better home is the website, which already has leaderboards and a replay viewer: a `/benchmark` page that
reads `leaderboard.json`, with each game's Watch link opening its replay. The recordings need storage the matchmaker
already has (its `REPLAY_DIR` volume, capped at 5 GiB and seven days), so a benchmark week's recordings (about 165
games, some 20 GB) need object storage (or a much bigger volume), or only some games keep their replay (each
series' deciding game, say, or the top of the table).

## What's built, what's next

Built and tested:

- The arena API on the test port: `load {battle, agents, names}`, `observe`, `act`, `rules`, `spot`, `score`
  (`scripts/test/arena.gd`). Exported builds leave it out, as they leave the test port out.
- The bot protocol, `idle` and `starter` bots, the runner (`game`, `series`, `round`), the leaderboard (JSON,
  Markdown, HTML) and Elo carried between weeks.
- The MCP server for building and testing bots.

Next, once the decisions in the pull request are made:

1. The authoring harness: one neutral tool loop over the MCP tools for the Anthropic and OpenAI APIs, with the
   budgets above, writing the entry folder and its transcript. Needs API keys and a spending cap.
2. The bot sandbox (a container with no network) and the GitHub Actions workflows: a scheduled round, a manual
   authoring run.
3. Publishing: GitHub Pages first, then the website's `/benchmark` page with replays.
4. Settings to tune once real bots play: the time limit (most battles may reach it), the decision interval, and
   whether a bot also gets the AI commander's knowledge of enemy FOBs.
