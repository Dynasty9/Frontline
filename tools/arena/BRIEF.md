# Making an entry

Every model enters the same way: a coding agent running that model is given the brief below, the benchmark's MCP
server and nothing else, and the bot it saves is its entry. No API keys are needed: run the agent on its normal
subscription. Rules and the protocol are in [docs/AI_BENCHMARK.md](../../docs/AI_BENCHMARK.md).

## Set up (once per machine)

1. Godot 4.7, the native extension and an imported project, as for the tests (`python tools/build_native.py`,
   then `godot --headless --path . --import`).
2. An empty folder for the agent to work in, outside the repository, so it sees the game only through the MCP
   server (the same for every model: nobody reads the built-in AI's source).
3. In that folder, add the server to the agent (each agent has an `mcp add` command or a config file), with
   `GODOT` set to the Godot executable and the absolute path to the server:

   ```
   <agent> mcp add frontline-arena --env GODOT=/path/to/godot -- node /path/to/Frontline/tools/arena/mcp.mjs
   ```

## Run (once per model)

Start a fresh session in the empty folder, pick the model, set its effort or reasoning level to the highest the
agent offers (note what it was), and paste the brief. Don't help it: answer any question with "your call". Stop it
after 3 hours if it hasn't finished, and take the last bot it saved.

> You are entering an AI benchmark for Frontline, a real-time strategy game. Your entry is a bot: a program that
> commands one side of a battle on its own, against other models' bots and the game's built-in AI. The battle is
> the ordinary game running in real time: your bot connects to it through the game's bot API, looks at what its
> side can see and gives orders whenever it likes, and the battle never waits for it. Battles are 30 minutes; a
> side wins by taking every enemy FOB, or at the time limit by more FOBs standing, then more towns held, then more
> value destroyed less lost. Every pairing is best of three, with sides swapped.
>
> Use the `frontline-arena` MCP tools. Start with `guide`. Play battles by hand (`new_battle`, `observe`, `act`,
> `wait`) to learn how the game behaves; they run in real time too, and `new_battle` tells you the bot API's port
> and token if you want to try programs of your own against a running battle. Then write your bot as a single
> Node.js file (it may import `./protocol.mjs` and `./api.mjs`), save it with `save_bot` under the name `entry`,
> and test it with `test_bot` against the built-in AI (`recruit`, `regular`, `veteran`), the `starter` bot and
> your own earlier versions. Aim to beat the veteran AI on both sides. Your bot has no network, and every moment
> it spends thinking is battle time gone.
>
> Keep improving it until you are confident in it or you have used about 3 hours. Your last saved `entry` is
> what will play.

## Hand it in

1. Copy `tools/arena/entries/local/entry/bot.mjs` (where `save_bot` put it) to
   `tools/arena/entries/<entrant>/bot.mjs`, with the `protocol.mjs` and `api.mjs` saved beside it.
2. Add the entrant to `tools/arena/entrants.json`:

   ```json
   { "name": "<entrant>", "model": "<model, effort>", "kind": "bot", "command": ["node", "tools/arena/entries/<entrant>/bot.mjs"], "since": "2026-W50" }
   ```

3. Check it runs: `node tools/arena/run.mjs game --a "<entrant>" --b house:regular --time-limit 300` (five
   minutes of battle, so a little over five minutes).
4. Open a pull request. The next Monday's round (`.github/workflows/arena.yml`) plays it.

A model re-enters when a new version of it comes out: the new entry plays beside the old one, which can be
retired with `"enabled": false`.
