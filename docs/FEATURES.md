# What's in Frontline

The long version: how each system works and why. For the short version, see the [README](../README.md).

- [Full controls reference](#full-controls-reference)
- [Watching the AI](#watching-the-ai)
- [Multiplayer in detail](#multiplayer-in-detail)
- [In a browser](#in-a-browser)
- [The console: finding out why it's slow](#the-console-finding-out-why-its-slow)
- [Missions](#missions)
- [The systems](#the-systems)

## Full controls reference

These are the default keys. **Settings Ã¢â€ â€™ Controls** (`scripts/autoload/keys.gd`, `scripts/ui/menu/controls_page.gd`)
changes any of them:

- **By category:** camera, saved views, orders, abilities and fire support, building, control groups,
  co-commanders, interface, photo mode, observer, with the mouse's own controls listed at the end for reference.
- **Two keys per action.** A key can be a combination with Ctrl, Shift or Alt, a modifier on its own (Pan
  faster is Shift), or a mouse side button.
- **Rebinding:** click a key and press the new one. Esc cancels, right-click clears.
- **Clashes.** A key another action already has is moved off it, with a line saying so and an Undo. Keys only
  clash where both could be live at once: the turn-the-building key while placing doesn't clash with retreat,
  and observer keys don't clash with orders. Photo mode's keys are live only while it's on, so they clash only
  with each other and the interface's keys.
- **Matching.** The closest match wins: an exact combination first, then a key with extra modifiers held, so
  Shift + R still retreats while Ctrl + F follows rather than calling a fire mission.
- **Finding and resetting:** search by action or key, reset one action or everything (a second click
  confirms).
- **Saved** to `user://keybinds.cfg`, only the keys that differ from the defaults, so a new default reaches
  anyone who never changed that key.
- **Hints follow your keys:** the command card, the F1 help, the support buttons, the mode line, tooltips,
  camera messages and the loading-screen tips.
- Two optional actions start unbound: a ping key (tap: ping at the cursor; hold: the ping wheel) and a key that
  steps through your co-commanders' views.

| | |
|---|---|
| Camera | WASD / arrows / screen edge pan (Shift: faster), mouse wheel zoom toward the cursor (or + / -), Q/E turn, Page Up / Page Down tilt. Middle-drag turns and tilts; **Alt+middle-drag grabs the map** and pans (Settings swaps the two). **Backspace** squares the view up again, **Ctrl+F** follows the selection, **F9** cycles cameras on one selected object, **Ctrl+F5..F8** save a view and **F5..F8** go back to it. On a Mac's trackpad: two fingers grab the map (or zoom, a setting), pinch zooms, Option + two fingers turn and tilt |
| Minimap | Click or drag to look there, right-click to send the selection, wheel to zoom. Click the compass needle to square the view up. **Alt+click** pings, **Alt+right-drag** draws for your side |
| Co-commanders | **Alt+click** pings what's under the cursor (an enemy: "enemy spotted"; one of ours: "watch this"; the ground: "look here"). **Hold Alt + left button** for the ping wheel (attack, on my way, need support, danger, defend, look; let go in the middle to call it off). **Alt+right-drag** draws a line for your side. In the Command Net, click a name to look where they're looking, the screen button (or a double-click) to watch their view live |
| Select | Left-click a soldier to select his squad, drag a box, double-click for all of that type on screen. **Alt+click** a soldier (or click his name in the squad panel) to command just him |
| Groups | Ctrl+1..9 set, 1..9 recall (double-tap to jump there) |
| Orders | Right-click: move (Shift = fast run; **drag** to set which way they face: vehicles too, backing in or driving round to keep their front armour that way), attack enemy, build/repair your structure, enter tunnel / MG nest / watchtower, send men up a tower (church, clock tower, water tower, radar mast, roof ladder). The **cover pips** under the cursor show where each man will end up: green hard cover, lime medium, yellow soft (hides, doesn't stop bullets), grey dot none, red caught in the open; a tick on a pip points the way he'll fire over the barrier, and the label says how (prone, kneeling, standing, round the edges) |
| High-level | **X attack-move** (or Ctrl+right-click): the squad bounds forward by fire teams, cover to cover, fights whatever it meets, then digs in at the objective. **B defend**: click the area (drag to face) and the squad spreads into the best cover there and holds. **R retreat** to the nearest FOB (routes around known enemy fire, suppression halved). **H hold** |
| Delegate | **I** opens the intents on the command card: pick **Hold sector**, **Take objective**, **Screen**, **Reserve** or **Ambush**, then click the place (drag toward the enemy to set the front) and the XO carries it out. **Shift+I** takes the selection back; so does any order of your own to one of them. Each intent can have a key of its own (Settings > Controls, unbound to begin with) |
| Mixed groups | Give squads on foot and ground vehicles one Move order to drive at the selected foot pace. A fresh vehicle-only move restores normal driving speed. |
| One soldier | With a single man picked out: right-click to move him into the best cover at that spot, right-click an enemy to engage, a nest or mortar pit to man it; G / T throw, H hold, R fall back. Any squad order brings him back into the squad |
| Standing orders | **K stance** (auto, prone, crouch, stand) and **J fire discipline** (fire at will, return fire, hold fire) for squads or one picked-out soldier; for vehicles J and **N target priority** (auto, armour, infantry), **T smoke** (vehicles alone selected), **U dismount**. The command card shows each order in force and drops half the men aboard, or one squad of several |
| Squad | G grenade, T smoke, F mortar fire mission (mortar teams: see **Fire missions** below) |
| Build | Select infantry, click a building in the command card, left-click to place (R turns 90 degrees, Shift+wheel or Shift + two fingers 45). Everything snaps to a 1 m build grid, shown round the cursor while you place. **Click and drag** to lay a whole line of trenches, sandbags, wire, walls or tank traps (lines run at 45 degree headings) |
| Defenses | Emplacements are crewed by any idle soldier standing next to them. Right-click a bunker with a squad to garrison it. Select a mortar pit for HE / smoke fire missions |
| Support | The buttons above the minimap (Z arms the first one ready): press on the target, **drag** to set the run-in direction for gun runs, bombing runs and recon passes, then release to call it in. A click keeps the default approach; orbiting support targets an area without a direction. The batteries behind the lines (155s, mortars, rockets, smoke) are fire missions: a click lays an open sheaf, a drag a linear one along the drag, F while aiming converges the 155s and mortars on one spot |
| Observer | C director camera, V whose eyes to watch through, P pause, [ ] speed, F2 hide the interface. **Fire support** (observer bar) launches any air or artillery support anywhere to watch it |
| At a vehicle's controls | Select one vehicle of yours and press **M** to take its controls (F, M or Esc hands it back). W / S drive, A / D steer (a boat: engines and helm), Space brakes. In a helicopter or drone the nose follows the mouse: W / S fly forward and back, A / D slide, Space / Ctrl climb and descend, Q / E turn, hold Alt to look round freely, H hover hold. The mouse lays the sight; left button fires the main armament, right the second (coaxial machine gun, a gunship's rockets), R or the middle button launches a missile, G fires the smoke dischargers. V changes the view, Z or the wheel the sight's magnification, **F1** shows the vehicle's controls |
| Your commander | **Shift+M** opens the barracks, where you kit him out (arrows or clicks) and send him in: out of the door of a Barracks you've built, or by parachute over the cursor (with him on the field already, it goes back to him). **L** switches his torch or laser. The movement keys steer the canopy. On foot, in first person: W / S / A / D move, Shift sprints, C crouches (Ctrl held), Z prone, Space jumps, the mouse looks, left button fires, right button aims down the sights, R reloads (quicker with rounds left than shot dry), I looks over what he's carrying, G throws a grenade (hold it to burn the fuze down first), **middle mouse (or T) marks what you're looking at** for your side (an enemy in sight: "enemy spotted", following him; anything else: "look here"; T does it at a vehicle's controls too, and everyone's marks stand over the ground on your glass), V first / third person, F1 the controls. In first person you see only your hands and rifle. **F** (or M) beside a vehicle of yours climbs in and takes its controls; F again steps out. **B** or Esc returns to the map |
| Photo mode | **F9** opens and closes it (Esc closes it too). WASD fly the way the lens looks (Shift faster, Ctrl slower), E / Q up and down, Z / C roll (Backspace levels it), hold a mouse button and drag to look, the wheel zooms, Space takes the picture, F2 hides the panel |
| Command view | Tab tactical map (**hold Tab**: battle statistics), O order of battle (click a unit to select it and look at it, double-click to zoom in), the buttons beside the minimap turn map layers on and off (unit symbols, orders and attack plans, intelligence, fog of war, weapon ranges, soldier labels) |
| Other | Home cycles FOBs, Space jumps to the last alert or ping (both glide there), Enter chats (Shift+Enter: team), L message history, F1 help, F3 performance overlay, **F4 field manual**, **` (or ~) the console**, Esc menu |

## Watching the AI

**Watch AI Battle** puts you behind the camera while two AI commanders fight. A director camera cuts
between the hottest fighting and follows individual soldiers (the caption at the bottom says who and what
they're doing). The observer bar at the top has pause, speed (0.25x to 4x), director on/off and
"View": both sides, or one side's fog of war. Move the camera yourself and the director lets go; press **C** to hand it back.

## Photo mode

**F9** (Settings > Controls) opens photo mode in any battle, a replay or while spectating (`scripts/game/player/photo_mode.gd`,
its panel `scripts/ui/hud/photo_panel.gd`):

- **The action holds still** in a solo battle or offline, the way the pause key holds it (the director's speed,
  which a solo battle's private host follows too), and in a replay by the replay's own speed. In multiplayer it
  never stops the battle: a host with anyone else in it, even a player still loading, plays on, and so does a
  client. Only the camera comes off.
- **The interface goes:** the HUD, the replay's controls and the performance overlay, and with them what marks
  the selection and a building being placed. The fog of war's shading on the ground can go too (only the
  drawing: who sees what is the host's, as ever).
- **A free camera** replaces the commander's orbit: WASD (the pan keys) fly the way the lens looks, the rise and
  sink keys straight up and down, easing in and out and faster the higher it is; holding a mouse button and
  dragging looks round, the wheel zooms. It stays between 0.6 m and 260 m over the ground and 120 m inside the
  map's edge, looks no more than 85 degrees up or down, and rolls up to 45 degrees either way.
- **The panel** (Signal, a sheet at the right edge; F2 hides it): field of view (15 to 90 degrees), focus (0.5 to
  600 m, on a logarithmic bar) and blur, real depth of field from the scene's `CameraAttributesPractical` with
  a round, high-quality bokeh while it's on; exposure in stops over the time of day's own; the time of day
  (`Atmosphere.apply_mood`); the colour grade with its contrast and saturation; vignette and grain; and the
  camera-and-lens passes (flare and glare, sun shafts, local exposure, eye adaptation, film look, heat haze), each on or off
  for the picture through `Atmosphere.look_override` whatever the settings say. The browser's renderer has none of
  those passes and no depth of field, so their rows aren't there.
- **The picture** (Space, or Capture) is the frame without the panel or any overlay, the film look kept, saved as
  a PNG in `user://screenshots/` (named by the date and time) with a note saying where. **Supersample** draws it
  at twice the render scale (as long as its long side stays within 7680 pixels) and scales it down, widening the
  depth of field's blur to match; in a browser, where a page's storage is out of reach, it's downloaded as well.
- **Leaving** (F9 or Esc, or the battle ending) puts back the camera, the battle's speed, the interface and every
  value it changed. Nothing is written to the player's settings.

The test switches `--photo-at=S --photo=key:value,... --photo-shot=PATH --photo-capture --photo-quit` open it in a
run and save the screen or a picture (listed with the other screenshot flags in `docs/DEVELOPMENT.md`), and
`tests/unit/photo_mode.gd` checks that entering and leaving put everything back.

## Multiplayer in detail

- The host is the authoritative server and runs the entire simulation, including the AI.
- **The line to the host** (`scripts/ui/debug/net_watch.gd`, drawn by the performance overlay). **Ping** (Settings >
  Display, off to begin with) shows the round trip beside the frame rate with four signal bars: LOCAL for a solo
  battle's own simulation on this computer, HOST in a battle you host in this window. Whatever the settings, a **LAG**
  warning comes up on the same line while the battle lags, saying why: the host's simulation running behind real time,
  updates arriving far apart, packets lost, or a slow or swinging round trip (a solo battle's line never leaves the
  computer, so only the first two count there). When the host sends nothing for 3 seconds while the battle runs (or,
  paused, its connection goes quiet), **HOST NOT RESPONDING** (**SIMULATION NOT RESPONDING** in a solo battle)
  appears across the top with how long it has been, and **CONNECTION RESTORED** when it answers again. A frame this
  copy spent stalled isn't counted against the host.
- **Hosting.** **Host a Battle** sets up the lobby: a name, the mode (**Co-op vs AI**: every player on one side and
  the AI commanding the other; **Versus**: players pick sides, and the AI can take an empty one; or a **Mission**
  played together), the seats (2 to 8), the time of day, drop-in, an AI commander alongside the players, and who
  can join: **Public** (listed), **Password** (listed with a padlock; the password never leaves the host, which
  checks what joiners send and asks again when it's wrong) or **Unlisted**. Missions' **Host Co-op** opens the same
  setup on that mission, so a co-op mission is listed like any other battle.
- **The server browser** lists every battle being hosted, online (from the matchmaker) and on the local network:
  name, host, mode (and side or mission), players and seats, whether it's in the lobby or running (open to drop-in or
  closed), and how good the connection should be (LAN, direct, hole punching, or a strict router). It can be searched,
  filtered (mode, full, running, passworded) and sorted by any column, refreshes itself every 10 seconds, and shows
  the chosen battle's sides and seats beside the list. Double-click (or **Join**) to join; a battle with a password
  asks for it first. **Direct connect** takes an address (and a port and password). A dialog ticks off each step of a
  join (checking the connection, asking the host to open the way in, connecting, joining the lobby) and says plainly
  what went wrong if it fails.
- **LAN discovery.** A host broadcasts a small beacon (UDP port 7787) every second with what the server browser
  needs; the browser listens while it's open, so battles on the same network show up with no internet. A battle that
  is listed online and also heard on the LAN is joined over the LAN.
- **The lobby** shows the two sides as columns: each player with their ready state (and HOST and YOU tags), the AI
  commander where the AI will play, the open seats, players still connecting, and anyone watching. Players switch
  sides (where the mode allows), watch instead, press **Ready**, and chat; the host changes the settings, removes
  players and starts when they like. Pressing **Ready** shows at once and the chat tells everyone. If the host presses
  Start while anyone isn't ready, the lobby names them to everyone and counts down 25 seconds (shown to all, beside
  the header's figures): the battle starts when it runs out or as soon as everyone is ready, and the host's **Start
  now** skips the wait. A player arriving gets a chime and their row
  lights up, and the host's taskbar flashes if the game isn't in front. Names are made unique (a second "Commander"
  becomes "Commander 2"). **Copy invite link** gives the website's page for a listed battle (`/?join=<id>`), which
  any player in the lobby can send a friend. Closing the lobby tells everyone in it why.
- **Matchmaking.** Listed battles are on the matchmaker (`matchmaker/`, a small Node service on Railway), which also
  hears each battle's mode, sides and whether it's locked. **Find Match** joins the best open battle (ones still in
  the lobby first, then the fullest; never one with a password) or, if there is none, hosts one for the next player
  to find. The matchmaker only introduces players: game traffic goes straight between them.
- **Getting through routers.** Before hosting, the game asks two public STUN servers what address and port its
  router shows the internet for the game port. A joiner does the same from a fresh port; the matchmaker swaps the
  two (the host hears about the joiner on a long poll), both send packets at each other so each router lets the
  other in, and ENet connects directly ("UDP hole punching"). Players behind the same router get the host's LAN
  address. If the two STUN servers see different ports the router is "symmetric" and can't be punched; the lobby
  says so, and that host needs UDP port **7777** forwarded. If a joiner isn't through in 12 seconds, Find Match
  moves on to the next battle.
- **The website** (`web/`) is pages, like any online game's site: a front page that shows the game off, Play,
  the Field Manual (how the game fights, and every soldier, squad, weapon, vehicle, building, fire mission and
  upgrade with its figures and 3D model), the live battles, the ranks and insignia, your profile and the changelog.
  Every page sits on the menu's living topographic map, quieter behind the text. Sign in, in the header, opens a dialog
  over whatever page you're on, and once you're in it takes you to your profile. It lists the battles being hosted,
  each with a **Join** link, `frontline://join/<id>` (and a Find Match one, `frontline://find-match`). Its Play page launches the game with `frontline://open`: any
  link the game doesn't know starts it (or brings a running copy to the front) and does nothing else, so older
  versions open too. The browser can't tell the page whether anything took the link, so the page watches for
  losing focus to the browser's prompt or the game's window, and otherwise explains how to set the game up the
  first time. An exported build registers the `frontline://` scheme when it starts (per user: HKCU on Windows, a
  hidden `.desktop` handler on Linux; a Mac app claims it in its Info.plist, which macOS reads when the app is first
  opened), so the browser starts the game with the link (on a Mac, as `--uri="frontline://..."`). It asks the
  system each time whether the links still open this copy (`reg export` of the command key, or `xdg-mime query
  default` and the `.desktop` entry's `Exec`) rather than trusting its own note of having claimed them
  (`user://links.cfg`): uninstalling another copy (the installer's uninstaller takes the links with it), a
  registry cleaner or another copy claiming them can take them away, and a game that went by its note never claimed
  them back. So the copy started last has the links. Asking runs another program, so it's done on a worker and the
  title doesn't wait. If the game is already running, the new copy hands the link to it over a
  localhost socket and quits. Only one copy can hold the socket, and one that finds it taken asks again every
  second: the copy an update replaces quits only after starting the new one, and a game that gave up on the socket
  would leave every later link to start a second game once the old copy had gone. A link is ignored in a battle or a lobby, so a stray click never pulls anyone out of a game, and a
  battle listed for another version of the game reads as not found.
- **Joining by address** (Direct connect) still works without the matchmaker: the host's IP on UDP port **7777**,
  forwarded or over a LAN/VPN (Tailscale, ZeroTier, Hamachi).
- **Accounts** are optional (Supabase, through the matchmaker). Signed in, your callsign is yours: no other account can register it, and
  battles you host are listed under it with a tick. The account card top right of the main menu signs you in or
  makes an account (the end-of-battle screen offers it too); the session is remembered in `user://account.cfg` (sealed with this computer's id; only the player's own game reads or writes it, never the solo battle's simulation process or a copy handing a link on, since a refresh token works once).
  - **The account page** opens from the insignia or the name on the account card: the rank, the way to the next and
    the career at a glance, the service record and Sign out, the callsign as a setting, and the insignia collection
    (pointing at one names it and says how it's unlocked). **Renaming** is deliberate: signed in, the menu's
    callsign field shows the account's name and can't be typed in (Change beside it opens the rename). Change
    replaces the setting with the rename: the name checked as it's typed, what stays (rank, XP, insignia, record)
    beside what changes (the name everyone sees, the public page's address, the old callsign freed for anyone),
    and a go-ahead naming the new callsign; the collection steps aside meanwhile. The website's profile asks to
    confirm with the same account. Both say what it does first: rank, XP, insignia and record stay with the account, the public
    page moves to the new name (old links stop working), and the old callsign is free for anyone to register.
  - **Players sign in with GitHub, on the website.** The game never asks for a password: Sign in opens the
    website with `?sign-in=<state>`, a random one-time value the game keeps (in `account.cfg` too, so it survives
    the game closing, for half an hour). The site sends the player to GitHub (OAuth with PKCE, through the
    matchmaker and Supabase); the first time makes the account, its callsign taken from the GitHub username
    (made to fit, and numbered if it's taken). Back on the site, it hands the game a session of its own in
    `frontline://sign-in/<state>/<refresh token>`. If the website is already signed in, it automatically
    authorizes a separate game session and returns to the game without asking for GitHub again.
    The game takes only the state it made, so no other page can
    sign it in to someone else's account, and spends the token at once. The game's session and the site's are
    separate (a refresh token works once, so the two can't share one), and signing out ends only that one.
    Both ends say what's happening, since the work is in the browser: the game's panel lists the steps (sign in
    on the website, let the browser open Frontline, the game signs in), lights up the one it's on and keeps a
    "Waiting for the website" line moving, then "Signing in..." when the link arrives; the site's dialog shows the
    two steps, and after handing over the link watches whether the browser took it (the page loses focus to its
    prompt or the game) and, if nothing did, says what to do.
  - **Email and password are for testing**: the game shows its own form when it runs from source or against a
    matchmaker the website doesn't know, and the website shows one on its dev server or when built against
    another matchmaker. The live site and the players' game only offer GitHub.
- **Service record.** Signed in, every battle you fight (as a commander, not watching) goes on your record when it
  ends: what kind of battle, your side, the result and length, your rating, score, kills and losses, and the
  after-action report itself, trimmed (every commander, both sides, the units that did most, the timeline). The
  menu's **Service Record** shows your career (battles, wins, kills, K/D, average rating, time in battle) and every
  battle newest first; open one for its after-action report. A battle fought signed out or offline waits in
  `user://pending_battles.json` (the last ten) and goes up at the next sign-in. A record is stamped with when it
  arrives, and a day holds 200.
- **Public profiles and leaderboards** (the website, `matchmaker/src/players.js`). Every player has a page on the
  website, `/player/<callsign>`: their rank, XP and record, their place on the all-time board, and (unless they
  keep them to themselves) their career and every battle on their service record, each with its after-action
  report, every commander rated as the game's stats screen rates them. The figures in a battle are that player's
  own game's word, and the page says so; they're never ranked. The **leaderboards** rank XP, which only the
  accounts database writes, timed on its own clock: all time, this month and this week (what was earned since the
  first, or since Monday, UTC), with a signed-in player's own row marked or added at the foot. A player can find
  any other by callsign.
  - **Your picture** on the website is your insignia, or the picture on your GitHub account (copied from GitHub at
    each sign-in; only GitHub's own image host is taken). No uploads, so nothing to moderate.
  - **Keeping your battles to yourself** (your profile, "Show my battles") takes your battles and career off your
    page; your rank, XP and record stay public, and the game still shows you your service record.
  - **A battle counts on the record** (battles fought, won) only if it earned XP: two minutes or more on the
    database's clock. Before, a "win" reported a moment after starting counted as a battle won.
  - **Moderation**: a player marked `hidden` in the database is on no board and has no page
    (`matchmaker/README.md`).
- **Ranks and insignia** (`ui/kit/insignia.gd`, `ui/kit/insignia_art.gd`, `matchmaker/src/ranks.js`). Signed in, every
  battle you fight earns XP, and you climb 50 ranks from Recruit to General of the Army (Private I-V, Corporal,
  Sergeant, Staff Sergeant, Master Sergeant, Lieutenant, Captain, Major and Colonel I-V, then the five grades of
  general). Each rank takes 20 XP more than the last: 150 for the first, 32,000 in all.
  - **XP.** A point for every six seconds of battle, up to 45 minutes; a win is worth half as much again, leaving
    before the end half as much. A battle under two minutes earns nothing. Watching a battle (or a test
    scenario) doesn't count. There's no game server to referee (players host), so each game reports its own
    battle, but the matchmaker times it on its own clock, from the battle getting under way to its end: a
    modified game can't claim more time than really passed. Time isn't play, so a player earns at most 4,500 XP in
    any 24 hours (five hours of straight victories): a script that opens and closes battles all day earns no more
    than the keenest player. Players can't write their XP to the database
    directly; it changes only through functions that act on the caller's own row (`supabase/migrations/`).
  - **Insignia.** 160 of them, all drawn as SVG by the game from short descriptions: ten starter patches every
    account has (the branches: infantry, armour, artillery...), a patch for each rank (subdued training patches
    at the bottom, lettered company patches, tabbed patches, special forces arrowheads, then bullion and the
    generals' stars at the top), and 100 shown but locked for now: medals, badges and ribbon racks, and company
    and squadron patches in the style of the Vietnam war and of the battlefield's own units. They're original
    designs in the style of real ones, not copies.
  - **Where you see them.** Your insignia sits on the account card at the top right of the main menu, with your
    rank and how far through it you are; click it for the collection, where the unlocked can be worn and the
    locked say what unlocks them. The after-action report's header says what the battle earned, and a promotion
    shows the new patch. In the lobby each signed-in player's insignia is beside their name, and on the website beside the host of a listed battle. The
    website has the same collection, and picking one there is picking it in the game: it's kept on the account.
- **Error reports.** When something goes wrong in a release build (an engine error, a shader the graphics driver
  rejects, a crash), the game tells the matchmaker what failed and where in its code, with the GDScript calls that
  led there, so the developers hear about it without anyone writing in (`autoload/errors.gd`). A crash is sent by the
  next launch, from the log the engine left. A report carries the game's version, the operating system, the graphics
  card and driver, and whether it happened in the menus or a battle; paths on the player's machine, addresses and
  emails are taken out, and nothing says who sent it. Settings > Interface > Send error reports switches it off.
- **Co-op:** everyone on the battle's side, and the AI takes the other. **Versus:** players pick sides ("The AI
  takes a side nobody plays" fills an empty one). "AI commands alongside players" gives either an AI teammate.
- If a player leaves, a teammate inherits their squads, or the AI takes over if nobody is left on that side.
- **Rejoining** (`net.gd`, `World._on_player_rejoined`): a player who drops out (a lost connection, a crash, Leave
  Battle) can come back for the rest of the battle, even one closed to drop-ins, full or behind a password (they were
  let in before, so it isn't asked again). Each copy of the game makes itself a
  random token and registers with it; the host keeps a departed player's place by token (side, colour) and the
  squads and vehicles they commanded, and hands back whatever is still fighting from whoever held it. Units they had
  queued that came out while they were away go to the stand-in and back to them too. An AI that only stood in for a
  side left without commanders steps down and hands over everything it held; an AI ally the lobby asked for stays.
  In a mission they get their share back (or, if it's all gone, a share like a newcomer). Their after-action record
  (`BattleStats.rejoined`) carries on under their new peer id, and a player back after the end gets the report and
  the end screen. The host never passes the token on, so nobody else can claim a player's place.
  - **The client remembers the battle** in `user://rejoin.cfg` (address and port, the matchmaker listing, the host's
    name, the token), kept fresh while playing, so after a lost connection or a restart the main menu shows a
    "Battle in progress" card with **Rejoin** (and Forget) for two hours. Rejoin goes through the matchmaker again if
    the battle was listed (its router may need punching afresh), else, or if it's gone from the list, to the address
    it had. The record is dropped when the battle is decided, when nobody answers, or when the host is back in a lobby.
  - **A crash**: the host can't tell a dead link from a quiet one for 45-90 s (the long ENet timeouts), so when the
    same token connects again it lets the old link go at once and the new one takes the place.
- **Co-commanders** (`co_command.gd`, `ui/hud/hud_coop.gd`, `ui/hud/hud_coop_roster.gd`): you see what the other
  commanders on your side are doing, as they do it, the way officers in one command post see each other's
  map markings and hear what each is calling for.
  - **Colours.** Each player is given a colour in the lobby (the swatch by their name), kept all battle and
    clear of the two sides' blue and red, so "I'm the pink one" works over voice.
  - **Presence.** Ten times a second while anything changes (once a second when nothing does) each game tells
    the host where its camera is looking, where the cursor is, what's selected and what's being lined up; the
    host passes it on to that side only, and to observers (never the enemy: where you're looking gives your
    plan away). About 110 bytes a packet; it only ever drives drawing, never the simulation.
  - **On the battlefield**, in the commander's colour: a viewfinder on the ground at the middle of their
    screen, turned the way they face and sized to their zoom, with "ROOK'S VIEW" under it (the tactical map
    adds the whole patch of ground their screen takes in); their cursor, an arrow pointer with a name tag
    that says what they're doing ("Laying a trench line", "Aiming 155 mm Artillery", "Ordering an attack");
    a dashed ring round each squad or vehicle they have selected; and whatever they're about to commit:
    the building's ghost or the line being dragged out (with a tick per length), the fire mission's beaten
    zone with a hazard sign on it, the order being dragged out with a line from their units to it. A
    commander looking somewhere off your screen waits at its edge with how far away it is: click the marker
    to look there. Their units carry their initials on the unit symbols, a fresh order under a symbol says
    who sent it, and the order's link from HQ is in their colour.
  - **Command Net** (top right, under a mission's objectives): one row per commander with their colour and
    initials, what they command, and what they're doing this moment, in order: lining something up; the
    order they've just given ("Ordered Golf 1: ASSAULT D4"); what they've just committed ("Called in 155 mm
    Artillery Â· E5"); who they have selected; idle; or which square they're watching. A row flashes when its
    commander pings. Its buttons look at their view, or watch it live: your camera keeps to their view
    until you pan, turn or zoom, with their colour round the screen and a caption saying whose view it is.
  - **Who spent the supply.** The host tells the side when a commander puts down a building, lays a line,
    calls in fire support, sets a squad training or starts research. Fire support and research show as a
    notification, the rest go to the message log (L).
  - **Pings.** Alt+click marks what's under the cursor (an enemy in sight: "Enemy spotted: BTR-80", stuck
    to him while he can be seen; one of ours: "Watch this: Bravo 2"; the ground: "Look here"). Holding Alt
    and the left button opens a wheel: attack here, on my way (drawn as a line from their units), need
    support, danger, defend here, look here. A ping is a pin with its sign, rings spreading over the ground,
    who sent it and how far it is; off the screen it waits at the edge; it pulses on the minimap, chimes
    (a sharper chime for danger, enemies and calls for help) and goes in the message log. Space jumps to
    the newest. The host lets each commander send a few a second at most.
  - **Sketches.** Alt+right-drag (on the battlefield or the minimap) draws a line for the side, a route or
    an axis of advance; it draws itself in on their screens with an arrowhead and the drawer's initials,
    and fades after 14 seconds, like a grease-pencil line wiped off the map case.
  - Settings > Interface > "Co-commanders' views and cursors" turns the presence drawing off (pings,
    sketches and the Command Net stay).
- **Drop-in:** friends can join a battle that's already running (lobby option, on by default). They join the
  side with human players (the smaller side in PvP), get the current world, and receive a rifle squad and engineers at their FOB.
- **Joining** (`World._client_ready`, "joining" in `world.gd`): a client's world starts empty and the host sends it
  the battle as it stands in a few compressed messages (a few hundred kB for a whole town): the ground first (the
  water's shapes, the roads, the set dressing and the host's own ground kinds, so paving and bridge decks are road
  on every peer), then every entity it may know of, a structure only with what differs from a new one. The client
  lays the ground out on a worker thread while the rest arrives, then builds the entities and works out the cover
  map a slice of each frame at a time, answering the connection every frame. The loading screen stays up, saying
  how far it has got, until all of it is built, so play starts on the whole battlefield with no backlog.
- **Fog of war is enforced by the host.** A client is only told about enemy units and buildings its side has spotted,
  gets a "hidden" marker instead of positions once they're out of sight, and never receives enemy supply, production
  or team stats. Enemy HQs and starting FOBs are revealed to everyone, like start locations in most RTS games. Each
  player's game draws the fog from its own side's units (which it always knows), so nothing extra crosses the wire
  but the strips a recon flight has just photographed.

## In a browser

Every release also comes as a browser build (WebAssembly and WebGL 2), the same game with nothing to install. It
plays alone: **Play vs AI**, **Missions** and **Watch AI Battle**, the Field Manual and Settings, and signing in for
a service record. Multiplayer needs the desktop game, since a browser can't make the direct connections a battle
between players runs over; the menu links to the downloads instead. It looks a little different (no screen-space
lighting, volumetric fog or particle trails, which the browser's renderer doesn't have: the mist and the weather's
smoke and dust thicken the plain fog where you look instead, and the water's caustics are a single web) and, with no threads to
spread the work over, the map takes about 30 seconds to lay out, a stage at a time behind the loading screen. The
simulation runs about as fast as on the desktop. The first battle also waits while the browser compiles the game's
shaders (it keeps them, so only the first time); to keep that short, surface lighting is worked out per vertex and emitter particles run on the processor. Animated blast clouds and
batched debris still run in shaders; explosions, muzzle flashes and fires don't cast light.

## God mode

The console's `god` command opens an editor over any battle (solo or multiplayer, not a replay) (`scripts/game/player/god_mode.gd`, its
panel `scripts/ui/hud/god_panel.gd`): pick a side, then a soldier, a squad, a vehicle or a building from the tables (the
list grouped by production page, bases before defences), and each click puts one down where the cursor points, facing the way R (or Shift + the wheel) has turned it. A right click, or
Delete, takes the soldier or vehicle under the cursor off the field (a vehicle with whoever rides in it; never one
a player is driving, nor a player's own body). The panel's Pause holds the battle as the pause key does (alone
only: a battle with others in it never stops for one player).

- **The host does it.** The editor only sends orders (`god`, `god_place`, `god_remove`), which the host carries
  out like any other (`GodMode.execute`, from `World.execute_cmd`), so a solo battle's private simulation, its
  recording and everything after stay deterministic. The host takes them from any player, never from an AI
  commander or in a replay; in multiplayer everyone hears when one turns god mode on, ends the battle or hands
  out supply (`GodMode._announce`). Open to every player for now; who may use them is to be narrowed later.
- **Whose units:** the player's own side's go to him; the other side's to that side's AI commander. A man put down
  on his own gets a squad of his own to think with; a vehicle that carries troops comes with them aboard; a boat
  only goes on water.
- **The weather is the battle's.** The time of day and weather (`World.mood`, one of the twelve moods) is picked on
  the host as the battle starts (the host's or the mission's choice, or random from the seed) and is the same for
  everyone; there is no per-player setting. God mode's Weather list, or the console's `weather NAME`, sends a
  `god_weather` order: the host changes it (`World.set_mood`), night's short sight and rain's damp fires follow from
  that tick, every player's light turns with it (`_rpc_mood`; a late joiner is told on joining), and the recording
  keeps it so a replay changes at the same moment. Photo mode can still try another light for a shot and gives the
  battle's back as it closes.
- **Buildings go up finished** (`GodMode._build`: spawned, then completed as when its engineers finish), with no FOB,
  supply or road rule (`World.placement_error(..., anywhere)`); the ground, the water and what stands there still
  count, and the editor works the same check out on the player's machine to darken the footprint and say why.
  Walls, wire, sandbags and trenches (`PlayerInput.LINE_KINDS`) are held and dragged out into a line laid out as
  the build menu lays one (`PlayerInput.line_layout`), sent as one `god_line` order; each piece that fits goes
  down finished.
- **What a click will put down** shows at the cursor: the pick's own model (`GodMode.preview_model`: the man, the
  squad in the rows `_men` puts it down in, the vehicle, the finished building), see-through in the side's colour
  and dark where a building can't go, and a card beside it (`GodPanel.follow`) with the model turning on a small
  stage of its own and the Field Manual's figures for
  it (`FieldManual.build_entries`, cut down) and its heading, or how many pieces of a line fit.
- **Research** (`research STEP | all [side]`, and the panel's Research all): a step and every step it needs, done
  at once through `Rules.apply_upgrade`, as the Research Post does it.
- **Win, lose, supply.** The console's `win` and `lose` end the battle there and then for the player's side (a
  mission through its own end, accomplished or failed), and `supply [AMOUNT]` shares supply out among his FOBs
  that stand (1000 unless told). They are orders too (`god_end`, `god_supply`), under the same rule.
- **No fog of war** while it's on: the host sends that player everything (`World.god_peers`), so a squad put down
  behind the enemy's lines doesn't vanish from view, and a held battle sends what changed at once.
- **The fog of war on its own.** The console's `fog off` lifts it without opening the editor, and `fog on` brings it
  back (`fog` alone switches). It's an order (`god_fog`) under the same rule: the host sends that player everything
  (`World.fogless_peers`) and his own view stops hiding and shading what his side can't see (`World.view_team` -1).
  Nobody's men see or shoot any further for it, and other players keep their own fog of war but are told.

## The console: finding out why it's slow

The key under Esc (**`** or **~**, rebindable in Settings > Controls) drops a console down from the top of the
screen, in a battle or in the menus. Its commands are mostly about one question: why is the game slow? Tab
inserts a command or its argument from a scrollable dropdown. With an empty prompt, the dropdown lists every
command and its description; typing ranks prefixes, partial spellings and small typos. Up/Down chooses a
suggestion, Tab or a click inserts it, and Enter inserts an explicitly chosen suggestion without running it.
Otherwise Enter runs the prompt as typed. Ctrl+Up/Down browses command history; Esc dismisses the dropdown,
then closes the console. Completion works at the caret and preserves arguments after it. `help` lists everything.

Select output with the mouse, double-click words, or focus it and use Ctrl+A; Ctrl+C copies the selection
without colour markup. Both output and prompt have right-click menus. Ctrl+V (or Ctrl+Shift+V) pastes into
the prompt for editing; Enter is still required to run it. The prompt supports selection, cut, undo/redo,
and word/caret movement. Ctrl+Shift+C copies selected output, or all output when nothing is selected.
The toolbar also has **Copy all** and **Save text** (`save`), which writes a timestamped text file in the
game's user-data directory and prints its full path.

Ctrl+F searches scrollback, ignoring case; Enter/Shift+Enter jumps to the next/previous match with wraparound.
Esc dismisses search first. PgUp/PgDn scroll, Ctrl+Home/End jump to the oldest/latest output, and **Latest**
returns to the live output. Ctrl+L clears output without losing command history. Ctrl+C with no selection
clears the prompt and stops an active benchmark, restoring its settings. Ctrl+plus/minus changes text size,
Ctrl+0 resets it. Scrollback is bounded to 600 paragraphs and command history to 60 entries.

- **`why`** reads the last five seconds and says what's holding the frame rate back: the screen's refresh or the
  frame limit (not a problem), the graphics card (with the resolution it's drawing at), or the processor, and then
  which part of it: the battle's game logic (its biggest systems, and whether the simulation keeps up with the
  clock), the view's scripts, the renderer's draw calls. It adds the stutters of the last minute and what they
  were, a flood of engine errors, an integrated graphics chip, a slow connection to the host.
- **`bench`** (about a minute, or `bench quick`) turns each graphics setting down in turn, times the frames, and
  lists what each saves, the most first. Vsync and the frame limit are off while it runs so a saving shows; your
  own settings are measured again every few steps, so a battle that changes as it runs doesn't skew the answer,
  and the middle frame of each measure is taken, so the stutter of a setting rebuilding (water, grass) doesn't
  count against it. It also tries the battle paused (how much of each frame is the battle itself) and the
  interface hidden, and puts everything back at the end. Dynamic resolution is held off while it runs.
- **Graphics picked for the computer** (GraphicsTuner): a first launch starts on the preset its hardware suggests
  rather than everyone on High: a separate graphics card on High, a chip built into the processor (an Apple M1 or
  M2, Intel's, AMD's) on Medium, or on Low when it also has a dense screen to fill (a Retina Mac draws four or five
  million pixels a frame), an Apple Pro chip on Medium and a Max or Ultra on High, the software renderer on Low.
  Then the first battles check it: once a battle has run twelve seconds, the frames are timed (480 of them, or 15
  seconds' worth), and if the drawing side (the graphics card's own time, or the renderer's and the view scripts'
  CPU time) can't hold 45 FPS, the preset steps down one and the battle says so; it times again until the frame rate
  holds or it reaches Low. A guess with room to spare (the card and the CPU's drawing each under 7.5 ms) steps up
  once, never past High, and never after a step down. If it's the battle's simulation holding the frame up, fewer
  pixels wouldn't help, so the graphics are left as they are and the battle says that instead. A setup from before
  this may only be lowered, a custom one isn't touched, and choosing a preset or a graphics setting yourself turns
  it off. **Detect**, beside the presets in Settings, starts it again from the guess.
  With the check off or done it still watches: if a battle's drawing falls under 30 FPS (lower than the check's 45,
  since the player chose), a card under the log offers **Optimize** once that battle: a step down, then the check
  again from there, downward only. A custom setup goes to Medium (Low where Low is the guess). **Not now** leaves
  the settings alone for the rest of the battle; nothing changes until the player says.
- **Dynamic resolution** (Settings > Graphics, on in the Low preset): while the graphics card's own time for a frame
  passes 85% of what the frame rate allows (60 FPS, or the frame limit), the 3D scene is drawn at a lower render
  scale, 5% every half second down to 50%, and upscaled as Render scale is; under 60% it climbs back to Render scale.
  Only the card's time counts, so a frame held up by the processor never softens the picture.
- **`graph`** pins a panel of every frame of the last ten seconds, each a column stacked by what its time went on
  (game logic, view scripts, the renderer, the rest), the GPU's time as a line over it, and each stutter marked.
- **`hitches`** lists the latest stutters (frames far longer than those round them, or over a threshold you give)
  with what each was: the game logic catching up several ticks at once, a script, shaders compiling, engine errors.
- **`top`** the costliest systems, game logic per tick and view scripts per frame, on average and at their worst;
  **`render`** draw calls for the scene, the shadows and the interface; **`sys`** the computer (graphics card and
  driver, processor, memory, screen, renderer); **`net`** the round trip and packet loss; **`errors`** what the
  engine has logged.
- **`perf 0-3`** and **`fps`** set the performance overlay (F3 cycles it); **`set`**, **`settings`** and
  **`preset`** change settings as the Settings screen would (`set shadows off`, `set scale 77%`); **`pause`**
  pauses a battle you play alone; **`draw overdraw`** and its kin show the scene's debug views.
- **`report`** writes all of it (and the last bench) to `perf_report.txt` in the game's user folder and copies it
  to the clipboard, to send to whoever is helping.

Every frame is measured (`scripts/ui/debug/perf_probe.gd`) for the overlay and the console: how long it took, the game
logic and view scripts run in it, the renderer's CPU and GPU time, shader compilations and engine errors, kept
frame by frame for ten seconds. Each system's own frame-by-frame cost (its worst frame, which system a stutter was
in) starts being kept when the console first opens, since it costs a little every frame.

## Missions

Short operations, about five minutes each, played alone or in co-op (**Missions** on the main menu; **Host Co-op**
sets one up as a listed battle, and friends join it from the server browser). Each is built around something the game does well:

| Mission | Side | What it shows off |
|---|---|---|
| **First Command** | Coalition | The tutorial, offered on a first launch (and never to a player who already has settings). Nine steps on a small map of its own: look, select, move to cover, win a firefight, attack-move a flank, call artillery, take a village, train a squad, hold. Each step waits for the player and shows one prompt with his own key bindings, pointing at the button, squad or ground it means; a step is also done once what it was for has happened anyway. His men can't be killed until the last fight, which they enter patched up, and the mission can't be failed. Single player only, about ten minutes. |
| **Bridgehead** | Coalition | Clear the village, seize the bridge, then use a twenty-second regroup window to cover the crossing and ford. Armour and mortar warnings give time to react; neutralising the optional observer team stops further mortar salvos. Hold until Lancer's relief tanks reach the cleared bridgehead. Two 155 mm missions on call, three minutes apart. |
| **Beachhead** | Coalition | Land under Neptune's guns, destroy the AA trucks to unlock helicopters and an A-10 strike, then capture the harbour. The ninety-second defence starts on capture, with two inland counterattack waves and radio warnings; victory also requires a clear quay, with a CLEAR AREA prompt if enemies remain after the timer. Reserves exist from the start and can be weakened before their advance. Keep Neptune afloat as an optional objective. Co-op allocates whole boatloads to commanders, keeping each landing party with its transport. |
| **Sky Hook** | Coalition | Race the eighty-second vanguard countdown to sling the Nyx to Kilo. Delivery and destroying the technical and both BTRs are required; radio prompts infantry spotting and a clear firing position if the fight drags on. The grounded Nyx counts on elevated terrain too. Keep the Mohawk flying as an optional objective. |
| **Ambush Alley** | Rebels | Set up above the lane and destroy at least three convoy vehicles. First damage starts a visible forty-five-second QRF clock; further hits do not reset it. Its Hunter enters on the village road, then advances toward the ambush. Destroying the fourth convoy vehicle is optional; three unlock extraction. Extract sixty percent of surviving fighters before the escape deadline. |
| **Kingpin** | Coalition | Clear the checkpoint, raid Kassem's house, and pursue him using sighted last-known-position updates. Searching his reported position prompts a street search if he has left, without revealing hidden targets. Extract three quarters of survivors, with ninety- and thirty-second warnings. Keep a Hunter intact as an optional objective. |

| **Holdout** | Either | The wave defence, about forty minutes (and **Holdout: Endless**, with no last wave), played as the Coalition or the Rebels at one of five levels. See below. |
| **Trench Assault** | Either | The drop-in battle, about twelve minutes: five dug-in positions taken one at a time, one side attacking and the other defending. See below. |

### Trench Assault, the drop-in battle

A belt of steppe dug in five positions deep, after the lines in eastern Ukraine: zigzag trenches with firing bays and
communication trenches, log dugouts, gun nests, wire, dragon's teeth, a shattered windbreak, a ruined farm and some six
hundred old shell holes. The trenches, guns and garrisons are there from the first second and both sides fight by
themselves; the player joins in.

- **One position at a time** (`TrenchAssault`): Windbreak, First Trench, Ruined Farm, Main Line, Command Post, A to E on
  the plate at the top of the screen. More attackers than defenders on the position takes it (faster with more of them,
  slower while it's contested); left alone it slips back to the defenders. When it falls its trenches and guns change
  hands, the defenders drop back to the next, and nothing behind the front can be retaken.
- **Winning:** the attackers win by taking the command post. Every man they lose comes off their reinforcements, each
  position taken gives some back, and the defenders win when they're gone.
- **Attacks come in pushes:** artillery on the position, a smoke screen across the open ground, then every squad near
  the front goes over the top at a run.
- **Drop in** (the button over the map, or on foot): a soldier of the player's own in the friendly trench nearest the
  fight. Killed, he can drop in again after eight seconds, as often as he likes.
- **Supply over time:** each side earns supply steadily, plus a little for each enemy and more for each position. It
  buys special units: machine-gun, anti-tank and sniper teams, mortars, smoke, attack drones, armoured cars, carriers
  and a tank, from the tiles along the bottom of the map, or on foot with X and a number. Each has a wait before it can
  be called again. The enemy spends its own the same way.
- **Either side**, picked in the Missions panel (`trench_assault`, `trench_defend`), alone or with friends on the same
  side in co-op.

The code: `scripts/game/missions/trench_map.gd` (the ground), `scripts/game/missions/trench_assault.gd` (the rules and
both sides' orders), `scripts/ui/hud/hud_trench.gd`. `FL_DEBUG_TRENCH=1` prints the state of the fight every 20 s.

### Famous battles

A campaign of real battles of the last decades, one mission each, under their own heading on the Missions panel in the
order they were fought (`MissionList.battles()`: any entry with a `battle` date). Each has its own hand-laid ground,
follows what happened in the order it happened, fields the vehicles of its day, and ends by saying how the real one
went. The voices on the radio are posts ("Troop command", "Gunner"), never the people who were there.

| Battle | Where and when | How it plays |
|---|---|---|
| **73 Easting** | Southern Iraq, 26 February 1991 | A cavalry troop, nine M1A1s and twelve M3A2 Bradleys, in a sandstorm, beside an oil field whose blown wells burn all round the horizon, each its own way: roaring jets, rolling plumes, split wellheads, burning lakes and dying ones (`OilFires.KINDS`). The outpost's crew gives up when the scouts reach it; the village opens up with 23 mm guns; then the tanks take the lead over a rise that hides eight dug-in T-72s until its crest. The Abrams sees and hits about twice as far as a T-72 does. The first volley is a film: from above the troop, then behind two tank rounds and a missile from the gun to what they hit (`RoundRide`), then back over the burning line. From the moment the first line falls the reserve's laager is waking up: reach it within about two minutes and its eight tanks are caught cold (an optional objective), stop to tidy up and they come over the next rise line abreast. Then hold 73 Easting against the counterattack, with artillery on call. Optional: lose no vehicle. |

A battle's entry can also set the country it lies in (`biome`; other missions stay in the valley) and `armour` (a force
of vehicles with nobody on foot: it's beaten when the last of them is gone, and the enemy's damaged tanks fight on
where they are dug in instead of driving back for repairs). Vehicles marked `campaign` in the roster (M1A1, M3A2,
T-72M1, BMP-1, towed ZU-23) appear only here: no factory builds them and no AI asks for them.

A battle is directed as well as fought. **Scenes** (`MissionScript.scene`, shown by `player/mission_scene.gd`): 73
Easting opens on a short film of the troop coming out of the storm, catches the first volley over the crest, and ends
looking back over the burning field, each under black bars with the place typed on and the radio as subtitles. The
battle carries on under them, Space, Enter, Escape or a click skips one, and a player already in a vehicle isn't shown
them. The opening puts the player **at the controls of the lead tank**, with the objective and the radio on the
screen; the rest of the troop keeps its places round whatever he drives, and climbing out (M) gives the usual view from
above. **Its own light** (`MissionScript.turn_light`): the sun goes down while the second line burns, so the last stand
is fought by firelight and star shells. Lorries carrying shells blow up with their load, the reserve's
ammunition dump goes up in a chain, the Guard's mortars and rockets fall round the troop, and the army's guns and
rockets close the battle.

The code: `scripts/game/missions/easting_map.gd` (the ground), `easting_mission.gd` (the battle and its autopilot),
`scripts/game/vehicles/models/vm_gulf.gd` (the vehicles).

**Sandstorm** is a weather of its own, for any battle: a low sun burning through blown sand, the storm glowing on its
side and dull on the other, the distance closing in a few hundred metres past the camera, grains and low sheets of dust
streaming downwind (`weather/blowing_sand.gd`), and a trailing plume behind every vehicle. It changes only the look. A
burning well's smoke is one ribbon along the way the wind takes it, its billows drawn in its shader (`oil_smoke.gdshader`).

**Smoke off fires**, in every battle, with effects on High and up: whatever burns where it stands (a wreck, a house, a
tree) and the ground a fuel blast went up on send up one body of smoke (`fx/smoke_column.gd`), marched through from the
eye in `shaders/vfx/smoke_column.gdshader`: it climbs, broadens, leans over with the wind, shades itself and glows over
its flames, and leaves the ground whole once its fire is out. Moving vehicles, grass fires, Low and the browser keep the
particles. `FL_NO_SMOKE_COLUMNS=1` shows the particles everywhere, for comparing the two.

### Holdout, the wave defence

A valley of its own (the small hand-laid arena): FOB Bastion, the HQ, at the south end with a Barracks beside it,
three lanes running north from it, and on each lane an outpost (a small FOB with a manned gun nest, earth baskets,
sandbags and a lookout tower). The Rebels come down the lanes in waves: one lane on the first, two on the second,
all three after. Each wave is bought from points that grow faster than the wave count (fighter cells, PKM and RPG
teams, then diggers, mortars, FPV teams, technicals, BTRs with their sections, AA technicals and, from wave 8, old
tanks), and comes on group by group. They march the lane, assault its outpost, and only go on to the HQ once the
outpost is theirs (vehicles once nothing of ours is left at it). A wave is held when nothing is left of it but two or
fewer stragglers or men running for home; after five minutes the next comes anyway.

- **Bosses:** every third wave is led by a named vehicle with far more hit points and an escort (Hammer the gun
  truck, the Ox, Grinder the command BTR with paratroopers behind it, the Iron Column's two tanks); a destroy
  objective tracks it, and killing it pays 150 supply. The endless run goes round them again, tougher each time.
- **Battlefield events** from wave 2: mortars or a rocket barrage on an outpost, a smoke screen with a cell coming
  through it, an FPV drone swarm, a flanking party between the lanes, a strafing run, paratroopers behind the outposts.
- **Supply** is all at the HQ: 700 to start, wave pay (120 + 15 a wave, +40 for each outpost still held), 2 for each
  enemy taken down, and a drop each wave (an ammo cache under smoke behind the outposts; the first of ours to reach it
  brings in its supply, and it stays as a cache). It pays for squads, building and support, as in a battle; outposts
  being FOBs, you can build round them too.
- **Outposts** gun their lane, heal men nearby out of a fight, raise the unit cap and pay at every wave's end. One
  is lost when it's captured like any FOB, and can be taken back. The HQ is a last stand (four times slower to
  capture); losing it, to capture or to being shelled flat, ends the run (a wreck can still be repaired). The force being wiped out doesn't: the Barracks can still train.
- **Offers:** before the first wave and after each one, three to pick from (one each of men, kit and fire support
  where it can): squads or vehicles at the HQ, research upgrades or standing improvements (more wave pay, kill
  bounty, faster healing, a second drop, a factory), or a support kind on call from then on. Any player on the side
  may pick; if nobody does, the first is taken when the wave comes. **Next wave now** cuts the break short.
- **HUD:** the wave, the hostiles left (or the break's countdown) and the waves held as a bar, top centre, on a soft
  shade, with the level beside it; in a break the intel on the next wave (its lanes, groups on foot, vehicles and who
  leads it: it's planned when the break begins); while a boss is out its name over a health bar; the offers as cards
  under it. A wave coming on winds up a siren and puts its title over the screen with its lanes and leader; a wave
  broken gets a smaller card. Off-screen objective markers keep clear of the strip. Objectives list the HQ, the
  outposts (lettered W, C, E), the wave, any boss and any drop.
- **Either side:** the menu's Holdout briefing picks the side (it starts `holdout_r` / `holdout_r_endless`, hidden
  from the list). As the Rebels the HQ is the Redoubt (outposts Olive, Cistern and Saltpan, barricades for HESCO, PKM
  gunners), the force is two fighter cells, a PKM team, an RPG team and diggers, and the Coalition attacks: rifle
  squads, MG, AT, engineer and mortar teams, Humvees, IFVs with their teams and tanks; bosses Reaper (Humvee),
  Juggernaut (tank), Hydra (command IFV, with a Blackfish drop) and Steel Rain (two tanks); events are artillery, a
  Gryphon strike, a Greyhawk, a Buzzard strafe and a Blackfish drop. The Rebels' offers are their own (fighter cells,
  PKM and RPG teams, FPV teams, technicals, BTRs, old tanks, FPV warheads, a workshop, mortars, rockets, the
  Neophron, Shikra and Xi'an). The radio is Watchman's, not Overlord's.
- **Levels** (`HoldoutPerks.LEVELS`, setting `holdout_level`): Recruit, Regular, Veteran, Elite, Nightmare scale the
  wave points (x0.7 to x2.1), the starting supply (900 to 450), the wave pay (x1.2 to x0.7), the bosses' hit points
  (x0.8 to x1.8) and how soon the second event a wave comes. Each human player on the side past the first adds 40%
  to the waves (and room for more groups), 25% to a boss.
- **Perk trees** (`HoldoutPerks`, `scripts/ui/menu/holdout_perks.gd`, kept in `user://holdout.cfg`): a run earns command
  points for its side (5 a wave held, 10 a boss, 25 a win, times the level: x0.6 to x2.4), banked by each player's
  own game at the end (not for an autopilot run) and shown in the end report. In the menu's Perk trees panel they buy
  perks in three branches of four, in order: Logistics (+150 start supply, +20% wave pay, bigger drops and kill pay, a
  factory from the start), Fortification (wire and mines at the outposts, a heavy MG nest each, +50% HQ and outpost
  hit points, twice the healing) and Command (an extra squad, four offers, one redraw a break, the side's heavy fire
  support from the start). Each side has its own points and perks; a reset hands every point back. The host's perks
  go into the battle as the setting `holdout_perks`. `--holdout-level=N --holdout-perks=a,b` start a run so.
- **End:** the report adds the waves held, the bosses destroyed, the level and the points earned (and a new best);
  an endless run ends as "Run over", not failed.

The code: `scripts/game/missions/holdout.gd` (ground, waves, offers, autopilot), `scripts/ui/hud/hud_holdout.gd`,
`scripts/ui/menu/holdout_perks.gd` and `scripts/ui/menu/holdout_perk_panel.gd` (the menu's perk trees). `FL_DEBUG_HOLDOUT=1` prints the enemy still in the field every 20 s.

The mission report records optional objectives separately from required completion. Hover over the optional count to inspect each result.

- **Objectives** sit top right with the mission clock: each has a letter, and the same letter marks it on the
  ground (a ring round the area and a marker over it that waits at the screen edge when it's off screen) and on
  the minimap. A banner and a radio chime announce each one set, met or lost. Kinds: reach an area, clear it,
  hold it for a time, guard it, destroy targets, protect something, deliver a vehicle, extract, and timers.
- **The mission runs the enemy.** There's no AI commander: the mission places the enemy, sends in
  counterattacks and reinforcements, and calls their support; their own squad and crew drills do the rest.
- **The ground is the ordinary battlefield** on a fixed seed, and each mission places itself by the map's
  features (the lane bridges, the villages, the harbour, the main street), so it still works if map generation changes.
- **What's on call** is what the mission gives you, paid from a fixed stock of supply (no trucks, no reserves).
- **Co-op:** the force is shared out between the players in turn; a friend dropping in takes over half of
  whoever has the most. If everyone leaves, the mission's autopilot (the same one the automated tests use) keeps playing.
- The end screen says what happened and what it cost (time, objectives, men lost, enemy killed), with **Try Again**.

The code: `scripts/game/missions/mission_director.gd` (the machinery), `scripts/game/missions/*_mission.gd` (the content, one operation each),
`scripts/game/missions/mission_list.gd` (the catalogue), `scripts/ui/hud/hud_objectives.gd` (the panel). Adding a mission is a
catalogue entry in `MissionList.LIST`, a setup function and an autopilot function.

Ambush Alley autoplay can call its existing mortar support against spotted, stopped convoy vehicles before extracting; player resources and mission objectives are unchanged.

### The adviser (Play vs AI)

The **adviser** (Play vs AI, `scripts/game/missions/adviser.gd`) fills the objectives panel when there's no mission:
up to two suggestions in the same lettered style ("Take the village of X", the nearest towns nobody holds,
then the enemy's), ringed on the ground and marked on the minimap in the optional colour. Under them, now and
then, a quiet word: supply over 400 unspent for 90 s, squads of yours with no orders and nothing to shoot for
two minutes, a FOB taking damage (with the key that jumps there).
- It keeps out of the way: each word waits before it's said again (1 to 4 minutes) and is said at most three
  or four times a battle, it never says two at once, and the suggestions stop once you hold four towns.
- Under the towns, one build step at a time (`Adviser.STEPS`): a barracks, a squad trained from it, a factory, a
  research post. Each is met by the world (a built one of ours standing, one squad more of his own than he
  started with), shown ticked a moment, then the next; one met before it was ever shown is skipped.
- It runs in the player's own view from what that player is sent, and changes nothing in the battle.
- It's for new players: on by default, but off for anyone whose settings were saved before it existed. The
  panel's × closes it for the battle (`Adviser.dismiss`); with the pointer over the panel, **Don't show
  again** beside it switches the setting off. Only those two take the pointer: clicks anywhere else on the
  panel go through to the battle. **Settings > Interface > Adviser** turns it back on.

## The systems

**Soldier AI** (`scripts/game/soldiers/soldier.gd`, `soldier_brain.gd`, `bt.gd`, `combat.gd`)
- **Machine-gun sections** (`mg_section` / `r_mg_section`: gunner, assistant gunner, rifleman). The section's
  tripod GPMG (`gpmg` in `Defs.WEAPONS`: M240B / PKM) fires only once it's set up, `deploy` seconds after the gunner
  halts (`Soldier._gun_ready`, stat `mg_set_up`); before that only a man within 18 m gets a burst from the hip. Its
  rounds crack past wider than a rifle's (`supp_r` 5 m either side of the line, `Combat._suppress`), so long bursts
  pin a whole squad. There's no order for it: whatever the gun fires at gets suppressed, and once men go to
  ground it keeps sweeping a beaten zone round where they were last seen for 12 s (`Soldier.LK_SUPPRESS`,
  `Soldier._beaten_zone`). At a halt the gunner carries the gun up to 9 m off his place onto cover he can fire over
  (a low wall, sandbags, a trench parapet; `Combat.find_cover`, `MG_COVER_R`) and stays up on it while there's
  something to shoot. How hard a man is pinned depends on his cover (`Soldier.add_suppression`): by material
  (`Cover.SUPP`), nothing from a low wall the fire comes from well behind (`Soldier._flanked`), and a trench
  halves it unless the gun is enfilading the bay. Gunners see 85 m (their gun optics). Tripod guns don't hold fire in
  an ambush. The assistant gunner carries 400 rounds and passes two
  belts over whenever the gunner runs low (`SquadBrain._feed_gun`, stat `belts_fed`). In an AI attack a machine-gun
  section is always a base of fire (`AttackPlan`). Scenario: `mgsection`.
- **Sniper pairs** (`sniper_team` / `r_sniper_team`: sniper and spotter, in ghillies). The rifle (`sniper_rifle`: M2010 /
  SVD, `.300` cartridge) kills with one round out to 150 m; the sniper lays his sights on each new mark for `aim`
  seconds (0.6 of that with his spotter beside him calling it, `Soldier._sights_on`) and picks the men who matter
  (`Soldier._mark_worth`: snipers and spotters, gunners, rocket and missile men, leaders, medics; never vehicles).
  They see further (`sight` in `Defs.UNITS`: 125 / 140 m). Lying still and quiet a ghillie is made out at 0.42 of the
  usual range, 0.8 just after a shot (`Soldier.hide_k`, used by the soldiers' own scan, the perception search and
  the fog of war), and a shot gives the shooter away only to men within 28 m (`reveal`). A sniper fires from a
  defensive position even while his squad holds its fire for an ambush. The AI keeps up to two pairs and puts each
  in a hide on concealed high ground 105 m short of its objective (`CommanderAI._overwatch`). Scenario: `snipers`.
- **Priority decisions govern each man** (`soldier_brain.gd`): reflexes come first, most urgent first;
  then, if he's free, the fight. Direct checks avoid dispatching a tree of callbacks for every soldier.
  The action that won is kept on the soldier (`bt_path`) for debugging and the stats.
- **"Grenade!"** The first man to see it yells, and everyone near it picks one of, in order: *smother it* -
  when it's too late to throw and it's among men who can't get away (a wounded man being treated, a crowded
  bay), the man beside it may throw himself on it: it kills him and barely reaches anyone else; *throw it
  back* - two seconds or more on the fuse, within four metres, about one man in four has the nerve; *kick it
  away* - at his feet with a second to go, kicked off away from his mates and back towards the thrower; *get
  down behind the wall* if there's one between him and it; or *dive clear*. One man deals with a grenade;
  the others get out of the way.
- **Cooking grenades.** Against men in hard cover close by, a thrower often holds it a second or so after the
  spoon flies (you see him counting, grenade in hand) so it goes off as it lands - too late to throw back.
- **Clearing a house.** When a squad has seen an enemy inside a building, the man best placed stacks beside
  the doorway, back to the wall; pin out, he steps into the doorway and throws it in low under the lintel (or
  through a window), steps back against the wall for the bang, then goes in with a mate right behind him.
  If the door's shut he kicks it in first and only then pulls the pin. A new order waits until the grenade is in.
  A stretch of wall blown down to rubble is a way in as good as a door (a house with both doors blown out still
  gets cleared).
  Once he's had a look round he calls the room: "Clear!" if there's nobody left on his feet in there (one he can
  see outside, running off across the field, doesn't stop him; one in the next room makes it "Clear! Next room!").
- **Doors.** Most houses' front doors are shut (double doors with panels and handles). Shut, they hide the room
  - nobody sees or shoots through them - and keep a grenade out. A man who walks into one in a fight kicks it
  in (a boot by the lock, the doors slam back against the wall inside, and whoever's in there hears it); with
  no enemy about he just opens it. A blast next to it blows it in. Door state is replicated to every client.
- **Behind cover with nothing happening** a man is up over the top keeping watch, weapon on the wall - not
  curled up behind it. The first round that cracks past and he's down.
- **Fighting positions** (`scripts/game/ai/cover.gd`): every wall, sandbag line, car, crate stack, wreck, rubble
  heap, window sill, nest and trench generates anchors along its faces - where a man stands, which way he
  faces, how high the barrier is there and what it's made of. How he fights from it follows from the height:
  prone behind a low lip (under 0.6 m), kneeling behind sandbags, a car or a garden wall (to 1.1 m),
  standing behind a chest-high wall or on a trench's fire step (to 1.55 m), and round the ends of anything
  taller, leaning out. His weapon rests on the top; when he ducks his head really is below it. Formation
  slots, the move preview and each man's own choice of cover all use the same positions, so a squad told to
  hold by a wall lines it. Tall barriers also offer a second row 1.5 metres behind the first:
  overflow soldiers shelter there when the front row is occupied. Physical wall blocking still applies,
  but their effective cover rating is one tier lower (less shelter from near misses), and they
  cannot lean around an edge from that row. The wall itself retains its normal bullet resistance.
- **What it's made of matters.** Hedges, tents and single crates are *soft*: they hide you, but rounds go
  through (a burst into a hedge finds whoever is behind it). Cars, house walls and stacked crates are *medium*:
  they stop a rifle, not a machine gun. Stone, brick, concrete, sandbags, earth and wrecks are *hard*: only a
  heavy machine gun or cannon gets through, slowly. Trenches, bunkers and HESCO walls are *fortified*. The same
  classes decide how much of a blast gets round them and how much near misses rattle the man behind.
- **The fight at a wall.** Come up, take a moment to find the target, fire a few bursts, get back down -
  reload only while down, calling for cover so the next man comes up. A man who drew fire stays down longer
  and comes up somewhere else: one position along the wall (crawling below the top of a low one), or the
  other corner of a tall one. If nobody near him is firing he stays up a little longer. Pinned, a regular
  waits for the fire to slacken; a fighter may hold his rifle up over the wall and fire blind. A machine gun
  can still pin men behind sandbags - that's what it's for - but they recover there, and shooters aim at the
  middle of a man behind cover as often as at his head, so what the cover is made of decides what gets through.
- Near misses add suppression, which pins soldiers in place (no peeking, they go prone), ruins their
  accuracy and slows their fire: whoever suppresses the other side more fires more (fire superiority).
  Pinned flat in the open a man only lifts his head for the odd burst. Nearby explosions make them flinch.
- **Ballistics** (`Ballistics`). Every flat-firing gun fires a cartridge (its weapon row's `cart`): muzzle velocity,
  drag, sight zero, tracer burnout and reach, from the range tables. A round slows exponentially with distance,
  drops under gravity for its time of flight, and with the sights at their zero is a little high short of the zero
  and falls away past it. Past its full-power range (150 m for a 5.56 mm, 25 m for a 9 mm, 500 m for a .50) damage goes with the energy it
  still carries (never under a third). A soldier past
  100 m may misjudge the range and send rounds over or under a man (worse against a man lying down; a vehicle's
  ranged sights much less). A player's commander's shot is traced along the real curve out to the cartridge's
  reach, so he holds over to hit far out. Missed rounds fly on and drop; tracers fly at the round's slowing speed,
  bend along its arc past 150 m and go dark where their compound burns out. All of it is pure arithmetic on the
  weapon and the distance: no extra rays for the AI's shots, no random draws.
- Ammo runs out. When low they switch to single shots, then stop. They grab ammo off bodies they pass and run back to a FOB.
- Grenades get thrown at enemies hiding in cover (see "Grenade!" above for what the other side does about it).
- Explosions fling bodies. Some survivors get up dazed and stumble around. Soldiers vault low walls,
  slide into cover under fire, and fight hand to hand up close.
- FPV drones: soldiers hear them coming, shout, try to shoot them down, and dive at the last second.
- Downtime: after a quiet spell men get bored. They chat in pairs and rib each other (two-way banter, then a
  laugh), have a smoke, sit down, stretch, check their rifles or scan the horizon. Anything at all ends it.
- **Who each man is** (`scripts/game/soldiers/personality.gd`). Every man has a background (Coalition: farm boy, city
  kid, college grad, career soldier, tradesman, reservist; Rebels: shepherd, street kid, student, old fighter,
  shopkeeper, villager) that sets where four inclinations start: *nerve* (how fast fire pins him and he shakes
  it off, when he gives up alone), *drive* (popping up under fire, the breath he takes at a door, running out
  for a wounded man), *heart* (going for the wounded, smothering a grenade, how a friend's death and his first
  kill hit him) and *discipline* (fire control, how fast his squad rallies). His temper (steady, brave,
  reckless, cautious, nervous or cold) is read off those, never rolled, so what he says and does agree. A squad's
  morale drains slower when its men are steady and rallies sooner when they're drilled. A long fight wears
  on a man (*strain*, from wounds and friends killed beside him) and only quiet takes it off; meanwhile it
  eats into his nerve. What he says (being hit, pinned, stacking on a door, going in, calling a room clear, a
  mate down, his first kill) comes from the moment's usual lines and his own temper's and background's. In a
  quiet spell an undisciplined man may let a round go by accident (and hear about it from his sergeant), and a
  hunter (game only), a cold man (anything) or a reckless one may take a shot at an animal in front of him -
  the animals are each player's own, so it happens where one is there to be shot. The personality is one int
  per man from the battle's seed and his id (never the battle's random numbers), shown on your own men's
  detail panel; `FL_DEBUG_SAY=1` prints every line spoken with who said it.
- **Squad veterancy** (`scripts/game/soldiers/veterancy.gd`). A squad earns experience from what its men do (8 for an
  enemy put down, 30 for a vehicle knocked out) and 12 for every firefight it comes through, and ranks up at 60,
  160 and 320: Blooded, Veteran, Elite. Each rank: +5% accuracy, +4 suppression before a man is pinned, +3
  resting morale and 10% slower morale drain. The rank is the squad's, so replacements share it. Its side is
  told, the leader says a word, and gold chevrons show over the squad's symbol on the map (one a rank, for its own
  side's squads), on the squad's card (with a bar to the next rank) and in the order of battle. Nothing in it is
  random. The console's `vet RANK | mixed [side]` sets every squad of a side's rank (god mode's `god_vet` order).
- **What men go through together** (`soldier.gd`, `World.remember`). Men who talk in a quiet spell may become
  buddies (one each, in the same squad): a buddy goes for his wounded friend under heavier fire, follows him
  through a door, and if he's killed shouts his name, grieves harder and, in the first real quiet, walks over to
  kneel by him a moment. Each side keeps a short memory of the battle (first kills, men lost, rescues, a grenade
  smothered, a negligent discharge, a shot animal, a house cleared, a man who hardened or broke), and men bring
  it up in later chats, never about a man to his face. After each fight a man who came through whole gets a
  little steadier and more drilled; one who lost friends and is worn out loses nerve; his temper is read again,
  so a nervous kid can harden into a steady soldier over a battle and a steady one can break. A nervous man told
  to move out under heavy fire hesitates a beat ("Wait... okay. Going."). A medic with a heart, once it's quiet,
  patches up a wounded enemy nearby, who stops bleeding out and holds his fire. Feelings show as a small badge
  over a man's head for a few seconds (`World.emote`, `Fx.EMOTE`, drawn by `HudOverlay._moods`): a tear (grief),
  a start (fear), a chevron (resolve), a scribble (shaken), a heart (love, when a dog or cat takes to a man) and a
  cross (mercy).
- **Village dogs and cats** (`scripts/game/map/pet.gd`). Two to four round every village and town, nobody's side.
  They wander round home, run from shooting and from vehicles bearing down, and come and sit at the feet of a
  man resting nearby. A man with any heart (farm boys most of all) gives it something now and then; a player's
  own man crouched still beside one for two seconds does too. Three meals (four for a cat) from one man and it
  follows him about, runs from the fighting and comes back to him; if he's killed it lies down by him. A heart
  shows over both when it takes to him. Its choices come off its own random numbers and it takes eids from a
  range of its own (`Pet.EID0`), so the rest of the battle plays the same; `FL_NO_PETS=1` leaves them out.
  Drawn on the coyote's frame with a dog's or a tabby's coat (`beast.gdshaderinc` species 3 and 4).
- Animation: two-bone arm IK puts both hands on the weapon whatever it's doing: low ready, shouldered with a
  cheek weld and recoil, port arms at the sprint, the weapon at the ready at a jog, compressed ready when
  crouch-walking, kneeling and prone aim, stepping out and tilting round a corner to lean and fire, a magazine
  change from the chest pouch. The stride is driven by ground speed (the planted foot doesn't skate) and the
  knee folds as the leg swings through; walking bent at the waist, or a low rush for cover under fire. A man
  moving one way while he aims another turns his hips and legs towards where he's going and his shoulders
  back to the target. Kicking, lying on a grenade, cooking one (grenade in hand), breathing at rest, a
  knee-buckle before the fall, three ways to lie dead.
- Equipment (`soldier_gear.gd`): every soldier near the camera is dressed by side and job from one set of modelled
  heads, helmets, hats, vests, rigs, packs and pouches; what he wears changes only how he looks.
- Kit: Coalition soldiers wear combat uniforms printed in a tonal slate camouflage under plate carriers,
  camouflage-covered helmets with goggles (or a field cap behind the line), radio headsets and knee pads, and
  carry carbines with optics; Rebels wear balaclavas, berets, field caps and mismatched field jackets and trousers
  in surplus camouflage of every kind (or plain), with chest rigs or bandoliers, and carry AKs.

**Standing orders** (`soldier.gd`, `squad.gd`, `vehicle.gd`; `UnitOrders` "stance", "roe", "prio",
"pop_smoke", "dismount")
- Orders that stick until changed, through every move and attack, for a whole squad (each man gets it), one
  picked-out soldier (he stays in his squad's formation for it) or a vehicle's crew. They replicate as each
  soldier's and vehicle's props, and the command card shows the one in force as filled segments (none filled
  when the selection differs).
- **Stance**: auto (his own judgement), prone, crouch or stand. Told to stay down he crawls when he moves at a
  walk (a run order gets him up) and fights from the ground; behind a wall too high to fire over from there, or
  kneeling by a corner, he keeps watch and leaves the shooting to others. A pinned man won't stand up whatever
  he's told, and the reflexes win over the order: hitting the dirt, diving from a grenade, deep water.
- **Fire discipline**: fire at will; return fire, which frees the trigger for 10 s after a round cracks past
  any man of the squad or hits one; or hold fire. Holding fire, men don't shoot, throw grenades, fire rockets,
  launch drones, call their own mortar targets or clear a house - with two exceptions decided as the design:
  an enemy within 15 m is overrunning them and they fight (holding fire never means letting them into the hole
  with you), and anything they're explicitly told to attack is fair game. Fire missions you order still fire,
  and hand to hand is always on. A squad holding or returning fire doesn't stop for a contact drill at an
  enemy it merely sees, only when it's fired on.
- **Vehicles**: the same fire discipline (the crew answers anything within 22 m, or once it's been shot at,
  for return fire), with smoke, backing out of a missile's path and pulling out badly damaged still the
  crew's own. **Target priority**: armour first (the main gun saved for vehicles, the machine gun for the
  men) or infantry first (high explosive on any man in the open). **Smoke on call** fires the dischargers
  towards the nearest threat (or along the turret) at least 4 s after the last salvo; the salvoes left are
  on the card.

**Command and squad cohesion** (`squad.gd`, `squad_brain.gd`, `commander_ai.gd`)
- **Battle drills** (`squad_brain.gd`): each squad has its own behaviour tree, walked twice a second, most
  urgent first. *React to contact*: fired on (or a new enemy in sight) while moving, everyone gets down where he
  is and returns fire while the leader calls it - "Contact! North-east, 150 metres!" - and once the enemy's fire
  slackens the squad carries on, by bounds while they're still about (a squad told to move fast keeps running).
  *React to indirect fire*: at the second shell or bomb among a squad that isn't dug in, it runs out of the
  impact area - sideways or back from the enemy, never towards him - and goes back to what it was doing when it
  lifts; men in trenches stay down in them. *Take shelter*: a squad holding a trench line with a dugout within
  20 m goes down its stairs instead, all but a sentry (the man furthest forward) and any gun crews, and stays
  below until the barrage lifts, the sentry sees enemy infantry within 90 m, or it is given an order - then
  "Stand to!" and everyone is back on the fire step. A dugout holds nine; men below can't be hit, but a shell
  that brings the section in buries the stairs and they dig themselves out hurt. Right-click a dugout's doorway
  with a squad selected to send it below yourself: it stays there, barrage or not, until you give it another
  order or the sentry sees them coming, then mans the line by the dugout. *Break contact*: a squad losing its nerve (or, for the AI, cut up and
  outnumbered) throws smoke and pulls back by bounds to a rally point, one team firing while the other moves,
  then counts off and checks its ammunition; crews on their guns and squads holding their own base don't.
  *Lying in wait*: a squad set to defend somewhere the enemy doesn't know about holds its fire until they're
  close, then the leader springs it and everyone fires at once.
- **Morale.** Casualties, fire it can't answer, tanks it can't fight and losing its leader wear a squad down;
  quiet, a leader, friends close by, a tank alongside and a hole in the ground build it back; dropping enemies
  lifts it. Steady, it fights as it should; shaken, it shoots worse and is pinned sooner; breaking, it breaks
  contact; routed, it runs for the rear and won't take orders until it has rallied. The squad card shows it.
- **Moving tactically** (`tactics.gd`). Out of contact a squad travels in a compact group; where contact is likely
  (the enemy about lately, or seen near where it's going) it moves by *bounding overwatch*: one fire team goes
  firm - down, spread out, watching its sectors - while the other dashes 30-odd metres to the next cover, then
  they leapfrog, so nobody is ever in the open without a team covering him. The covering team's gunner puts a
  burst into the hedge or house where the enemy was last heard (*recon by fire*). Ordered to run (Shift) it
  just runs. A squad sent to hold somewhere a long way off gets there as a squad, then spreads into its
  positions. On a long move it marches in formation the way Company of Heroes squads do (Jurney, *Company of
  Heroes Squad Formations Explained*): every half second each man re-aims for his place round where the leader
  will be about two seconds on along his route, turned to his heading there, so the squad keeps up with him and
  swings round bends together. The shape suits the ground under the leader: a wide wedge in the open, a tight
  wedge among walls and houses, a staggered column on a road (counters `march_wedge`, `march_tight`,
  `march_column`). A place behind an obstacle isn't run for: a short search finds the nearest point to it he
  can reach, so the squad squeezes through a gap and opens out past it. Each man's pace is nudged by how far
  ahead or behind his place he is, the leader eases off for laggards, and each drifts a little about his place.
  Now and then a man veers off his place to a bit of cover he's passing (a wall, sandbags, a car), slowing a
  little but never stopping, and falls back in past it (*soft leapfrogging*, counter `march_leapfrog`): at most a
  third of the squad at once, each man not again for 9-15 s, the leader never.
  Each keeps his rank whatever the shape, taken at the order as the place nearest him (a new order that
  reverses their direction included). A man whose place moves on keeps walking while his new route is worked
  out, and short clear steps never wait in the route queue (`path_wait` counts soldier-ticks stood waiting for
  a route). The squad *clears* any house on that ground first: two men stack on the door, kick it in, go through
  (a grenade first only if someone's known to be inside) and call "Clear!". If they never get in - the point man
  hit at the door, or pulled off it to drag a wounded mate in - another pair goes 45 seconds on, or, if the squad's
  men are in there by then, one of them has a look round and calls it.
- **Near ambush.** Hit at 30 metres or less, a steady squad that isn't hopelessly outnumbered assaults straight
  into the ambush instead of lying in the killing zone.
- **Stragglers and crews.** The last man of a squad attaches himself to the nearest friendly squad. A knocked-out
  vehicle's crew - those who live through it (few, if the ammunition goes up) - bail out in their coveralls and
  crew helmets and run for the nearest FOB to crew the next one; a little of the vehicle's cost comes back if
  they make it.
- **Spotting.** It's movement and muzzle flash that give men away: a man lying still or in cover who hasn't
  fired for a while is seen at little more than two-thirds the range.
- **Fatigue.** Sprints, rushes and dragging a man wear soldiers down: blown, they're slower and their aim
  heaves with their breathing, and a man catching his breath stands bent over, hands on his knees. A long move
  at a run arrives winded; a walk keeps men fresh. Men short of ammunition get a magazine from a mate beside them.
- Every squad has a callsign (Alpha 1, Bravo 2 / Lion 1, Hawk 2...) and a squad leader who takes the orders. On a
  long move he leads and the men keep a compact circle behind him, laggards running to catch up, the leader
  easing off for the furthest laggard. Followers file through the same gaps before spreading out again.
  Orders place the men within 5.5 metres of their destination (6.5 when defending), favoring cover on
  the same side of walls. Fighting men search within 3 metres of their assigned place without crossing
  a barrier; detached soldiers, emergency dives and casualty rescue retain their own freedom.
  Formation placement shares ground candidates across the order; native builds score them in Rust,
  with a GDScript fallback preserving the same destinations and cover rules.
  When the leader goes down, the next man steps up and says so.
- The AI commander's orders go out over the command net ("Command: Jackal 1, Lion 2, assault D7.") and the squad
  leaders acknowledge them.
- **Deliberate attacks** (`attack_plan.gd`): an attack-move order is planned and executed the way infantry are
  taught. The leader halts and gives his orders; the support element (the machine guns and fire team Alpha, or a
  whole squad when several attack together) takes a support-by-fire position with cover and a view of the
  objective; the assault element (Bravo, with the leader, medic and AT man) moves round a flank on a covered
  route to an assault position. When support is set and firing, the assault goes in buddy team by buddy team,
  one pair dashing while the other fires, smoke thrown across open ground first and grenades at the last bound;
  support shifts its fire beyond the objective as they close, then lifts. On the objective everyone takes up
  all-round defence. Cut up or pinned, the assault falls back to the assault position and goes again when the
  fire slackens. Outnumbered, a squad goes firm and fixes the enemy instead and calls for help over the net:
  the AI commander answers with fire on the position (when its own men are clear) and sends up to two
  uncommitted squads to join; with the odds evened the plan re-forms and goes in. The assault flanks on the side
  it already stands, the base of fire sets up on the other, so their routes never cross.
- At a halt on a war footing (in an attack, defending, or with enemies about in the last minute) men in the
  open take a knee and machine gunners go down on the bipod; each watches his own sector, the flanks looking
  out and the last man of a big squad covering the rear. In town a moving squad folds into two staggered files
  along the street.
- Under fire men rush for cover and only crawl the last couple of metres; nobody glides across the ground,
  and nobody "vaults" a wall he's only walking along.
- Suppression lingers a moment after the last near miss, cover keeps out bullets better than it keeps out fear,
  and a man dashing between cover is much harder to hit than one walking; small arms aren't wasted on tanks.

**Reconnaissance and the fog of war** (`vision.gd`, `fog_view.gd`, `rules.gd`, `projectile.gd`)
- **What a side sees** is the sum of its eyes, each a circle of sight (`vision.gd`): a man 56 m (75 m up a
  watchtower), a man down 22 m, a vehicle what its optics give it (most 50 m, scout cars 75-85 m, the Nyx Recon
  110 m, drones 70-75 m), a FOB or HQ its perimeter, other positions their sentries, an FPV drone its camera. The
  host works out the fog from them two and a half times a second; enemies outside every circle aren't sent.
- **You see the fog.** Ground your side can't see right now is drawn darker and a little cooler (about two thirds of
  its light, its colour kept), on the battlefield and on the minimap, so the edge of what you know is plain. Every eye is drawn as a soft disc into a small map of the
  battlefield (about 5 m to the pixel, fifteen times a second); a full-screen pass finds where each pixel lies on the
  ground from the depth buffer and darkens it there. Aircraft high overhead aren't darkened; at night the fog is
  lighter, because everything is dark already. The "Fog of war" map layer (the eye) turns it off.
- **Night and illumination flares** (`flares.gd`, `vision.gd`, `rules.gd`). In a night battle men see only part of
  their sight: the Coalition, with night sights and goggles, 60% (34 m), the Rebels 45% (25 m); vehicles 80% through
  their thermal sights; aircraft, drones and recon photographs as by day. Anyone standing in a flare's light, or who
  has just fired (his muzzle flash, for a second or so), is seen as far as by day, whichever side he's on. Buildings
  are seen as by day. A **star shell** (mortar teams and pits: the **Illum** fire mission, two rounds 18 s apart; or the
  off-map **M853A1 Illumination** / **82 mm Illumination** from the support panel, cheap and ready from the start) is
  fuzed to burst about 70 m over the spot and hangs a magnesium flare under a small parachute. It burns 34-44 s with a
  cold, flickering bluish-white light (falling off as real light does: a bright pool under it, dark again
  a hundred metres out) that shows men up some 85 m round, falls about 1.5 m a second and drifts on the
  wind, the charge swinging under its chute on its shroud lines, so the shadows below swing and lengthen as it
  comes down. The host bursts each flare from the battle's seed and sends it once (burst point, time, burn and
  swing); where it is at any moment is worked out from those alone, so every player, a replay and the host's rules
  agree. Its light scatters in the volumetric haze (a halo round the charge, shafts past trees and houses), and the
  nearest two cast shadows. The charge lights its own smoke as real light falls off: blazing white beside it, a
  dim grey column higher up, standing 13 s over its path; the canopy above glows in its light, brightest at the
  crown, its twelve gores' seams showing. The **AI commander** fights by flarelight at night: where its squads hear fire they can't
  see, or have just lost sight of an enemy, and nothing is burning overhead, it has a mortar team (or a crewed pit,
  or the battery behind the lines) put a star shell up, aimed a little upwind so it drifts over the spot.
- **Watchtowers** see over the hedges and roofs: 85 m, and 115 m with a lookout up it (any idle soldier beside it
  climbs up). Placing one shows both rings; selecting one shows what it sees now.
- **High places to fight from** (`scripts/game/structures/vantage.gd`): the roof of the parish church's tower behind its
  battlements, the gallery of the clock tower that stands on many town squares, the catwalk round the water
  tower's tank, the deck of the radar mast on the highest open ground out of town, and the flat roof of about half
  the flat-roofed houses, by a caged steel ladder up the back wall. Each holds four men, one at the middle of each
  side facing out, and belongs to whichever side gets there first: the other side can't climb it while they hold
  it. A man goes up the stairs inside the stone or up the ladder in plain view (about 1.4 m a second), and comes
  down the same way when he's given somewhere else to be. On a ladder in first person your weapon
  is slung and, once it's within reach, your gloves come up from your sides and go hand over hand on its real rungs (`scripts/game/player/ladder_hands.gd`). Up there his eyes are where he stands, so he sees and
  shoots over the hedges, walls and roofs that hide the ground, and sees further: 56 m plus 3.6 m for every
  metre of height, to 130 m (the clock tower's gallery, 16 m up, about 115 m). The parapet covers him to the
  waist. If the tower is brought down he comes down with it, hurt. Right-click a tower with a squad to send men
  up it (the gunner first, then the riflemen); an AI squad holding ground with a free tower within 40 m puts its
  best shot up it of its own accord. The railings on the radar deck and the water tower's catwalk are an old
  radio mast's: angle-iron posts and rails, each panel laced with flat bar in a zigzag
  (`scripts/game/structures/building_railing.gd`).
- **Drones.** The Coalition's AR-2 Darter and the Rebels' AR-2 Tayran are cheap quadcopters from the Helipad (from
  the start) that circle where they're sent and show 70 m round them; the armed MQ-12 Falcon and KH-3A Fenghuang see 75 m.
  Selecting a drone or recon vehicle shows its sight ring.
- Jets and reconnaissance planes bank into curved approaches, and a recon pass curves away again; bomb runs break away climbing and the A-10 pulls off in a climbing turn (see "Off-map support").
- **Every aircraft spots.** A jet on a bomb run sees 70 m round it as it flies, a gun run 55 m, and an orbiting
  gunship or armed drone the 70 m circle its sensor turret is watching (and the ground beneath it). So an air strike
  also shows you what's around the target, and the minimap draws each aircraft with the ground it can see.
- **Recon flights** (support panel, from minute two): the Coalition's **A-149 Gryphon Recon Pass** (a Gripen with a
  recce pod, fast and high, 100 m either side of its track) and the Rebels' **Caesar BTT Spotter Flight** (a
  smuggler's light plane with a man and binoculars in the right seat: slow and low, 80 m either side, cheap), dragged
  out along a line; the strip they fly over stays lit for six seconds while the pictures are read. From minute four,
  **MQ-4A Greyhawk Overwatch** and **KH-3A Fenghuang Overwatch**: an unarmed drone circles a spot for most of a minute
  and shows 80-85 m round it. The enemy hears them coming.
- **What you've seen stays on the map.** Every enemy your side has seen, by any eye, is remembered where it was last
  seen for 90 seconds: a hollow red diamond with how long ago, on the battlefield and the minimap (the Intelligence
  layer). Buildings once seen stay on the map for good.
- **The AI** sends a recon flight over when the picture's thin: before an attack on ground it can't see, or when it
  has next to nothing of the enemy in sight. It builds a watchtower at each FOB and an early recon drone.

**Pathfinding and tactics** (
av.gd`, `hnav.gd`, `terrain.gd`, `squad.gd`)
- **Hierarchical A\* (HPA\*)** over both grids: the map is cut into 16 x 16 m clusters with entrances wherever
  neighbouring clusters connect (and wherever a road crosses), true costs inside each cluster precomputed. Long
  trips plan on the abstract graph, then refine cluster by cluster. When walls go up or are blown down only the
  touched clusters are rebuilt, and of those only the borders and links the change can reach.
- **Danger maps:** every second each side marks the clusters its spotted enemies cover (MG nests, bunkers and
  armour count for more). Ordinary moves skirt them, retreats keep well clear.
- **Cover map:** every 1 m cell knows its cover level (heavy, light, none, exposed) and which way it faces, updated
  as things are built, destroyed or cratered. Formation slots snap to the best cover nearby (Company of Heroes
  style) and soldiers look for craters, rubble and woods when there's no wall to hide behind.
- Stuck watchdogs: infantry re-plan if they stop making progress; vehicles back off, turn and re-plan.
- Routes are smoothed by the same rule men walk and crews drive by (a line may pass a blocked cell's corner, never
  cut through it), starting from where the unit really stands, so no route has a leg its unit then refuses.
- A wall's 1 m cell is blocked though the wall is thinner, so a man can stand in one (at a window, in a doorway,
  pressed into a corner by a blast). His route sets off from the nearest free cell he can step straight to, on his
  own side of the wall, not the nearest by the grid alone, which can be through it.

**The map** (`mapgen.gd`, `landform.gd`, `towngen.gd`, `decor.gd`)
- Town asphalt combines fine photographed aggregate with larger cracks and repairs, continuous across street junctions. Traffic wears it by lane: polished wheel paths, oil down each lane's middle, grit and damp in the gutters, with drain grates along the kerbs and manhole covers in the lanes. Repairs are saw-cut patches edged with sealant and cracks are filled with tar. Zebra crossings and parking lines are paint on that same asphalt, worn through in places, and junctions and markings take the rain as the roads do. Sidewalk slabs are shaded along the photograph's own stretcher-bond joints; the square is laid in larger slabs of the same concrete. Outside town every road is drawn by the terrain shader itself, not a mesh: the grass job rasterises each texel's nearness to a road (Grass.road_field) into the packed biome texture's blue, and in its alpha whether that road is gravelled (the civilian network; the sides' supply routes are earth). The ground blends the trail scan (terrain layer 11) in by its height against the turf's, and on gravel roads the aggregate scan (layer 12) over it, banked where no wheel runs, with potholes in clusters, with wandering wheel ruts and rolled shoulders in the normal and the meadow's rutted soil at the edges. The road ribbon draws only the town's asphalt. Asphalt cracks run along and across the street grid. At crossroads the kerb turns each corner on a 1.6 m radius (TownGen.CORNER_R; Decor builds the corner as a terrain-following fan of paving with asphalt in the bite). Car parks are kerbed on three sides, and playgrounds are surfaced in poured rubber crumb. Road and pavement normal maps follow their actual slopes. Photographic roof, concrete, wood and bark materials are calibrated to their intended colours, so grey roofs remain grey and terracotta stays distinct at distance.
- Standard battlefields have seeded mountain belts, hills, valleys and rivers. Domain-warped ridged noise,
  jointed bedrock shelves, thermal weathering and seeded rainfall erosion shape the relief. Roads, bridges, starting bases and settlements
  occupy graded valley corridors; forests stay below the snow line and off steep faces.
- Skirmish valley floors roll a few metres over a few hundred (enough to fold a squad from view); roads ride over
  the swells while rivers, ponds, towns and bases keep level ground. Hills rise out of concave aprons, end in
  spurs and re-entrants where they meet a road or the shore, and are roughened before the rain so it cuts
  branching gullies rather than parallel rills. Steep bare rock carries crag relief (knobs, ledges and clefts
  up to 3.5 m) at the ground mesh's 0.5 m, which every peer derives from the same heights; slopes for movement
  and growth read the smooth geology, so routes are unchanged. Mission terrain keeps its authored relief exactly.
- Meadows follow what the soil holds: lush in hollows, along drainage lines and for a few tens of metres beside
  rivers and ponds, drying to thin straw on crests and sun-facing banks, with broad soil differences parting one
  pasture from the next. Lush ground takes its colour from a 90 m drone survey of grassland, dry ground from a
  2.5 m turf scan, each drawn twice at a turned angle so no repeat lines up; grass clumps grow thicker, taller
  and greener on the same damp ground. Hill shoulders pass through stony grass before bare rock, pale talus
  collects where the ground eases off below a crag, rock within ~150 m of the camera gains a finer pass of
  the same scan, and the mud that slows men down shows as dark rutted soil.
- With grass on High, an eye near the ground (on foot, in a seat) has short turf, clover patches and dead stems
  growing round it out to 12 m (`scripts/game/map/turf.gd`), placed in 4 m cells from the same maps as the meadow. Close
  by, the meadow's own blades are drawn slimmer: from a commander's height they're broader than life so they show.
- Cloud shadows are a few hundred metres across and drift with the wind over the ground, grass and bushes.
- Steep rock faces carry rain-cut gullies from an offline erosion bake (an original texture layer). Its channels run
  down the texture's v axis, which the ground shader's side projections map to world up, so they run downhill and
  branch on any face: a few metres apart on near crags, some 15-30 m on the distant ranges.
- Distant massifs break their surveyed ridges into crags (ridged noise within the scenery height bounds) and
  shade steep faces with finer crags still, so their snow and bare rock lie in ribs and gullies.
- Distant woods grow in broad, warped stands from just above the water to the treeline, climbing higher and
  steeper in the gullies than on the spurs, and take the same distance haze as the ground beneath them.
- A battlefield with no mountains of its own (the test scenarios' level fields) is ringed by lowland country
  instead of a bare plain: low swells just past the boundary, a belt of hills behind them and a ridge against the
  sky, each layer taller and broader than the one in front, shaped from the map seed. Woods stand back from the
  boundary behind a ragged edge, and broken hedgerow tree lines cross the fields toward them. All of it is scenery
  outside the playable map: nothing in the simulation, pathing or line of sight sees it.
- The far land's haze takes the colour of the sky just above the horizon (warm gold at golden hour, rose at dusk)
  rather than the grey of the fog, on lowland and mountain maps alike.
- The battlefield itself is clear. The distance fog is depth fog that starts 300 m past the camera's focus (closer in
  rain, snow and haze) and thickens over the next 2.5 km, so it fades the far scenery and never veils the ground in
  view: the fog is the sky's bright light, and even a thin layer of it over the fight paled and greyed everything.
- Distant scenery composes surveyed Mont Blanc, Matterhorn and Jungfrau ridge shapes into seeded fictional mountain groups and low passes, with floating-point heights and a finer indexed mesh at Medium/Far detail. Coastal scenery continues into an irregular shoreline and a coarse ocean surface beyond the detailed battlefield water. Boundary rivers extend into curved scenery pools with matching beds and banks; these extensions leave authoritative water shapes and navigation unchanged. Reusable cliff forms have uneven shoulders and irregular drainage cuts before erosion.
- Coastal scenery continues through a broad water channel to outer islands, with gentler foothills and a coarse ocean horizon beyond the terrain. The channel is entirely outside the playable boundary; inland maps keep their land backdrop. Shared shoreline masks, seed phase and beach/seabed profiles keep scenery ground and water continuous across the playable edge.
- Distant mountain groups lose contrast into sky-coloured haze while nearby ground retains its detail. Localized 3D cloud banks and thin trailing ridge mist sit beyond the playable boundary, with shaded bases, soft edges and lighting matched to the weather. A baked 64³ R8 noise volume avoids runtime generation; scene-depth termination prevents clouds behind mountains showing through them. Stronger aerial perspective is masked to distant scenery, preserving foreground contrast. Mountain clouds have independent Off/Low/Medium/High/Ultra settings (8/12/20/32 samples), work in Compatibility, and stop drifting with reduced motion. They do not affect visibility rules.
- Rock beds catch light along their ledges instead of appearing only as painted colour bands.
- Broad cliff fractures and smaller joint patterns break up recognisable repeated rock tiles.
- Sheltered lower slopes collect pale loose stone while exposed walls retain darker bedrock.
- Snow shelves gain shallow wind grooves and granular highlights instead of perfectly smooth white surfaces.
- Sheltered runoff channels darken and develop a restrained sheen while exposed rock remains dry.
- Conifers have broken, asymmetric branch silhouettes that read as trees against rock and snow.
- Browser vertex lighting follows displaced mountain slopes and softly lights leaf cards without enabling global per-pixel lighting.
- Rain streaks surround the camera; soft splashes follow ground or water height and fade before becoming distant speckles. Procedural clouds remain smooth across their noise cells and use subdued moonlit shading at night, including the clouds reflected on the sea.
- Stones at the mountain foot have irregular broken faces instead of flattened round primitives.
- Coastal margins transition through exposed gravel and darker wet stone instead of a uniformly sandy strip.
- Moss and soil blend into exposed stone on slopes, with baked slab fractures, broken mineral beds, sheltered weathering, loose-stone pockets and snow on high sheltered ground. A cached downhill catchment mask places runoff stains and retained snow in connected gullies; it shares the existing surface textures and leaves gameplay elevations unchanged.
- Optional Distance haze (on mountain and lowland maps alike) takes on the sky colour and settles lightly into lower valleys.
- Narrow mineral stains run down exposed cliffs, interrupted by ledges and changes in rock type.
- Wind exposure and rock relief break up snow edges, with cooler compacted snow in sheltered pockets.
- Sheltered rock crevices receive stronger ambient occlusion while exposed rock stays open to sky light.
- World-space texture warping breaks up repeated slab patterns without adding material samples.
  Photograph-derived height, normals, crevice shading and roughness give each material distinct relief.
  Full-precision surface/geology textures keep elevated slopes and snow edges smooth; wall grime follows height above ground.
  Snow uses a two-metre powder scan with dirtier melt edges; wooded foothills use three-metre moss
  and leaf litter. Five material layers share two texture arrays with independent mipmaps, preserving
  the browser sampler budget. Detailed snow and litter follow the existing terrain-detail setting;
  height-based transitions let rock emerge through moss and snow. Reusable buttress, bowl and saddle
  forms shape standard foothills before erosion, with small conifer stands along suitable slopes.
  Generated skirmishes cap the base relief at 80 metres, opening the playable valley; tall massifs
  rise only in scenery beyond the water buffer. Snow stays above the low foothills, with matching
  terrain and forest masks and expanded culling bounds for the distant range.
  Warped mineral bands, dry grass patches and broken scree vary the surfaces at several scales. Mixed
  lowland trees give way to conifers and an irregular tree line; passable scrub and small stones
  cluster by altitude and slope below the snowy summits. Sheltered bowls retain greener soil and scrub;
  exposed ribs stay stony. Woodland stretches along contours, and tree roots can occupy steeper
  mountain ledges without relaxing the level-ground requirement for buildings.
  Baked sky visibility and distant sun shadows deepen the gullies, rebuilding when the lighting mood changes.
  Optional alpine haze adds atmospheric depth; cached terrain reflections exclude moving units and refresh with lighting.
  Standard-battle woods are denser and share spatial bark and foliage batches; changed trees recover their individual models.
  Campaign missions retain their previous geology and woodland layout to preserve authored routes and cover.
- Tree canopies build a continuous leaf-and-moss soil layer, with less meadow grass in shade. The grass stream places scanned ferns, bracken, nettles, shrubs, young pines, fallen trunks, stumps and mossy stones, plus loose leaves, small brown fungi and occasional daylight butterflies. A separate seeded generator leaves gameplay randomness untouched; weather and Wildlife settings preserve plant and debris placement. Moisture limits ferns and fungi; roads, floors, water and barren slopes exclude the details. Terrain displacement, trench masks and blast scars keep them attached to changing ground. These are cosmetic, streamed with grass quality and culled at 65 m (95 m for larger wood, rocks and saplings), with no added cover or collision. The soil remains when grass is disabled; butterflies also respect Wildlife being off. Scanned understory meshes retain distance LODs and mipmapped colour, normal, occlusion and roughness maps; mature trees retain the existing spatial batching path.
- The ground carries the litter of a fought-over countryside (`ground_clutter.gd`), placed on every client from what it already has, from the map's seed, and never touching movement, cover or sight. Chips of brick, plaster, slate and timber and lumps of wall lie round the foot of every house, heaped where a house has fallen in; stones lie at the foot of the stone field walls, split boards and spoil round the military's posts, torn panels round the wrecks, and clods and pebbles over bare and churned soil, in drifts and nests, mostly grit with the odd fist-sized stone; each piece's corners are pushed in or out by its own hash, so no two are alike. They are instanced per grass chunk (one MultiMesh per shape), follow shell holes and trenches like the grass, take the rain's wet and the snow, and stream and thin with the Grass setting. Under them the ground shader draws each building's apron of grit and dust in what it was built of. A town lot's yard and pavement are meshes laid over the ground, so the paving material reads the same wear map (`Mats.set_ground_wear`) and draws the apron on them too. The same wear map (`Grass.BlockedJob.wear`, a texel a metre) gives every line of field wall or hedge out in the country a tractor's headland track a few metres inside it: two wheel lines pressed into the turf with the grass standing between them, each wandering and changing width on its own, nearly grassed over in some stretches and churned to mud with a lip of thrown-up soil in others, square at the ends and holding the rain first. The track keeps to the field side of its wall, and a wall along a road gets none. The landform's shallow hollows on the flat are trodden to dark mud and fill with puddles in rain. The grass clumps keep off the ruts, the rubble and the hollows. Field tracks follow the walls of one line only where they follow on with no more than a gateway between them, and never through the town. The meadow's drone survey has its stones painted out as grass (`survey_grass`), so no pale blots repeat across the fields. (The Compatibility renderer leaves the tracks and aprons out: its ground shader has no texture unit to spare.)
  Infantry and vehicles follow the ground, slow on slopes, and route around faces too steep to cross.
  Infantry, wheels and tracks have separate traversal limits (about 40, 26 and 33 degrees). Vehicle slopes
  use an eight-metre envelope so a flat centre cannot conceal a cliff under the hull. Routes favour roads;
  blocked rock/structure footprints retain clearance, and precomputed connectivity rejects separated regions.
  Ridges block shots and enemy detection. Helicopters anticipate rising ground and land relative to the surface.
- Construction requires a sufficiently level footprint. Trenches, shell holes, fires, selection and targeting
  use local ground height. The host sends the exact elevation samples to joiners and recordings retain them,
  including backward seeks; older recordings and dedicated flat test scenarios remain supported.
- A town in the middle, laid out on a street grid: two main streets crossing at the centre, side streets closing
  some of the blocks, asphalt with a dashed centre line, curbs and sidewalks, zebra crossings at the crossroads.
  Houses stand on lots facing the street with their door to it, some on two floors and some with a wing out of
  the back (an L or a T); behind them, gardens closed off by hedges or
  walls, fences down the sides, vegetable patches, washing lines and trees; some have a drive with the car on it.
  Inside, the rooms are furnished (a wardrobe, a bookcase, a kitchen, a settee, a table and chairs) and the shops
  fitted out (shelving down the middle and along the walls stocked with goods, a cooler of drinks, a greengrocer's
  crates, a counter and till), seen when the roof lifts as men go in. Through someone's own eyes the roof stays on,
  and there is a beamed ceiling (a barn's trusses) over the room, his eyes opening to its dimmer light
  (`Atmosphere.ROOM_LIFT`). The floors above a ground floor are looks
  only: they lift off with the roof when men go in, and come down when a wall under them is blown in.
- The middle of town is built up as a high street (`TownGen._terrace`): along both main streets, from the
  crossroads out to the side streets, terraces of shops with flats over them and the odd house among them stand
  shoulder to shoulder on narrow plots (5 to 7.5 m, the corner ones wider), their fronts on the back of the
  pavement, most of them two storeys and many three (`BuildingStoreys`, a floor at a time), now and then a shop of
  one. Each row shares one depth, so its party walls meet: the wall between two is laid once and blind (no window
  or door, on the ground floor or up the storeys over it), the fronts run on across it with no quoins at the join,
  and a roof has a gable against its neighbour, never a hip nor a chimney stack on it. Shopfronts, fascias,
  awnings and wares line the pavement; every few houses a paved passage runs through to the concrete back yards,
  walled at the back with a gate and fenced from each other, the bins out in them.
  Where the square or the corner house of the street round the corner is in the way, the row stops and takes up
  again past it. The lamps there stand by the kerb, clear of the awnings, and the power runs under the
  pavements: no poles. The playground, park, car park, allotments and bombed-out lot are among the houses further
  out, where the lots and gardens of the suburbs begin.
- A town square on one corner of the crossroads (fountain or war memorial, benches, planters, a flagpole, market
  stalls, a row of cast-iron bollards 1.6 m apart along each street side, gloss black with a band of reflective
  sheeting, chipped and scored at bumper height, the road's dust splashed up their feet, set into the paving in mortar; the fountain a stone basin with two bowls, the planters concrete troughs of bedding flowers
  round a clipped box ball): the memorial a bronze soldier resting on his arms reversed, head bowed, on a granite
  pedestal with plaques of names, poppy wreaths laid at its foot, and the stalls under striped canopies over crates of produce; glazed bus shelters with
  their timetable and flag, slatted litter bins, a yellow name board where each road comes into town, a fenced playground (swings, a tower slide, a climbing dome, sandpit, seesaw, roundabout and spring riders, all of it years old and faded, on a wet-pour rubber floor worn through under the swings and round the roundabout), a small
  park, allotments, a car park, a bombed-out lot and a water tower on the edge of town.
- Fences are built as the real ones are (`BuildingFences`), one bay between two posts, climbing with the ground.
  A house keeps one look: white or painted pickets, chestnut paling, or iron railings with spear heads on a dwarf
  brick wall at the front, with a gate shut or left swinging; featheredge close-board (on timber or concrete posts,
  over a gravel board), paling, pickets or chain-link down the sides of the back garden. Farms run post-and-rail
  along the road, allotments chain-link, playgrounds bow-top railings. The Coalition's HQ has a 2.4 m security fence
  across its back (chain-link on posts set in concrete, Y-arm outriggers with barbed strands and a razor coil,
  warning signs, floodlights), the Rebels' an improvised one (stakes, slack rusty wire, roofing sheets and pallets), and the town's supply dump a screen of mesh panels in concrete feet, some hung with scrim.
  Weeds grow at their feet, paint chalks, the odd picket or board is gone. Chain-link and welded mesh are drawn
  as antialiased wire on a sheet (`Mats.wire_mesh`) that greys into a veil with distance.
- Barbed wire (`BuildingWire.barbed`) is two twisted line wires with four-point barbs every 11 cm, in three
  finishes: new galvanised (compound walls), rusted and slack (farms, the Rebels), and the Coalition's dull issue
  wire. Concertina is razor tape whose clipped loops cross as it is pulled out.
- Street lights down every street (they light up at dusk and at night), wooden utility poles carrying sagging
  power lines with a drop to each house (not down the middle of town), fire hydrants, stop signs where side streets meet the main road (lettered in road-sign type on weathered reflective sheeting, the aluminium sign clamped to its post on rails, some gouged), the
  town's name on the way in and a bus stop; traffic lights at the central crossroads (dark, the power's off), a
  telephone box, post boxes, an advertising column on the square, hoardings over car parks and bombed-out lots,
  street names at the junctions, and belongings dropped on the pavements by people fleeing the fighting. Power
  lines also run along the country roads.
- The two main streets are wider than the side streets by a parking lane down each side (`TownGen.PARK_LANE`, 2.2
  m), outside the two traffic lanes and marked off from them by a solid line (`TownGen._lane_lines`), the dashed
  centre line down the middle; their kerbs, pavements, lamps and lots stand that much further back, and the road
  surface is drawn as wide (`Atmosphere.make_road_mesh`, from the `street_wide` decor), narrowing back to the
  country road past the edge of town. Side streets have no room to park. Parking bays are marked out down the
  parking lanes wherever a car may stand (`TownGen.kerbside`, battles only: a mission dresses its own streets), in
  runs of up to four, each run with a blue P sign where its traffic comes to it and, a long one, a pay-and-display
  machine on the pavement (`BuildingKerbside.parking_sign`, `pay_station`; the sign's plate gives the hours in the same road-sign type). Kerb build-outs bring the pavement out
  across the lane at the ends of the runs, most with a street tree in an iron grate (`TownGen._buildouts`; the tree
  is a structure, tree variant 4, always a broadleaf). About three bays in five still have a car, mostly the
  ordinary hatchbacks and estates, each facing the way the traffic ran on its side (a few the other way), now and
  then one burnt out where it stood (never two side by side). The bays look used (Decor "bays"): their lines are
  older paint than the traffic's, each line worn its own amount and worn through in ragged patches at the end by the
  lane, where every car parking there runs over it, with a dirty gutter along the kerb and oil soaked into the road
  down each bay, faint where the cars stood and darker drips under their engines (Mats "oil": a film drawn over the
  road, its vertex alpha fading from the heart of a stain to a ragged rim). Anywhere else a car stands in its
  driveway or a car park, not in the street. No bay is painted in a junction's mouth, on a zebra, across a
  driveway's dropped kerb, by a hydrant or at the bus stop. Both traffic lanes stay open past them, so a lorry or a
  tank still gets down the street. To infantry the cars are cover, and they burn like the cars in the drives.
- Junctions and crossings are marked (`TownGen.crossings`, on every map): a stop line across a side street's lane by
  its STOP sign, one across each main street's lane before the zebra at the lights, and at both ends of each zebra
  the kerb dropped flush with the road and a pad of buff blistered tactile paving behind it (Mats "tactile": the
  slabs' domes are drawn by the pattern, six rows of six to the 0.4 m slab, the slabs laid on the same grid in the
  world so no joint cuts a dome). The road paint is a dull white that has chipped all over, a few centimetres at a
  time, besides the wear where the tyres run.
- **1 x 1 km** (`map_dims.gd`: every size, grid, mask and texture derives from one constant). The HQs sit
  at the north and south edges, their starting FOBs some 940 m apart, so a battle has room to move: fights for
  the villages, farms, woods and river line on the way in, then the town.
- **Water** (`water.gd`). The sea runs down the east side - a sandy beach, surf breaking along it, a concrete
  harbour quay where the cross road meets it, and the sea on out to the horizon. A river winds down the west
  flank from edge to edge: a road bridge where the cross road crosses it, a ford in each half, muddy
  banks. A pond lies in each half. Deep water is impassable on foot or in a vehicle; men and vehicles can wade
  the shallows (fords, the edge of the beach) - slowly, and exposed. The beds are carved into the ground, so a
  man wading sinks to his knees. Actual depth is limited to 55 cm, including shore-cell edges;
  living men stay upright while wading. Movement checks the whole step, so old routes, dives, separation
  and knockback cannot carry a man through deep water. Spawns and disembarking find safe ground;
  a living man stranded by a removed crossing is repositioned to the nearest safe bank. Road bridges and the harbour are key points the AI fights over. The water is laid
  out on the server as a few shapes and rasterized identically on every client. Erosion preserves the graded
  beach and both host and client carve the beds after the hills are in place.
- **Rip rap** (`riprap.gd`; the look in `riprap_view.gd`). Where the water would scour a bank away it is armoured
  with loose quarry stone: the outer bank of every tight bend in the river (where it curves tighter than about
  a 105 m radius), round both ends of every bridge whatever its kind, both approaches of each ford, and the
  shore for some 40 m either side of the harbour quay. The stone runs from a couple of metres out under the
  water to four or five metres up the bank, thinning out at the ends of a stretch, its top edge ragged; by the
  harbour the beach gives way to a revetment of heavier stone from the back of the sand out under the shallows. At
  a bridge the stone runs right up to the deck's sides and carries on under it wherever it fits beneath the
  slab, as an abutment's armour does (underfoot there it's the deck that counts). Nothing is sent over the network: every peer works the same patches
  out of the water's shapes and the bridge list and marks the same ground cells (`TerrainMap.riprap`, a ground
  kind of its own, "Rip rap"), never on a road, a bridge or under water. On the stones men move at about two
  thirds of their pace and vehicles slower still (wheels worse than tracks), and routes go round them where
  they can; a man lying among them is harder to hit (standing, they hide little), and the cover map counts
  them as light cover, so men looking for somewhere to go to ground pick them. The stones are instanced (one
  MultiMesh per 64 m square, three broken-block shapes, each stone its own size, tilt and shade of grey,
  ochre or dark basalt, with the odd lump of broken concrete), the biggest at the toe, sitting on the ground
  as it is now so a shell hole takes them down with it; the band the water laps is dark and wet with a green-
  brown stain of weed, the dry tops paler with lichen. No grass grows up through them.
- **How the water looks** (`water_view.gd`). The surface is drawn in tiles only where there's water. The sea
  runs two wave systems that cross: a swell from weather far out at sea, long and regular and coming in sets
  (its heading a little different on each map), and the wind's own shorter, steeper sea running offshore with
  the wind that carries the smoke. They're Gerstner waves, so the crests come up sharp and the troughs broad,
  and they build up over the first 35 m out from the beach. The weather sets the sea: glassy at dawn, dusk and
  golden hour, moderate by day, choppy under cloud, a storm sea in the rain with whitecaps breaking off the
  crests and streaks of foam laid down the wind. Breakers rise as they shoal, spill unevenly along the beach and
  surge up the sand, leaving it dark and wet. The bed shows through the water, bent by the ripples and dimmed
  with depth (red light dies first, so sand under the sea turns green and the open sea a dark blue-green that takes most of its colour from the sky; fresh
  water is dark and greenish; sand under water is wet sand, darker than the beach), with the light the ripples focus dancing on it in the shallows (laid on the bed along the sun's way
  down through the water, crisp in the first metre and broadening deeper down; from High a net of wandering cells
  worked out per pixel, thin lines brightest at the nodes where they meet and tinted by the sun, so it re-forms
  rather than slides; the same net is thrown back up onto hulls, piles and steep banks (not onto level ground), moving with the bed's,
  `caustics.gd`, faint, since that light is a small share of the sun's; both fade out as the camera pulls back, where
  the lines would be finer than the eye picks out and only brighten the shore), and the sky and
  its clouds are reflected, more the flatter you look across it. Where something stands above the water on screen
  - a bank, trees, a bridge, a boat (not flames or smoke: they're drawn after) - it's mirrored instead (a ray marched over the screen; looked down on
  steeply, where calm water mirrors only a couple of percent, none is marched; how far behind a surface the ray may come out and still count grows with distance, 0.6 m close to and up to 8 m, so far crowns are mirrored whole). Rivers run: a flow map baked from
  their courses carries the ripples down the stream and round its bends, quick in mid-stream and slack under the
  banks, with lanes of glassy water and strings of bubbles drifting with the current; ponds lie still. A river's or a pond's bank is uneven: reeds stand in beds along the edge and out into the shallows under it (Grass, its REEDY cells; never across a ford, none at Grass Off), in stretches the meadow grows down to within a stride of the water, and the bare bank between is pale silt with drifts of gravel, dark only where it's wet; the bed is silt and weed that shows through the shallows. The water's edge is dressed (`waterside.gd`, laid out with the grass chunks on the workers, view only, the same on every peer; none at Grass Off): the reeds are sedge up the bank and taller stems in the shallows, some carrying seed heads, some beds dead and straw-coloured; cobbles lie in nests on the gravel bars with a boulder or a stranded branch here and there, dark and slick where the water laps them; lily pads raft on a pond's shallows with a few flowers among them, and a film of duckweed gathers on still water under the banks; over a ford the river breaks into short ripples flecked with white. A carved bank runs down through the waterline in one slope, so the water's edge wanders and never steps. A beach is sand from the sea to where the turf begins, with no grass on it: the tide leaves a line of weed (tangles of straps, a mesh of Waterside's own), shells and driftwood along it and a fainter storm line above, both stained into the sand; shingle lies below; and each wave's run-up comes in lobes, with a thin line of froth along its edge, which the sand draws (`swash_edge`, in the ground shader) so that it follows the wave and not the water surface's facets. The sea's bed has weed and stones on it in dark patches, and its colour deepens evenly out from the beach. The sun
  shines green through the thin tops of the sea's waves when it's behind them, and the bed is dimmed by the water
  the sunlight came down through as well as the water looked through, so a river's channel goes dark. The sun glitters off every ripple (a moon path
  at night, only a sheen under cloud), rain dimples the water with rings, the chop roughens in gusts, and foam
  gathers wherever the water meets a bank, a hull or a pile. Impacts throw up narrow sheets of spray that fall
  back into the spreading foam. Boats ride the same waves the player sees (the
  CPU samples the waves the shader draws). The sea's wind waves ride that swell: a 40 m patch of open sea
  simulated offline from the spectrum a steady wind raises (`tools/vfx/bake_sea_waves.py`: slopes, height and
  the foam left where crests fold over, 64 looping moments in a texture array), laid down at four sizes, each
  played slower the bigger it is, as deep-water waves of that size run (one on Low, two on Medium, all from
  High); whitecaps show where the patch's crests break, sooner the harder it blows, torn into ribbons down the
  wind. Seen along, the surface reflects as a ruffled one does (the mean over its waves' slopes, not a
  mirror's), so the far sea takes the sky softly. (The browser's renderer has sixteen textures to a shader and none to spare:
  there the sea keeps the rivers' rippled pattern.) On the beach the ground shader follows the same breakers
  (`WaterView.SWASH_GLSL`): the sand each run-up covered is dark and glossy as it runs back and dull again before
  the next. Shade lies in the water, not on it: the surface looks the
  sun's shadow up some way down the bent line of sight (`LIGHT_VERTEX`; part of the way to the bed, a depth
  varied by the ripples), so a hull's or a pier's shade is a soft darkening of the water's own colour, and
  foam, which floats, is shaded at the surface. What disturbs the water is drawn each frame into one map laid over
  the water the camera looks at (the deformation layer: how far the surface is lifted, the foam on it, the air
  churned under it; a 2D canvas of a few strips and squares, so it costs next to nothing, and it isn't drawn at
  all while the water lies undisturbed), and the surface reads it: a boat's bow wave runs out in a V as a crest
  with a trough either side, the waves that follow her stand across her track as far apart as her speed sets
  them, a shell's splash sends rings out, and all of them bend the reflections and the bed as the sea's own
  waves do; the foam they leave is the surface's own, and water churned full of air lies pale and smooth. The
  layer follows the camera in whole texels, a hand's width of water each close in and a metre pulled right
  back. (In a browser it carries the foam and the churned water only.) **Water quality** (Settings > Graphics) trades this against speed:
  Low draws no see-through water (copying the screen for it is the costly part, most of all in a browser) and
  fewer waves on a coarser grid; Medium is the full surface; High adds the reflections, the light on the bed
  and the wind's streaks; Ultra a finer grid for the swell and longer reflections.
- On the 1 km map, country lanes branch off the main road to a village in each quarter (mirrored between the
  sides), and on the west the lanes run on over the river - each on its own bridge - to farming villages on
  the far bank: three bridges and two fords across the river in all, and a footbridge in each half.
- **Bridges** (`bridge_models.gd`) come in many kinds, each built the way it really is. The cross road's is a
  concrete girder bridge on piers or a riveted steel through truss braced overhead; each lane's is a different one
  of an old stone arch bridge (cutwaters on its piers with refuges over them, rubble parapets, setts, wing walls),
  a farm's timber trestle (pile bents, a plank deck with running strips, post and rail fences), a Bailey panel
  bridge launched in one span (two storeys of panels on a long one, load class signs at the ends) or a pontoon
  bridge moored up and down stream. Every road bridge takes a tank. Away from the roads and the fords a footbridge
  crosses in each half of the map, a steel one on columns or a rope-and-plank suspension bridge between timber
  towers: men cross them like any bridge, but they are too narrow for vehicles, which go round by a road bridge.
  Stone parapets, concrete parapets, a truss's chords and a Bailey's panels give cover on the deck; timber and
  rope rails do not. The kind of each crossing draws on its own random stream, so it changes nothing else on
  the map. `--scenario=bridges` lays every kind side by side over one river.
- **Bridges come down and go back up** (`structure.gd`, "bridges: brought down, mended, thrown across";
  `WaterMap.set_deck`). Rifle fire and grenades only chip a bridge; enough shells or bombs (a rope bridge goes to
  the first, a stone arch takes the most) drop its middle spans into the river, leaving a stub out from each
  bank. Men on the spans that fell go into the water and swim for the bank; a vehicle on them goes to the bottom
  with its crew swimming out. The crossing is gone from the map - the deck is lifted off the water, so routes go
  round by the next bridge or ford, and boats can now pass under where it stood - until engineers of either side
  mend it, working from the banks (right-click a fallen bridge with engineers selected). A quay can't be brought
  down. Anyone already on his way over it is told at once (`StructureBridges.reroute`): every man and vehicle whose
  route on runs over the gap plans another from where he is, rather than going on to the brink to find out.
  Every peer lays or lifts the deck for itself as the bridge's state reaches it, so a player who joins
  later sees the same crossings. `--scenario=bridge_down` bombs a bridge, strands a squad and has it mended.
  Engineers can blow a standing bridge too, anybody's (`Blow bridge` on their command card, or the key, then click the
  bridge: `Squad.order_demolish`). They go out onto the middle spans and lay charges under them, the work taking
  longer the more the bridge takes to knock down (`BridgeModels.charge_time`: for a team of three, ten seconds on a
  rope bridge, half a minute on a girder bridge, forty on stone), while the rest of the squad waits up the road. Once
  the charges are set they all pull back 14 m past the end, and after a 10-second fuse the middle drops as if bombed,
  with a blast on each pier for whoever is still out there. If the other side's engineers start laying their own on
  the same bridge, the charges already laid are lost and the work starts again.
  Engineers can also rig a bridge and leave it (`Rig bridge`, Shift+V: the demolish order with `hold`): they lay the
  same charges and pull back, and the bridge stands until the side that rigged it gives the word (`Blow bridge` on it,
  the `detonate` order), when it goes two seconds later. Only that side is told it's rigged (a bit in the bridge's
  state, sent to that side's players alone), and only it can fire it.
  The other side's engineers can save it: one standing on the deck for 4 s (`Structure.CUT_TIME`) finds the
  charges, laid or still being laid, and cuts them away (`StructureBridges.cut_tick`), even with the fuse lit if he's out
  there in time. Both sides are told. Other soldiers walk over without finding them.
  The AI commander holds the rivers on its side of the map the same way (`CommanderBridges.tick`): the bridges within
  500 m of its bases and nearer them than the enemy's. Once its barracks is up, and while it has engineers to spare
  from the base's own work (a second team, or nothing waiting on the one), they rig those bridges one at a time, two
  minutes apart, leaving the charges armed rather than lit (a reserved demolition: `Structure.armed`). Laying charges
  takes too long to start once the enemy is in rifle range. When the enemy comes at a rigged bridge from the far side
  (armour, or three or more men, seen within 120 m) the commander fires it, after a two-second delay (`detonate`),
  unless its own men or vehicles are still on the spans. If the enemy reaches a bridge that isn't rigged, free
  engineers blow it outright. A fallen bridge is mended once no enemy has been near it for 30 s, then rigged again. A
  recruit commander doesn't do any of this. `--scenario=bridge_ai` shows the whole cycle.
  When the way from its front FOB to the target it means to attack is cut by a river (no ground route, or one more
  than 1.6 times the straight line), the commander throws a field bridge across (`CommanderBridges.cross_river`, looked at
  every 30 s): at the narrowest deep water within reach of that FOB that leads most nearly towards the target, one at
  a time, when it can spare the supply. `--scenario=bridge_cross` shows it. A field bridge, the player's or the AI's,
  has to cross deep water somewhere along it: one laid along the river's shallow edge is refused.
- Country roads come in from both HQs and both edges of the map and join the main streets. Villages sit on the
  cross road either side of town and on the road between each HQ and the town; farmsteads (a farmhouse, most on two floors with a wing, and a barn round a yard, round bales of straw (the spiral of the roll on their ends) and silage wrapped in black or green film, a fenced road frontage, an orchard; the barn weatherboarded
  under a corrugated sheet roof with loft doors in its gables; inside, hay stacked in a corner, stalls with mangers
  and hay racks, a cart, a workbench and churns, tools hung on its walls; round the yard a parked tractor, a water
  trough, a plough and a harrow, a churn stand at the gate, a hen house and its run) and
  hedged fields lie along the roads; abandoned cars on the verges, burnt-out armour off the road.
  Photographed gravel roads blend compacted wheel tracks into loose aggregate and irregular dirt edges,
  with small, ground-aligned stone deposits and reflector posts
  outside town. The road mesh follows the terrain across its width and adds a shallow visual crown.
  Posts avoid buildings, junctions and water; the shoulders do not widen the drivable road.
  Supply tracks use darker compacted earth, two wheel ruts and a broken grassy centre.
  Loose fines trail onto asphalt at town entrances. Bridge decks use the shared weathered
  asphalt and worn road paint, with expansion joints; gravel stops at the deck boundary.
  Concrete driveways have transverse slab joints. Paving and bridge decks share rain wetness.
- A skirmish town has its parish church where a road comes in, in a walled churchyard of graves: a nave and
  chancel of coursed stone with dressed quoins, buttresses and tall traceried windows of stained glass under a
  steep slate roof, and a west tower with a clock, louvred belfry, battlements and a slate spire seen across the
  map. It has two ways in: the west door under the tower (the tower's ground stage is its porch) and the south
  door in a timber porch on stone dwarf walls (cover for men holding it). Men go in by either, fight from its
  chest-high windows (the roofs lift off for them, over the pews, the pulpit, the lectern, the font and the choir
  and altar), and its walls come down to rubble as a house's do. A squad told to hold it takes its places inside,
  at the windows and doors, rather than out among the graves; its slate roof on oak trusses rarely catches fire.
- **The town and every village have a name and a supply dump** (crated stores on a pallet, fuel drums and a
  flagpole): the town's on its square where the flagpole stood, a village's on the verge of its main street.
  Nobody holds them at the start. They are the supply worth fighting over: see *Towns* under Base building and
  supply. (Missions don't have them; the dumps use their own random numbers, so a seed's map is otherwise
  unchanged.)
- Houses are rendered and painted (nine old paint colours, from limewash to a faded pink or sage), bare brick or rough stone (three shades of each), and dressed as they're built: a darker plinth and a
  band under the eaves, sills and lintels in render, concrete or dressed stone (a keystone over stone windows), surrounds up the sides
  of the windows and doors (a band of smooth render picked out in pale paint on rendered houses, dressed stones long and short on stone ones),
  soldier courses of bricks on end over the openings of most brick houses, the corners closed and dressed (dressed quoins
  up stone houses, quoins picked out in paint on most rendered ones and in pale stone on some brick ones, the plinth
  and the band carried round, a wing's far corners too), old window glass a shade different pane to pane, a crack
  running off the odd window in the render,
  painted window frames with mullion and transom, panes whole, cracked to shards or shot out, louvred or boarded
  shutters on their hinges, door frames, steps, now and then a hood over the door, and double doors hanging open.
  Pitched roofs bear on the walls with a fascia, barge boards (a tiled gable's verge tiles running on past them on a pale bed
  of mortar), gutters and downpipes, a ridge and hips of half-round tiles on mortar and
  often a chimney with its pots (bedded in cement, sooted, some taller or cowled, lead flashed round the stack; on
  some gabled roofs it stands on the gable wall astride the ridge); grass grows in the gutters of a house in three,
  and the downpipes run out over gullies; upper storeys have shutters on some houses and iron guards across their
  front windows on others;
  most tiled roofs have lost a few tiles, the felt dark in the gaps and the odd one slipped below, and some are
  patched with newer tiles; they're pitched differently, about a third are hipped (pyramids over square
  houses), and some are mended with a creased tarp weighted down with tyres and tied to the eave, holed, or have a skylight; moss and lichen
  grow on the tiles in uneven patches. Tiled roofs are weathered clay or concrete tile in five shades or slate and grey tile in three,
  barns dull galvanised, rusted or red sheet; walls are dirty under the eaves, with the odd run down from a gutter, and damp rises up their foot to a ragged tide line that wanders along the wall, pale
  with the salts it dried out along it and green where it never dries; rendered walls have been made good in patches, some left bare cement and some painted
  a fresher shade, a hairline crack round each; brick is old red-brown, and stone is coursed rubble (courses of three heights, stones
  of their own lengths and shades) in pale lime mortar. Flat roofs are felted black or green-grey, bare concrete or old asphalt, and carry rain stains, patched membrane, moss along a parapet and vent pipes; flat roofs have a coped parapet, scuppers with a hopper and downpipe, and the
  water tanks, air conditioners and dishes on them. Stone garden and field walls are random rubble (field stones of every size, longer than tall, rounded, each its own tone, pointed with darker mortar: the surface `fieldstone`) finished along the top with field stones set on edge, tall and short in turn (cock and hen: `BuildingWalls.cock_and_hen`, each worn round and skinned with a stone out of the wall's own picture, with two lighter versions for further off), or brick-on-edge
  over a blue-brick base. Houses look lived in: drapes, blinds and nets in the windows, flowers in window boxes,
  lanterns by front doors, TV aerials on the roofs, and inside (seen when the roof hides for the men in there, or
  in a ruin) painted walls with skirting, radiators, pictures, mirrors, clocks, shelves of books and rugs, all
  hung flat or laid flat so nothing stands where a man does. At dusk and at night a lamp is on behind about a
  third of the windows, in the barracks and the research post, under the factory's north lights and in the door
  lanterns (a gleam at night, a glimmer on a dark day); a ruin's lamps are out, and so are a house's once it's
  shelled, loses a wall or its roof catches fire. Weeds grow at the foot of walls and ivy up some of
  them (most often on old stone), and a ruin's floor carries its fallen roof: drifts of ash, charred rafters burned
  through into lengths, broken tiles, the ceiling's plaster and glass; a burned house's windows have lost their
  glass and curtains, its shutters hang scorched or are gone, its frames, doors and fittings are smoked and its
  pictures gone, and its rooms' plaster is smoke-blackened and broken off most under the break, round the windows
  and in the corners. A ruin's walls are broken off raggedly along their tops in their own brick or stone,
  the face and the room's side each at its own height with the broken core between them, a stone house's top course
  its own loose stones, the brick stepping back a course and a half brick at a time on its own joints, the render broken back off the brick
  under it in rounded bites with hairline cracks running down from them (and the room's plaster flaking off the same brick), a weatherboarded house's burned down to its charred
  frame, hollow between its skins, its boards burned back raggedly, scorched black to
  blistered for a metre and more below the burn, standing highest at the corners and lowest over the
  windows, with charred joist stubs where they still reach the eaves and broken bricks at their foot; where a wall has come down, a heap of what it was built of (a brick or
  rendered house's bricks and mortar, with slabs of its render; a stone house's stones; a weatherboarded one's
  charred boards), a charred joist and bent rods
  sticking out. Masonry coming down - a wall blown in, a storey or a roof falling, a building destroyed - throws a
  rolling cloud of its own dust (brick dust reddish, render and plaster pale, concrete grey) that boils up off it,
  runs out low along the ground and drifts off downwind, with the rumble of it, rather than flashing like a shell
  (`Fx.COLLAPSE`, `Vfx.collapse_dust`). Every house wall blown down leaves its heap. A wall knocked out brings down
  the storey over it with its roof; a single storey's roof rides out one or two walls gone and falls in once a third
  of the walls under it are down (`Structure._walls_gone`). A rocket or shell that bursts against a house wall and
  doesn't bring it down holes it where it struck, as big as the blast was heavy: a torn black hole through both
  faces, broken brick round it, the face spalled and sooted further out; another hit beside it tears it wider, and a
  round through a window or a hand grenade leaves none. A mortar bomb or shell that comes down through a roof and
  bursts in the house blows a hole in the tiles over where it burst (`Structure._hole_at`, replicated as `holes`, drawn as decals
  that mark only that wall; counter `wall_holed`). A ruined or shelled house has debris of its own brick or stone spilled at the foot of its walls, and glass lies
  under shot-out windows. The war shows on the walls: bullet strikes, the odd shell hit blown through the render
  to the brick, soot over a window or door where a fire was, rain streaks under the sills, and windows taped,
  boarded across or sandbagged along the sill. Round the houses are what the people in them keep: wheelie bins at a front corner,
  pots of flowers by the door, a bicycle against a side wall, and out the back a woodpile and chopping block, a
  table and chairs (under a parasol now and then), the odd kennel, a shed at the bottom of many gardens and here
  and there a trampoline, all set dressing that a blast or a truck
  knocks over. On the walls are a house's services and the things by its door: meter boxes, outside taps
  with a hose on a hook, air conditioners on brackets or on a pad, satellite dishes on arms, and at the front
  door the house's number, a letterbox and a mat on the step. The shops by the square have fronts: display windows over panelled stall risers with their stock set out behind the glass, a fascia with the shop's name painted to match, a striped awning, and on the
  pavement what each kind of shop puts out (a greengrocer's produce, a cafe's tables, a newsagent's paper rack). All of it, and the military buildings' weatherboard, sheeting, roller shutters, north
  lights, masts and guys, drums, crates and pallets, comes from shared building components (see
  [building-components.md](building-components.md)).
- Walls, hedges, trees, cars and crates are all real cover. Street furniture is set dressing generated on the
  server and built on each client, and it breaks: a blast or a vehicle driving through knocks lamps, utility poles
  (their wires come down with them), signs, benches, bins, fences and playground kit over, and the pieces fall and
  lie where they land. Broken street lights stay dark at night.
- Trees are broadleaves and two mature fir shapes with scanned trunks and branches, plus small orchard trees.
  Branch cards follow the scanned canopy envelopes; foliage has ragged, leafy edges and throws
  dappled shadows. A tree that is shelled or run over falls away from what hit it and stays down.

**Terrain** (`terrain.gd`, `mapgen.gd`)
- **Countries** (`map/biomes.gd`, the `biome` setting): a battle is fought in one of five countries, picked under
  Country in the menu's battle setup, the host's setup and the lobby (or `--biome=valley|marsh|steppe|forest|desert|random`;
  Random picks by the seed). Missions and scenarios are always the mountain valley. Each country scales the
  relief and the rolling of the ground, the woods, hedges and fields, how damp the grass is, its colours and
  height, and the horizon round the map (`BackdropCountry.lowland_image` for the flat countries).
  - **Mountain valley**: the map as it always was.
  - **Marsh**: a level fen with meres, each ringed by bog, and long bogs lying along the wind (`WaterMap.bogs`,
    shapes sent to every client and painted into `TerrainMap.bog`, the ground kind `BOG`). Bog is soft going:
    tracked vehicles crawl at a third of their speed and wheeled ones at under a fifth, men wade at two thirds,
    pathing keeps vehicles off it, and the reeds and sedge give concealment and a little cover. The ground
    shader draws it as peat and sedge with dark pools (matched by the reeds, `Grass.bog_pool`).
  - **Steppe**: rolling, nearly treeless grassland of tall, sun-cured grass, a few hedges, wide fields.
  - **Pine forest**: hilly country under dense woods, three in four trees pines, with forest lakes.
  - **Desert**: no river and no mud, sand with gravel pans in place of grass, an oasis pond or two, bare ridges.
- Herons stand in the shallows and on bogs (a great blue heron about one time in twelve); cranes walk bogs and open
  fields in flocks and cross over in V formations, calling; golden eagles and, near the sea or over the marshes,
  white-tailed sea eagles circle high in thermals. How often each is seen depends on the country (no cranes in the
  desert). They're wary, going up long before a man is close.
- Bald eagles soar mostly near water (rivers, lakes, marshes, the coast), and keep big stick nests on the crossarms
  of a few country power poles, well away from the town and every village (at most four on a map, never two close
  together; picked from where each pole stands, so the map is otherwise unchanged). A bird often sits on its nest,
  looking about; men, vehicles, gunfire or a shell nearby put it up to soar, and it's back later when nobody's looking.
- Capturing towns updates only changed supply-road geometry; unchanged roads and their drawings are retained. Road terrain painting checks the strip beside each segment, preserving the same ground and cover cells.
- Country roads wind from HQ to HQ through the town, with a crossroad through the middle. On a road you're
  fast (vehicles +35%) but exposed. Mud slows everyone (vehicles badly) and leaves you exposed. Woods conceal you
  and give light cover. Vehicles strongly prefer roads.
- Deformable ground: every shell hole is dug into the ground itself (a fine ground mesh displaced by a height
  field kept identically on the server and every client): a bowl of churned earth with its rim thrown up
  around it, deeper for bigger rounds and deeper again when hit twice. Men lie in the holes, vehicles pitch
  and roll through them, grass is blown away, roads are holed, ragdolls and debris fall in. Craters give
  light cover and slow vehicles; wrecked buildings leave rubble. Cover and pathing update live.
- What a battle leaves lying about has a life (`leftovers.gd`). A knocked-out vehicle's wreck that keeps being hit
  breaks up: battered (its turret torn off its ring and thrown, aerials and wheels torn away), then gutted (the
  hull caved in, the gun bent), then blown apart (`Structure._batter_hit`, counters `wreck_battered`,
  `wreck_obliterated`). Five minutes after it has burnt out, with nobody sheltering behind it, it settles into the
  ground over a few seconds and is gone with its cover and routes; past 24 standing the oldest go first
  (`wreck_recycle_start`, `wreck_recycled`). The map's own hulks stay. A wire-guided missile's wires lie about
  14 s, ten at most at once, a minute at the outside (`GuideWire`); bodies go after five minutes, the longest dead
  first past 120 (`body_cleared`). `--scenario=wrecks` shows every stage of a wreck side by side.
- Shelled ground builds up (`battle_scars.gd`): each burst throws a skin of earth and clods out round its hole,
  in rays, and leaves soot (black and ashy where fuel burnt; grass fires and burnt-out buildings leave theirs too).
  It adds up in two channels of the grass's metre-a-texel scar map, not a decal a shell, so a barrage of hundreds
  costs what one shell does: where bursts overlap the field is turned right over to raw earth, the grass buried,
  the holes running together and filling first in the rain; fresh earth thrown over old soot buries it. On the
  browser's renderer soot stays a fading decal.

**Fire** (`fires.gd`; the look in `vfx.gd`)
- Whatever is made of wood, cloth or fuel can catch alight: trees, hedges, crates, watchtowers, log dugouts,
  tents and plank huts, the timbers of a pitched roof (flat concrete roofs don't burn), parked cars. Stone,
  brick, concrete, earth, sandbags and steel don't. A blast may set things alight - the bigger the round and
  the closer, the likelier (a grenade rarely, a shell or a bomb often) - and a car that's been shot to pieces
  may go up. A vehicle that brews up burns where it died.
- A fire takes a few seconds to get hold, roars, then dies down as its fuel runs out. While it roars it
  throws heat and sparks at whatever will burn nearby, far more readily downwind than up, and uphill than down
  (its flames lean into the slope above it: about half again up a one-in-five slope, `Fires.slope_factor`), so a
  hedgerow or a wood can go up one tree after another, and a grass fire creeps off up a hillside. A heavy round on grass or in the woods' undergrowth can start a
  grass fire: a ragged line of flame that creeps outward over blackened ground and may spread on downwind for
  a while before it burns itself out. How high it flames follows what there is to burn (`Fires.fuel_at`, sent
  with the fire): open grass (below `GroundFires.GRASS_FLAME_FUEL`) draws no flames at all, only a broken band of
  smouldering embers along the front that breathes as the air stirs, a few flecks of burning grass lifting off
  it (not sparks) and pale smoke, and is ash in moments; the undergrowth and brush among trees stands up in flames over a man's height with
  embers glowing on behind it; grass soaked in fuel from a wreck burns fierce. The ground it has burnt over is
  drawn on every setting (`GroundFires._burn_disc`, draped over the slope): black with grey ash behind the front, a broken
  glow along the front itself, its edge bulging and dipping where the grass carried the fire better or worse. A fire at full blaze also lofts **firebrands** (`Fires._brands`): burning
  embers carried up its column that the wind drops 7-35 m downwind, past the reach of its heat, so a fire jumps a
  street or a firebreak: a brand that lands on a roof, a tree or a crate stack may set it going, and one in dry grass
  may start a spot fire. Roofs and tall trees throw the most and the furthest, low fires few; rain all but stops
  them. Big fires show the flecks drifting off downwind over their columns, and each brand that comes down is
  drawn floating to where it lands (counters `firebrand`, `fire_spot`, `fire_spot_grass`). A burning roof, tower or
  hut falling in throws a shower of them all round it, thickest downwind (`fire_fall_shower`). Behind the flames the ground smoulders (`GroundFires.embers`, with Decals on): a decal
  of glowing cracks between clods of ash and scattered coals (a cellular pattern's cell edges), emissive only and on
  the ground only, grows with the fire front and flickers, then cools over 75 s once the fire is out. At night it
  marks where the fire went; by day the sun swamps it. Whatever else burns out (`FireViews.smoulder`) leaves the same
  patch on the ground under it, its fire's size, cooling as long as its last smoke (a wreck's, 150 s).
- What burns is charred and weakened, and in the end burns away: a hedge, a crate stack, a watchtower or a
  roof falls in as ash (a house is left a roofless shell), a tree is left a bare black snag, a car a
  burnt-out shell. Rain damps everything down: fires catch less, spread less and burn lower.
- A burning wreck cooks off (`Fires.cook`): a tank or IFV knocked out with its magazine intact has its rounds
  going off one at a time while it burns, about one every three seconds - a sharp crack and a spray of sparks and
  fragments out of the hatches, now and then a whole round going up, and the first may vent as a jet of flame
  roaring out of the turret for a couple of seconds. An ammunition truck is worse; a technical's or a Humvee's
  belts only crackle; a tank whose turret was blown off has nothing left to cook. The fragments hurt men within a
  few metres (counters `wreck_cook_off`, `wreck_cook_off_big`). A vehicle brewing up spills burning fuel that runs
  off downhill and sets the grass round it alight (`Fires.fuel_spill`, `fuel_spill_fire`).
- Men caught too close get burnt and get back out of the heat ("Fire! Get back!"); nobody takes cover behind
  something that's burning or in a patch of burning grass, and a man whose cover catches fire moves. Routes
  go round fires (men well round, drivers if it's not far out of their way). A roof fire burns whoever's in
  the house under it. Your side is warned when one of its buildings catches fire, and engineers repairing it
  beat the flames out first.
- A fire that's well alight lays a pall of smoke across the ground downwind - a burning vehicle, a roof, a
  grass fire most of all - and nobody sees or aims through it, just as with a smoke screen.
- The look: tongues of flame that cool from yellow-white at the root through orange to dull red at their torn
  tips, billowing and rolling upward as they rise (`flame.gdshaderinc`: domain-warped noise, premultiplied so the
  hot core adds light and only the cooler, sootier edge hides what's behind it). A burning vehicle's flames burn off
  into soot at their tips, straight into its black smoke (`Vfx.fuel_flame_mat`); spilt fuel burns as a pool, broad
  sheets of flame all over it standing on dark wet ground lit in dim wandering patches (burn shader `pool`), not a
  ring of separate tongues. A round cooking off bursts out of the hatch as a fireball, and the first vents a narrow
  jet of flame topped with black smoke (`Vfx.jet_flame_mat`); a fuel blast's smoke stays black wherever it goes off.
  A burning hedge's or tree's leaves char in clumps and ash away rather than standing as black lace. Sparks
  swirling up on the heat, a smoke column leaning off downwind lit orange from below, its look and movement set by
  what's burning (`Vfx.SMOKE_LOOKS`): a vehicle's fuel and tyres put up a dense black column that climbs fast and
  leans little; a house or timber grey-brown billows; a tree or hedge a soft grey-white haze (the water in
  green wood boiling off with it); a grass fire thin, pale tan smoke that the wind lays over low, rising off the
  burning front rather than the black ground behind it. As a fire dies its smoke pales to the thin grey of
  smouldering, and the pall over it (`SmokePlumes`) and its shade on the ground follow the same kind; and a flickering light that matters most
  at night. Every fire's smoke plays the baked fuel simulation (see the effects below): rolling billows that thin
  into rags as they climb, not a stack of round puffs. A burning roof's flames lick up out of its vents and here and
  there along the ridge, not in a row.
  The fire chars what it burns - black creeping over it with embers glowing in the cracks; leaves wither,
  blacken and burn away - and you hear it crackle close to. Burnt-out things smoulder for a while after.
  A tiled roof burns as one does (`Vfx.roof_char_material`, `Structure._vents_view`): its tiles soot over in streaks,
  heaviest towards the ridge, the courses still showing, and the fire burns through in two to four vents opening one
  after another as it goes on, each a ragged black hole with charred edges glowing dull red, flames and smoke pouring
  out of it and the tiles above it blackened. The roof's own flames come from its ridge. (The roof's fires are drawn
  after its char, which would otherwise paint over the flames in front of it.)

**Wounded, medics and prisoners** (`squad.gd`, `rules.gd`)
- Badly hit soldiers go down screaming for a medic and start bleeding out. If they're strong enough they crawl to cover and keep firing a pistol, including while being dragged.
- The squad lays covering fire and throws smoke. A rescuer drags the wounded man back by the shoulders while an escort walks backwards beside them firing. Then he gets patched up (medics are 2x faster). Each time he goes down he comes back weaker.
- Medic tent: a field hospital, a frame tent with the red cross on its roof, its windows and its door open,
  stretchers and medical stores by the door (a Rebel one older canvas, faded and patched). Two stretcher bearers
  recover wounded *and dead* soldiers. If one bearer is hit, the other drags the stretcher alone. After the tent, soldiers limp back to base and rejoin a squad.
- Rarely, a cut-off soldier whose squad is all down will throw away his rifle and surrender. The Rebels march prisoners
  into their tunnels and interrogate them. The Coalition questions prisoners on the march back. Either way the
  prisoner gives **live intel** generated from the real game state (FOB supply and defenders, MG nests,
  mines, trucks on the road, production, attack plans), shown in the message log with a map ping.

**Interface**
- A living topographic map lies behind everything outside a battle, drawn like a survey sheet of hill country
  seen from high up: fine contours on land that climbs gently across the sheet, valleys cut into V's, every fifth
  contour a heavier index contour lettered with its height (the line broken under the figure), spot heights on
  the summits, and a map grid with corner crosses, its numbers and a ruler round the margins. One shader draws the
  ground, which folds and drifts over minutes, its lines tinted in colours that turn round a wheel of brass,
  ember, rose, violet, blue and jade over three minutes. To letter it, `TopoSurvey` works the same ground out
  again on the CPU (the shader's noise uses an integer hash, so the two agree to the pixel) and surveys it every
  half second on a worker thread, carrying the figures along as the ground drifts. It stays a backdrop: awake, it
  is only a little brighter than the boot splash's map. The whole sheet leans a few pixels after the cursor, and
  a click sends a faint ring out across it. The view pans slowly to the right over the sheet (the ground, its
  grid and its figures drift left, and new ground is surveyed in from the right), and clouds drift over it,
  nearer than the ground: they slide faster, lean further after the cursor and cast soft shadows. On the
  title and the menu the map is at work: every 11 s a band of interference races across the screen in about
  a second (the map in it torn into rows shifted sideways, static, rows dropping out, a cyan and magenta
  fringe), and what it passes over turns up for nine seconds before fading: a contact (a hostile frame, a ring as it's found, its grid square bracketed and its
  six-figure grid reference), a friendly unit moving off along a dashed track, or an axis of advance pencilled
  in to a named objective. It's all a pure function of the map's clock, so it repeats exactly in screenshots,
  and none of it shows over a battle or on the loading screen. Every copy shares one clock, cursor and survey,
  so the title, the menu and the loading screen hand over to each other without a seam.
- **Themes** (Settings > Interface), each named for what a soldier looks at the war through: Field Brass (the
  original), Night Vision (phosphor greens), Thermal (an ironbow of violet, red, orange and white-hot), Arctic
  (ice and intelligence blues) and Dusk (violet and rose). A theme sets the accent, the text, the panels and the
  six colours the map's contours turn through; the colours that mean something (good, bad, warning, intel) stay
  the same in all of them. It changes live: the interface recolours at once and the map's colours flow into the
  new ones over a second or so.
- **Signal** ([UI.md](UI.md)): the interface is a battle management display laid onto the scene. The HUD sits
  on the battlefield over scrims that darken toward the screen's edges, with no boxes: 1 px rules under rows and
  corner ticks where a region needs marking, everything square. Names and labels are condensed capitals, every
  figure and code is mono (`SUP 2115 +230/M`, `PINNED Â· TO SPT D4`, `T+04:31`, `RDY`), and prose is kept for
  sentences. One accent colour marks what's selected, active or primary. Short choices in the settings are rows
  of segments, amounts are counted bars, keys are drawn as key boxes. Things cut, type on, count or flicker
  rather than glide or glow, and Settings > Interface > Reduce motion makes all of it cut.
- In a battle, the map comes back see-through behind the Esc menu, the help, the settings and the end of the
  battle (where a wave from the middle of the screen wakes it), with the battlefield showing through it.
- Boot splash and title: the splash is the title's first frame (the map asleep under the emblem and the name).
  A wave runs out of the emblem's dot, wakes the map and lights the letters as it passes; then the title rises
  away and the menu glides in on the same map. A click or a key skips it. Only the scripts the title and the
  menu need compile before the splash gives way: the rest of the game (`World` and everything it reaches)
  compiles on a worker thread while the title plays (`scripts/game_scripts.gd`), and a battle or the Field
  Manual wanted before it's done waits for it. The title menu builds the server browser, lobby, host setup and account form on first use.
  The battle HUD does the same for the Field Manual, statistics, Settings and the controls reference, keeping each for later visits. Settings builds each tab when first selected.
- Main menu: grouped entries in capitals, each with a square marker that lights while its panel is open and a
  line saying what it does beside the one under the cursor, and a New Operation panel to pick a side (Coalition,
  Rebels or Observe, with each side's doctrine as a line of codes) and the time of day as one row of segments.
- Loading screen before each battle: the operation's name, then mission, side, area and conditions as label and
  code rows, a field note under a rule and the build's stages as a row of counted steps, over the map with a survey beam sweeping across it and the view closing in on the ground.
  It holds while the first frames compile behind it, then dives into the map as the battlefield fades up.
- **Shared allied command:** every player can select and order any squad, vehicle or individual soldier on
  their side, regardless of who recruited it. Click, drag-select, control groups and the order-of-battle list
  all use the same allied selection. Other commanders' current selections still show in their colours;
  these are coordination cues, not ownership locks. Enemy and neutral troops cannot be commanded, and
  observers can inspect but cannot issue orders. A human order takes an AI-controlled unit out of the
  strategic AI's allocation so it does not overwrite the player's orders. Orders between human allies leave
  recruitment attribution intact. Construction can assign an allied engineer, and tunnel orders move allied
  passengers, without requiring the issuing commander to own them. Supply convoys and supply helicopters
  continue their automatic routes rather than taking troop orders.
- **A quiet command display.** Orders are given, acknowledged and then left to the men: a new order draws its
  path and its tag on the ground for a couple of seconds (`Hud.ACK_SECS`) and the squad answers on the command
  net, then it goes out of sight. A unit's orders show again while it is selected or while the hand is over it
  (`Hud.focus_sid`: the unit on the ground, its symbol on the map, or its row in the order of battle); the tactical
  map (Tab) and the Orders map layer show everyone's. Speech bubbles are capped at the few that matter (a man hit, then shouts, then the
  radio, then banter, the nearest the middle first). The left column (the order of battle and the fire missions)
  steps back while the cursor is out on the battlefield and comes up as it goes to it (Settings > Interface >
  Quiet side panels). Finished mission objectives fold into one line (3 DONE) after a few seconds.
- **Selection and hover marks** (`unit_marks.gd`): a selected man has a thin accent ring at his feet and a
  selected vehicle four accent corner ticks round its hull, lying on the ground and tilted to its slope. Their lines
  never get thinner than two pixels, so a selection reads from the command height as well as beside the men. The
  squad or vehicle under the hand (on the ground, its symbol on the map or its row in the order of battle) gets the
  same marks, lighter and in the text colour, or in the enemy's colour for an enemy in sight; they flicker on as the
  hand arrives. Nothing the fog of war hides is marked. Where a building, a tree or a hull stands in front of a mark,
  a faint copy shows through it, so a squad behind a house is still found. Two draws for any selection, view only.
- **Hover cards** (`hud_pointer_overlay.gd`): the hand over a squad shows its card by the cursor: callsign and
  type, a pip per man and how many are fit to fight, its nerve, its ammunition, whether the XO has it, what it was
  told to do and what it's doing about it, and the man under the cursor (name, role, health, what he's doing).
  A vehicle's card has its role, hull, who's aboard and what it's doing. An enemy squad shows only what can be
  seen of it.
- **The command net** (`hud_radio.gd`): what comes over the radio - the XO's reports, the mission's traffic,
  another commander's orders - is heard one transmission at a time as a subtitle low in the middle of the screen,
  opened by a burst of squelch, typed on and held while it's read, rather than piled in the corner with the
  alerts. Squads and vehicles answer the orders you give them on it, in their element's words ("Moving to D8,
  out.", "Inbound to D8.", "Under way to D8."). Everything said stays in the message history (L).
- **Notifications** (top right): three lines at most, and briefly. The same news again (another lorry lost,
  another strongpoint knocked down) updates its line and counts (x3) instead of stacking up; routine news (a
  squad trained, a building finished) passes quickest and faintest; a warning outlasts newer routine lines.
- **Order of battle** (O): every unit down the left, grouped by where it fights: infantry, support teams, then
  land, air and sea vehicles, each with its symbol, callsign and a pip per man. A row says what the unit was told
  to do (MOV D8, DEF E4, where an attack has got to) only while it's selected or under the hand; otherwise it
  speaks up only when the unit needs its commander (ROUTING, PINNED, LOW AMMO, CONTACT; IMMOBILISED, ENGAGING
  for vehicles). Click to select and look at it, Shift+click to add, double-click to zoom in; click a heading
  (Air, Sea...) for every unit under it. Observers see both sides.
- **Map layers** (the column beside the minimap): unit symbols at any zoom, orders and attack plans for all your
  units (off by default: see above), intelligence (where the enemy was last seen and how long ago), the fog of war, weapon ranges of the
  selection, soldier labels. **Tactical map** (Tab): the battlefield dims under the symbols and contacts, with the
  A-H / 1-8 grid on the ground, and every order and plan: the planning board, where the battlefield view keeps them out of sight.
- **The doctrine tree** (Y, or the Research Post's card; `hud_doctrine.gd`): research as a tree of four branches,
  land, air, sea and the infantry's kit, each a few steps deep, joined by rules to what each step needs. Every step
  shows what it costs and takes, what it unlocks, and whether it's done, under way (how far), ready (lit) or still
  locked (and by what). Click a lit step to queue it at the Research Post with the shortest queue. See Research,
  under The systems.
- **Battle statistics and the after-action report** (`battle_stats.gd`, `stats_panel.gd`). The host keeps a record of
  the battle and credits everything to the commander whose unit did it (a player, or a side's AI): the man who last
  hurt a soldier gets the kill even if he bleeds out later, fire support and mines count for whoever called or laid
  them, and the men killed in a burning vehicle for whoever knocked it out. Hold **Tab** (or Esc > Battle
  Statistics) for your side's figures so far; the enemy's are classified until the end, when the after-action
  report shows everything, in four tabs:
  - **Summary**: the two sides head to head (killed, wounded, lost, captured, vehicles, buildings, the supply value
    destroyed, accuracy, prisoners, FOBs and towns taken, wounded saved, supply delivered and spent, units fielded, fire
    missions), honours (most valuable, most effective, marksman, tank hunter...) and the soldiers who stood out.
  - **Commanders**: every player and AI with a **rating** out of 100 - 60% the exchange (supply value destroyed
    against lost, on a log scale: 4:1 is as good as it gets), 20% marksmanship and 20% their share of their side's
    fight - and a score, kills, losses, vehicles, accuracy, supply spent and units fielded. Click one for the
    breakdown: how the rating was made, and everything they did in combat, lost and spent.
  - **Units**: every squad and vehicle, with its commander, kills, losses, strength, time in action and fate.
  - **Timeline**: men in the field, vehicles, enemy killed and supply in hand over the battle, with FOBs built,
    taken and wrecked, vehicles lost and fire missions marked along the bottom; hover for the figures at any moment.
- **How it moves** (`ui_fx.gd`, `end_banner.gd`). The end of a battle is a moment: the battlefield drains of colour
  and goes soft (red for a defeat), the camera eases back, a band opens across the screen and VICTORY or DEFEAT
  slams into it with a hit and a glint, your rating fills its bar and its word lands, then the report rises into
  place (click to skip). Every tab comes in row by row on cut-cornered glass: numbers count up with a tick, the
  head-to-head bars open out from the middle, rating dials and bars fill, honours land one at a time as medals
  with a sweep of light, and the timeline's lines draw themselves across. It has sounds of its
  own: a whoosh, the ticks, the impact, the medal chime. The menu's account card, Service Record and sign-in
  share the look.
- A selected squad shows each man's watch sector as a faint wedge on the ground, so you can see its all-round
  cover and any gap. An attack that goes firm against a stronger enemy raises an alert with its grid reference
  so you can send fires or reinforcements.
- Attack plans are drawn on the map: the objective with the current phase, the support-by-fire position with
  its fire converging on the objective, the assault route out to the flank and in. The squad card shows the
  phase as a PLAN > MOVE > ASSAULT > SECURE stepper.
- What you see over the troops depends on how far out you are:
  - **Close up** (the men): each soldier's name, an icon and what he's doing; speech bubbles (light for banter,
    dark for shouts, red for casualty calls, green for the radio); a line between men dealing with each other
    (two chatting, a medic and his patient, a guard and his prisoner); sergeant's chevrons on squad leaders, and
    when a leader shouts an order you see it go out to his men.
  - **Mid zoom** (the fire teams): no names, an icon over each man doing something worth knowing (firing,
    suppressed, pinned, reloading, wounded, treating, building, manning a gun, out of ammo, surrendering,
    chatting) and the combat shouts cut short.
  - **Zoomed out** (the squads): a NATO unit symbol per squad and vehicle (rectangle friendly, diamond hostile;
    X infantry, oval armour, both for mechanised, MG / AT / MORT / ENG tags) with a badge for its orders, a pip
    per man (white standing, red down), a burst when it's in contact and its callsign. Orders are drawn on the
    ground: dashed arrows for moves and withdrawals, a bold axis of advance and an objective ring for assaults,
    a defended arc for positions to hold.
  - **Orders coming down**: when the commander (you or the AI) gives a squad an order, it's seen leaving HQ and
    reaching the squad, the symbol pulses, the full route draws itself in and the order shows under the symbol
    ("ASSAULT D7"); closer in, it's heard over the squad leader's radio ("Six: assault D7.") before he
    acknowledges. Squads that bunch up spread their symbols out with a leader line to where they really are.
- The squad panel shows each selected squad's symbol, callsign, type and strength; the minimap carries the same
  symbols and the A-H / 1-8 grid the radio uses. FOB and HQ names are drawn over everything.
- **The camera** (`rts_camera.gd`) orbits a point on the ground and takes the controls players bring from other
  RTS games. The wheel zooms toward whatever is under the cursor and keeps it there. Middle-drag turns and tilts,
  Alt+middle-drag grabs the map like a sheet of paper (a setting swaps them), Page Up / Down tilt. The pitch comes
  from the zoom, low and level close in and steep from high up, and the player's tilt is added to it; close in it
  stops before the lens goes into the hedges. Keyboard and edge panning ease in and out, and Shift pans faster.
  On a Mac's trackpad (which scrolls in gestures, not wheel clicks) two fingers grab the map at the middle of the
  screen, a pinch zooms toward the fingers, and Option + two fingers turn and tilt; a setting, shown only on a
  Mac, makes two fingers zoom instead, for a Magic Mouse.
  Jumps (the last alert, a base, a group, a unit in the order of battle, a saved view) glide rather than cut.
  Backspace turns back to the heading the battle started on, Ctrl+F follows the selection until you pan away,
  and Ctrl+F5..F8 save views that F5..F8 glide back to. Select one vehicle, building or individual soldier and press F10 to cycle its views. Each has behind and aerial views. Vehicle models can also offer tracks or wheels, barrel, roof gun and engine deck. Rotorcraft offer a cabin-side view. Sling-capable helicopters offer a wide view of the lift and a cargo-door view looking down at the load. The stern-quarter view looks past a boat's cabin with the horizon level as the hull rolls. On the patrol ship, Bridge roof looks down past the port rail as boats come alongside. Boats also offer bow and waterline views. On a RHIB the starboard camera looks forward past the console. The Helm view rides behind the driverâ€™s right shoulder as he sits at the controls. Escape returns to command with the object still selected.
- **The minimap** (`hud_minimap.gd`): the ground, water, roads (main roads light with a dark edge, supply
  tracks thinner), woods and every house's footprint (light while its roof stands, dark once it's a ruin) are
  baked into a texture. Over it go the fog of war (darker where your side can't see), every man you can see as a
  dot (allies brightest, the selection white), vehicles by their map symbols, where the enemy was last seen, aircraft
  overhead (yours with the ground they can see), bases, objectives and alerts, each town as a flag in its holder's
  colour inside the ring of ground that takes it (with how far a capture has got round the ring), and an orange
  ring pulsing wherever men are firing. The camera's view is a lit wedge with a line back to where the camera stands, and a compass needle
  shows where north lies in the view (click it to square up). Hovering gives the grid square under the cursor.
  Three sizes, and it can turn with the camera so the way you face is always up (Settings > Interface).
  Building destruction is painted across several frames, keeping the previous map visible while it updates;
  moving units, selection and minimap controls continue to update normally. Its map, fighting,
  unit and co-op layers take turns refreshing across four frames, while the camera wedge and pointer
  refresh each frame. Rotating or resizing refreshes all layers together to keep their positions aligned.
  In co-op each other commander's view is a wedge in their colour with their initial at their camera, with
  their cursor, rings round what they've selected, their pings and sketches.
- **Interface scale** (Settings > Interface): the interface grows with the window, so at 100% it takes the same
  share of the screen at any resolution (1.35x at 1080p, 1.8x at 1440p, 2.7x at 4K), and the slider scales it
  from there up to the largest that still fits the window (2x in a 1080p window, 2.7x at 1440p). Text is
  rasterised at the size it's drawn, and the map symbols are re-drawn at a higher resolution on a big scale, so
  both stay sharp. On a narrow screen the command card drops to three columns, the minimap shrinks to leave room
  for the support buttons, notifications stop above the command card, the observer bar moves to the bottom right,
  the squad card's attack stepper goes under its orders, and the settings, controls and Field Manual fit the
  screen and scroll. The windowed size picked in Settings > Display is the one the game opens at (maximised if
  it's too big for the screen), so a bigger window means a bigger interface from the start. The menus (laid out for a full
  1600 x 900) only grow until they fill the window. The scale applies when the slider is let go, so the panel
  doesn't move under the mouse while it's being dragged.

**Vehicles** (`vehicle.gd`, `vehicle_brain.gd`, `vehicle_roster.gd`, `drone.gd`, `projectile.gd`)
- **The core vehicles rebuilt** (`vehicles/models/vm_core.gd`): the M1A2 SEP Abrams, a worn T-55A, Hilux technicals (DShK
  or ZU-23-2 in the bed), the M1151 Humvee, the M2A3 Bradley, the BTR-80, the AH-64D Apache and the UH-60 Black
  Hawk - sloped armour, skirts, sights, stowage, rust and dents, each in its side's camouflage.
- **Sling loads.** Select a lift helicopter and right-click one of your vehicles. A ring marks the load on the ground. The helicopter flies over, hovers, hooks
  it on four strops and a cable, and climbs out with it swinging underneath - then flies it wherever you send
  it (slower with a load on), lowers it until it touches and lets go. The CH-49 Mohawk and the Rebels' Mi-290
  Taru (Lift) carry anything up to an APC (Humvees, technicals, BTRs, AA trucks); the Ghost Hawk and the Orca
  light vehicles only; nothing lifts a tank. A helicopter shot down drops its load - from height, it's
  wrecked. The Cargo door camera follows the suspended hull through turns and looks straight back down
  its original sightline when the helicopter releases the vehicle. The AI uses its lift helicopters to ferry vehicles sitting idle far behind the lines up to its front.
- **Boats and ships** (built at the **Boat Dock**, which goes on the shore of the sea or the river facing open
  water, on your own half of the map). Coalition: the RHIB (six men, fast, unarmed), the Speedboat Minigun
  (armoured riverine craft, 40 mm GMG, a squad aboard) and the **Patrol Ship** (`vehicles/models/vm_ships.gd`, a Mk VI
  with a stabilised 25 mm). Rebels: an armed motorboat (PKM, four men), the Speedboat HMG and the **Gun
  Trawler** (a converted steel fishing boat with a ZU-23-2 on the foredeck). Boats find their way on their own
  grid of open water (shallows only to nose in to a beach; the low bridge stops them), sit in the water at
  their draft, pitch and roll over the swell, lift their bows as they get on the plane, heel into turns and
  throw spray off the bow going hard, and any boat whose bow meets a wave faster than she can lift to it (`VehicleFx.bow_slam`: the sea standing above where she holds her bow, by her weight and speed) throws a sheet out either side and leaves foam round her stem. Each leaves a wake on the water: white water churned up astern in streaks
  that spread and fade into a smooth streak, and the bow wave running out in a V at the Kelvin angle (a wake
  hides with a boat hidden in the fog of war).
  Each boat has a tuned cruise cap, thrust, engine/helm response and turning profile;
  matching riverine hulls share their handling (see [the naval audit](VEHICLE_HANDLING.md#boat-movement-audit)).
  **A boat handles like a boat, not a car** (`BoatHull.tick`, the coxswain in `Coxswain._con`): nothing grips the
  road, so her hull slides through the water - in a hard turn she skids, bow inside the circle she's making
  and stern swinging out, and the skid costs her way. There are no brakes: the water's drag takes her way off,
  hard when she's fast and hardly at all once she's slow, and to stop she goes astern (an RHIB needs some 40 m
  from a fast approach, with larger hulls carrying farther). Her rudder or jets turn her only with water going past them -
  her own way, or the wash of the engines going ahead, which is how she turns from lying stopped - and going
  astern she hardly steers. Engines, helm and hull answer after a moment, a big hull's after a long one, so
  the coxswain starts a turn early, meets her with opposite helm as she comes round, and slows for the bends
  he sees coming as far off as she'd need to; at speed she can't be turned as tight as she can going slow. A
  river carries a boat down with it (it runs south, fastest in mid-stream), and he steers the course she's
  really making, current and skid and all. The Gun Trawler, a deep displacement hull, is the slowest of all to
  answer, needs a wide turn, and heels out of a turn where the planing boats bank into it.
  On an attack a boat fights at a steady speed rather than stop dead for the shot, as a tank would; she lies
  to only to fight it out with an enemy abaft her beam, rather than steam away from it.
  A big hull needs a lot of water to turn round in (the patrol ship's turning circle is over 50 m across):
  coming about for somewhere astern, she goes round towards her course, or the other way, out to sea, when
  the shore's in the way; she backs into a spot not far behind rather than swing out in a loop for it (an
  RHIB, which spins round in her own length, comes about and runs in bow first); and once she's round she
  picks her route up further on instead of going back for its first points. A boat that runs onto the bank
  goes astern off it, swinging her bow round towards her course, and tries again (sent close in by the shore,
  she settles as near as she can get); where her route rounds a point of land she doesn't cut the corner
  over it.
  Men board a boat lying off a beach or bank by wading out to it, and go ashore over the side wherever it stops
  by land at the end of a trip. A boat that's sunk blows up and
  founders: she floods, lists over and goes down by the head or the stern, burning till the water closes over
  the fire, foam boiling up along her as the air comes out, and leaves a rainbowed oil slick with wreckage
  drifting in it; whoever's aboard swims for the nearest bank. Shells landing in the water throw up a column of
  spray and leave a ring of foam spreading on the surface instead of a crater; bullets kick up white spouts.
- **Warships and torpedoes** (`vehicles/sea/warship.gd`, models in `vehicles/models/vm_warships.gd`; the sea branch's top
  steps). Three bigger hulls for each side, scaled down to the battle's sea (a cruiser 66 m, a battleship 92 m)
  with their fittings at full size:
  - **Torpedo Boat** (Coalition: a Norrköping-type fast attack craft with a 40 mm; CSAT: a Shershen with a 30 mm):
    four 533 mm tubes. She fires a spread of two at a ship in reach (35-360 m), aimed at where the target will
    be (`Warship.intercept`), never with a friend in the line or land in the way, then runs home to the dock
    to load again.
  - **Guided-Missile Cruiser** (Ticonderoga / Slava): a 5-inch (130 mm) gun fore and aft that duel other ships
    and shell the shore (a four-round salvo, 50-300 m), missiles against aircraft (radar-guided, out to 320 m),
    a Phalanx/Kashtan that shoots down rockets and shells near her, six torpedoes, and a towed decoy.
  - **Battleship** (an Iowa, modernised / Project 24): three triple 16-inch turrets. A broadside of nine
    shells, 70-380 m, each bursting like a heavy bomb (`ProjectileKind.NAVAL`), the deck guns turning and
    lifting to it in the view; close-in guns and missiles for defence; 8,200 hit points of armour belt.
  A torpedo (`ProjectileKind.TORPEDO`) drops from its tube, runs at 24 m/s two metres down with a thin trail
  of bubbles and foam on the surface over it, and from near where it was set to run its seeker listens for a
  hull in a 40° cone ahead and turns onto her. It strikes any hull across its path, a friend's too, once it is
  clear of its own ship: a column of water beside her and 1,700 damage, enough to sink a torpedo boat or a
  patrol ship outright and break a cruiser's back with three. A cruiser or battleship streams a noisemaker:
  a seeker that hears her may be drawn off by it (vehicle "decoy", 30-40%), and runs on blind. Past 560 m
  it sinks; into the shallows it goes off on the bank. A blast near a big ship is measured to the nearest
  point of her hull, not her middle (`Warship.blast_dist`). Any warship alongside her own side's dock is
  rearmed and repaired (1% every 3 s). The big guns' muzzle blast (`GunFx.naval_blast`: a long flame,
  cordite smoke, a ring blown flat on the sea) and the shells' fall shake the camera near them.
  The AI's navy builds the biggest warship it can afford, a torpedo boat first against an enemy cruiser or
  battleship, sends torpedo boats home to reload, and keeps a cruiser or battleship standing off the coast to
  shell what its side can see ashore. Scenarios: `fleet` (a torpedo action and a bombardment), `navy` (the
  AI's navies alone, each with a dock and the sea branch researched).
- **Driving.** A driver steers for a point some way down the road (pure pursuit: further ahead the faster he
  goes), slows for the bends he can see coming - as fast as the tyres or tracks hold the curve - and brakes to
  stop where he's sent. Wheeled vehicles steer like cars: a real turning circle from their wheelbase and
  steering lock, no turning on the spot, so a truck needs room to turn round. Tracked vehicles skid-steer:
  they pivot where they stand for a sharp turn but turn wider the faster they go. Weight sets how hard they
  accelerate and brake. Each route gets a *turn plan* (as in Company of Heroes 3), made once so it never flips
  between forward and reverse: a spot close behind (the whole route within 15 m) is backed into; further off it
  turns round - a tracked hull pivots, a wheeled one comes round on full lock if that sweep is clear, makes a
  three-point turn (or more legs) where it isn't, and backs along a lane or bridge too narrow to turn in until
  there's room (counter `veh_kturn_leg`). Route corners are rounded to the arc it can drive wherever the arc is
  clear, so it starts a turn before the corner; a spot inside its turning circle, off to the side, is stopped
  short of rather than circled (boats have handling of their own: see above). Two or more ground vehicles
  sent together on a long drive go as a *column*: the one furthest on leads and plans the route, the others
  join it where it passes nearest them and keep a march interval behind whoever's in front, and near the end
  they fan out to their spots from the outside in (counters `convoy`, `convoy_peel`). A vehicle keeps its
  distance behind one going its way, drives round one standing in the road and passes oncoming traffic on
  the right; supply trucks keep to the right-hand side of the road. Rounding a building or a hill it steers
  for the corner and turns there, never for a point of the road it can't drive straight at. A heavy tracked
  hull that catches something turning and moving at once still takes the turn on the spot, or the straight
  move, whichever clears it. Hung up on something, it backs off (pulls forward, if it was backing in) with its
  nose swinging towards its route, tries the other way if that got it nowhere, and plans again. (Trucks are slower on the road than they were, so each load carries more.)
- **Vehicle gun handling.** Old tanks, modern MBTs, IFVs, AA mounts, artillery and aircraft
  have distinct traverse, acceleration and braking profiles ([rates and complete roster audit](VEHICLE_HANDLING.md)).
  Mounted machine guns must traverse onto the bearing before firing. Machine guns, autocannon and AA guns sit in
  cradles of their own that the crew lay on the target: they elevate onto it (twin AA guns climb steeply after
  aircraft, a helicopter's guns depress onto the ground), door guns and hull pintles swing out to it within an arc
  on their own side, a coaxial gun keeps to the main gun's travel, and each round runs the gun back on its cradle
  with a jump at the muzzle. A crew-served gun has its gunner on it (a technical's DShK, a Humvee's .50 in its
  turret, a light vehicle's pintle gun, a boat's bow gun, a Ghost Hawk's door guns): one of the infantry in his
  side's kit, standing behind it (kneeling at a boat's bow, crouched in a helicopter's door) with his hands on its
  grips, turning with it as it's laid; door guns rest pointing out of their doors with the gunner inside. A
  pickup's gunner stands on the bed floor and walks round the pedestal as the gun swings, never off the bed; a
  Humvee's stands in the hatch inside its O-GPK turret, which traverses whole with the gun. Pedestal guns stand
  tall enough to fire forward over the cab. Remote
  weapon stations and turret guns have none. The host sends where each vehicle's guns are laid, so a client (and a solo battle,
  whose view is a client of its own simulation) lays them too, main guns included. Vehicle and gunship shots leave the
  actual model barrels, including separately positioned gunship guns. Tank drivers build into turns. Turrets accelerate into a traverse and brake onto
  the target, holding their world bearing as the hull turns underneath. The gunner holds a steady aim
  for 0.3 seconds before firing, and reacquires when switching targets. Without a target, the turret
  returns forward by the shortest arc (or, ordered to face a way, watches that way).
- **Facing orders for vehicles** (`vehicle_approach.gd`): a move dragged out to set the facing makes ground
  vehicles finish facing that way (`Vehicle.order_face`). How it gets there is weighed once the route is known:
  each way (nose first, or backing along it) is timed (the turn to set off, the drive at forward or reverse
  speed, the turn to the facing at the end) and charged for every metre that shows the side or rear towards the
  facing, scaled by the armour it has. Backing is weighed only for short moves (60 m tracked, 35 m wheeled); under
  3 m it just turns on the spot. A tracked hull pivots to the facing when it stops; a wheeled one, which can't,
  gets a lead-in so its last 12 m run along the facing (or against it, backing in). The crew's own threat
  watching gives way to an ordered facing. While the order is dragged, the cursor shows a broad facing arrow on
  the ground, each vehicle's ghost hull at its stop with the front plate drawn heavy, a dashed route (blue when
  backing) and **Drive in**, **Reverse in** or **Turn in place** (judged on the straight line), and a facing tick
  on each man's cover pip.
- **Crews think for themselves** (`vehicle_brain.gd`): tanks, IFVs, APCs and armed cars have a behaviour tree,
  walked twice a second. *Smoke and back out*: a missile or rocket launched at it, the crew fires its smoke
  dischargers and reverses out of the line of fire, front armour still towards the shooter, then carries on
  with what it was doing. *Front armour to the threat*: halted with enemy armour or anti-tank teams in sight,
  a tracked vehicle swings its hull to face them while the gun stays on target. *Wait for the infantry*: an
  AI tank on an attack that sees rocket teams ahead with none of its own infantry about halts and shoots
  from where it is until they catch up (or pushes on after a while). *Pull back for repairs*: badly damaged,
  the crew takes it back to the nearest FOB to be patched up; a player can send it straight back in.
- **Missile defence** (`missile_defence.gd`). Two things shoot down what's fired at the ground, both run by the
  host from one list of the rounds in flight that either could stop, so a battle with neither costs nothing.
  - **Active protection** is a property of the heaviest tanks (`"aps"` on their roster rows) rather than a step of
    its own on the doctrine tree: the tree already sells protection as the up-armoured variant of a tank, the real
    Merkava IV and Armata are the tanks that carry such systems, and a charge count is one more line of ammunition
    on a vehicle the player already knows. A radar on the turret sees a rocket, recoilless round or guided missile
    about to hit and fires a charge that breaks it up a few metres from the hull (nine times in ten). The Slammer
    UP's Trophy has four charges, covers all round and reaches up to meet a diving missile, and takes a second and
    a half to bring the next charge up. The Angara's Afghanit has six in tubes under the turret and reloads faster,
    but they point where the turret points: nothing covers the rear third, and a missile diving on the roof comes
    in over them. Neither can do anything about a tank gun's shot, which is too fast and too heavy; a second
    rocket close behind the first arrives while the launcher reloads; and an empty tray stops nothing until an
    ammo truck refills it. The burst throws its fragments outwards, so men standing within five metres on that
    side are hit: infantry keep clear of a tank that's being shot at. The charges show on the vehicle's order bar
    like its other ammunition.
  - **Gun trucks** (the HEMTT Praetorian and the Tempest Kashtan, `"cram"` on their rows) watch the sky over a
    60 m dome, about a platoon position or a FOB. Halted, each tracks the mortar bombs, shells, Grad rockets and
    missiles that are going to land inside it, whoever fired them and whether they came from a tube on the map or
    a called-in barrage, takes the one that will land soonest and fires a burst at it: a kill bursts the round in
    the air, harmlessly (seven bursts in ten for the Praetorian, eight for the Kashtan, less against a fast
    direct-fire rocket). One burst every 0.7 s (0.85 for the Kashtan) is plenty for a mortar section and not
    nearly enough for a rocket ripple, most of which lands; thirty bursts (twenty-six) empty the magazine in one
    heavy bombardment, and an ammo truck refills it. A truck on the move can't engage. The same gun fires at
    aircraft and at men and light vehicles in the open, as any anti-aircraft cannon does.
  - The AI commander buys a gun truck once the enemy's shells have been landing on its side (more readily the
    more have), keeps it with the trucks at the forward FOB, and sends an empty one to park by an ammo truck. It
    counts the enemy's protected tanks and trains that many more missile teams, since one launcher no longer
    kills one tank.
  - Counters: `aps_shot`, `aps_intercept`, `aps_miss`, `aps_leak_reload` / `_empty` / `_arc` / `_top` / `_close`,
    `aps_frag_hit`, `aps_rearmed`; `cram_burst`, `cram_intercept`, `cram_miss`, `cram_leak`, `cram_rearmed`,
    `ai_cram_rearm`. `FL_DEBUG_APS=1` prints each round a protected tank sees and what it made of it.
- **The Arma 3 garage.** Alongside the original vehicles, both sides field Arma 3's (`vehicle_roster.gd`), each
  modelled on the real vehicle Arma's is based on:
  - Coalition, NATO: Hunter (M-ATV, unarmed / HMG / GMG), Prowler (DAGOR, unarmed / HMG / AT), AMV-7 Marshall
    (Patria AMV, 40 mm), Rhino MGS and MGS UP (Rooikat, 120 mm), M2A1 Slammer and M2A4 Slammer UP (Merkava IV,
    carries a fire team), IFV-6c Panther (Namer), CRV-6e Bobcat (repair), IFV-6a Cheetah (twin 35 mm + missiles),
    M4 Scorcher (155 mm), M5 Sandstorm (rockets), MIM-145 Defender (missile truck), HEMTT transport / ammo / repair / medical, HEMTT Praetorian
    (Centurion C-RAM: a 20 mm rotary gun and its radar on the flatbed), UGV Stomper, and the
    AH-9 Pawnee, MH-9 Hummingbird, UH-80 Ghost Hawk (and stub wings), CH-67 Huron, AH-99 Blackfoot, MQ-12 Falcon and
    AR-2 Darter at the Helipad.
  - Coalition, AAF (the allied army): Strider (Fennek), AFV-4 Gorgon (Pandur II), FV-720 Mora (Warrior), MBT-52
    Kuma (Leopard 2), AWC Nyx autocannon / AT / AA / recon (Wiesel), Zamak ammo and medical trucks, CH-49 Mohawk
    and WY-55 Hellcat.
  - Coalition, US Army (`VmUsArmy`, beside the core roster's Abrams, Bradley and HMMWV): M1278 JLTV (CROWS .50, a
    fire team), M1126 Stryker ICV (M151 .50, a rifle squad, ceramic tiles), M1296 Stryker Dragoon (MCT-30 30 mm)
    and M1A2 SEPv3 Abrams (Trophy active protection).
  - Rebels, Russian Army (`VmRussia`, plain protective green, tactical numbers only): Tigr-M (Kord), BTR-82A
    (BTR-80 hull, BPPU 30 mm), BMP-3 (100 mm gun-launcher firing missiles, coaxial 30 mm), T-72B3M (Kontakt-5,
    Sosna-U) and T-90M (Relikt, Kalina, slat cages).
  - Rebels, FIA and Syndikat: Offroad (unarmed / HMG / AT / repair), MB 4WD LMG and AT, Quadbike, Truck, Van
    transport and ambulance, Zamak transport / repair / MRL, and a stolen M900.
  - Rebels, CSAT-supplied: Ifrit (Karatel, unarmed / HMG / GMG), Qilin (LSV, unarmed / minigun / AT), MSE-3 Marid,
    BTR-K Kamysh, T-100 Varsuk, T-100X Futura (railgun), T-140 Angara and T-140K, ZSU-39 Tigris, 2S9 Sochor,
    Tempest transport / ammo / medical / repair, Tempest Kashtan (Pantsir's twin 30 mm), S-750 Rhea (missile truck), Mi-48 Kajman, PO-30 Orca (and armed), Mi-290 Taru, AR-2 Tayran,
    KH-3A Fenghuang.
- **The doctrine tree** (`Defs.UPGRADES`, the Research Post, Y). Light vehicles, trucks, transport helicopters,
  small drones and light boats are there from the start; everything else is unlocked by one step of the side's
  tree, and every vehicle the Factory, the Helipad and the Dock can build is on it (the economy test checks).
  - Land. Coalition: Mechanised Infantry (IFVs and carriers: IFV, Marshall, Gorgon, Mora, Panther, Nyx
    autocannon and recon, Prowler AT, Bobcat, Stryker ICV and Dragoon), then Armoured Warfare (the tanks and tank destroyers) and Air
    Defence (Cheetah, Nyx AA); after those, Fire Support (Scorcher, Sandstorm, HEMTT Praetorian), Urban Armour
    Packages (Slammer UP and M1A2 SEPv3 with their active protection, Rhino UP) Unmanned Ground Vehicles (Stomper) and Area Air Defence (Defender). Rebels: Foreign Advisers (BTR, Marid, Kamysh, Qilin AT, BTR-82A, BMP-3) and
    Workshop Rockets (Zamak MRL); then Armour Shipments (the old tank, Varsuk, T-72B3M) and Air Defence (Tigris); then the
    Expeditionary Corps (Angara, Angara K, Futura, Sochor, Tempest Kashtan, T-90M) and Area Air Defence (Rhea). Last, each
    side's special weapons step (Nuclear Release / CSAT Special Weapons) puts its tactical nuclear strike on call.
  - Air: Army Aviation (Pawnee, Ghost Hawk, Hellcat), then Attack Aviation (the gunship, Blackfoot, the stub-wing
    Ghost Hawk) and Unmanned Aircraft (Falcon); the Rebels' Armed Helicopters (armed Orca), then CSAT Attack
    Aviation (Kajman) and the Drone Programme (Fenghuang).
  - Sea: Riverine Squadron (the armed SURC), then Coastal Patrol (the patrol ship), Torpedo Boats, Cruisers and
    Battleships; the Rebels' Gunboats (gun trawler), then CSAT Riverine Craft, and CSAT's own torpedo boats,
    cruisers and battleships.
  - Infantry: Body Armor and Grenade Pouches, then Field Medicine and Optics, and for the Rebels FPV Warheads and
    Deep Tunnels after those.
  A step needs the one before it in its branch, and a side may run as many Research Posts as it can pay for, a
  queue of four at each. The AI commander works through the infantry's kit and the land branch as they come due,
  and the air and sea branches once it has a Helipad or a Dock to use them. The Factory and Helipad pages list long
  rosters by category (Light, Armour, Fire support, Logistics, Air) with how many of each are unlocked, and a
  locked vehicle says which step it needs.
- **What they do:** ATGMs at armour and bunkers, homing SAMs at anything flying; self-propelled guns and rocket
  launchers halt, lay the barrel or raise the launcher and fire salvos at spotted enemies (or on a fire mission:
  F); repair, ammunition and medical vehicles look after everything parked near them; troop helicopters fly
  their squad in, find clear ground, land, unload and fly home; drones circle where they're sent spotting for
  their side (the armed ones fire missiles); recon vehicles see further. New weapons: 40 mm grenade machine
  guns, 20/30/40 mm cannon, twin 35 mm, miniguns, each with its own sound; main guns by the vehicle (125 mm,
  120 mm, a railgun, recoilless rifles).
- **Rotorcraft flight.** Attack, transport and supply helicopters share a flight model (`helicopter_flight.gd`)
  that flies the way a real one does: the pilot tilts the rotor and the tilt is what accelerates her, so the nose
  dips before she gathers speed and comes up into a flare before she slows, and the cyclic only moves so fast (a
  big lifter answers slowly, a scout snaps round). Parasite drag keeps the nose a few degrees down in cruise, more
  with a load on the cable. In forward flight the nose stays on the flight path and turns are banked arcs, slower
  and tighter for a sharp one; a reversal at speed is flown as a decelerating turn. Near the hover she can pedal
  turn and side-step, but only at a walking pace sideways or backwards. Climbs are best with forward speed, and a
  slow descent is kept under about 2 m/s, out of the rotor's own downwash. Each flight follows a profile: the rotor
  winds up before lift-off, she lifts into a hover check a couple of metres up, then noses over and climbs away as
  speed builds (never racing along just over the ground); she cruises 16 m above the highest ground ahead, then
  comes down a 12-degree glide path, slowing all the way, into a low hover over the spot and sets down gently. No
  big flare close to the ground, where the tail would strike. Sling loads hang as a pendulum: they lag on
  acceleration, swing forward in the flare and trail in the airflow; the load is lowered from a hover and let go
  once it has stopped swinging. Gunships fly to their firing position nose first, then hold the nose on the target
  and side-step round it. Stop holds a transport in the air without dropping its load; a new move resumes the
  flight, even during a landing. On the ground the rotor stays at flight speed while she's busy and idles down when
  she's been sitting with nothing to do. The host simulates flight and sends pitch, bank and the rotor's state
  with its snapshots; clients draw the rest: a hovering helicopter's slight nose-up, one-side-low hang and gentle
  wander, the rotor's beat following its speed and slapping louder under load, and the downwash throwing a ring
  of dust (spray over water) when she's low. Four shaded straps follow the suspended vehicle. Its wheels and tracks stop spinning in the air.
  Drones and ground vehicles keep their own movement.
- **Shot down.** A helicopter destroyed in the air falls rather than vanishing. With the tail rotor or controls
  gone (or too low to settle) she winds up into a spin against the rotor's torque and corkscrews in, still carrying
  her speed; with only the engines gone she autorotates, gliding steeply nose-down and flaring into a heavy landing.
  Where she hits, her fuel goes up (blast damage, a crater and fire, credited to whoever shot her down), how hard
  she hit decides who aboard walks away, and she burns out where she lies, the fire spreading from her engines (see
  wrecks, below): rolled on her side with her nose dug in after a spin-in, slumped on her belly after a heavy
  landing. Her blades are broken (stubs at the hub, snapped and bent into the ground, some flung clear), the tail
  rotor is usually gone, and broken blade and torn panels lie strewn round her. Over deep water she ditches and sinks. The kill, its stats and the messages count at the moment she's hit.
- **Boarding:** select infantry and right-click your truck, APC, Slammer or a landed helicopter: they climb in
  (as many as fit) and ride until they dismount or it arrives.
- **Fast-roping.** A troop helicopter with men aboard needn't land to let them out. Select her, press Shift+U (or
  Fast-rope on the command card) and click a spot: she flies there, comes to a hover 12 m up, and two ropes are
  kicked out, one from each cabin door. The men slide down a pair at a time, the next pair following about a
  second behind so two at most share a rope, and a squad is on the ground within several seconds. The first of
  them down hold the foot of the ropes for the rest; then the ropes are cast off and she flies home (or stays
  where the player sends her). No clear ground is needed, only somewhere to stand at the bottom, so it puts men
  into a walled yard, a street or a wood where she could never set down; a click on a roof or in water brings
  them down on the nearest ground beside it (men go down to the ground only, not onto rooftops). The price is
  the hover: she hangs still over the spot the whole time. Ordered away or told to stop mid-rope, nobody else
  leaves the cabin, the pilot holds until the men already on the ropes are down, and the rest stay aboard. Shot
  down mid-rope, the men on the ropes fall from wherever they'd got to (a couple of metres is a hard landing,
  from the top it puts a man down) and those still aboard go in with her. A man hit on the rope lets go. The
  AI commander's troop helicopters rope their sections in 60 m short of the objective when they join an attack,
  rather than land beside it, and the men assault from the foot of the ropes; at its own bases they land as
  before. The host moves the men; clients see them come down from their replicated positions and draw the ropes
  from a count sent with the helicopter's properties (`FastRope`; counters
  `fast_rope_start`, `fast_roped`, `fast_rope_fell`, `ai_fast_rope`). A man on the rope is `Soldier.Act.ROPE`,
  with a pose of his own (hands on the rope, boots clamped round it, rifle slung). The ropes are view only
  (`FastRopeView`): each runs out under its own weight, hangs from a bar over the door as a
  curve pinned at the bar, at the hands and boots of each man on it and at the ground, bowed and swaying where
  it is slack and straight where it carries a man, with 3 m of tail curled on the ground; cast off, it falls,
  lies where it fell for a few seconds and goes.
- Tanks smash through walls, trees and cars. The tracks and hull corners break house walls on contact, bringing down the roof and leaving a path across the slab. Solid bridge parapets and headquarters buildings stop the hull. Small arms ricochet off them. Frontal rockets can bounce,
  and a blown track leaves the tank stranded until engineers repair it. Destroyed vehicles become wrecks you can use as cover.
  A hit that leaves a vehicle under a quarter of its strength may set it **on fire** (`VehicleFire`):
  likelier the harder the hit and the thinner the armour (a truck or technical readily, a tank seldom). Men riding in
  the back pile out at once, and the fire eats the hull - about a quarter of its strength in half a minute - until it
  brews up or is put out: the crew fights it with hand extinguishers (sometimes in time), a modern IFV's or tank's
  automatic system floods the engine bay a second after it starts and most often has it out (one charge), and
  engineers or a repair truck put it out before mending anything. Only a hull that's burning shows flames; one badly
  hurt but not alight pours smoke (counters `vehicle_fire`, `vehicle_fire_out_*`, `vehicle_burnt_out`).
  A vehicle standing in a fire's heat (`Vehicle.scorch`, from `Fires`: burning grass round it, a burning house or a
  wreck brewing up beside it) can catch too: a soft skin readily, its paint and tyres burning meanwhile; light armour
  seldom; a tank drives through a grass fire unharmed (counter `vehicle_fire_caught`).
  A destroyed vehicle burns out: over the best part of a minute the fire spreads across the hull from where it took
  hold (the engine deck, a helicopter's engines), leaving charred black steel, the paint burnt to a pale grey film
  where it burnt hottest, rust running down the sides, soot streaks and ash on the tops, with a few islands of
  blistered paint; while it burns the steel round the heart of the fire is red hot, dull red in broad patches that
  breathe as the flames shift and orange where it burns hottest, with the cracks in the char brighter still, fading to
  black as the fire dies. Tyres and canvas burn away and a wheeled hull settles on
  its rims, the grass is burnt flat and the ground blackened a couple of metres out all round it, and torn-off pieces
  lie round it. A tank or IFV whose ammunition goes up (more likely the harder it was hit) has its turret blown clean
  off: it rises through a 1.6-second arc and settles for 0.7 seconds a few metres away, upside down, on its side
  or dug in, its gun bent, a black hole where it sat. This visual motion uses the battle clock and recorded
  destruction time, so late model builds and replay seeks reconstruct the same pose. The seeded resting pose
  remains authoritative; the animation adds no rigid-body simulation. Replay validation covers the conditional
  wreck paint, turret and skirt fields.
- Coalition: battle tank, **IFV** (tracked, 25 mm with airburst rounds, carries a four-man fire team), **Humvee**
  (.50 cal), supply helicopter, **attack helicopter** (circles its target with a 30 mm chain gun firing explosive
  rounds, plus rocket salvos that ripple off the pods left and right in turn, about an eighth of a second apart,
  as the pilot holds the trigger: `RocketPods.salvo`, each rocket's aim settled as the salvo starts).
- Rebels: old tank, **BTR** (eight-wheeled APC, 14.5 mm, carries a fighter cell), technical, **AA technical** (twin
  23 mm that tears helicopters and drones apart), FPV operators with kamikaze drones, RPG teams.
- **Mechanised infantry**: IFVs and BTRs come off the line loaded. The troops ride inside and dismount when the
  vehicle arrives, when the enemy is close on an attack-move, when it's badly hit, or on the Dismount button. If
  it's destroyed with them inside, the survivors scramble out of the wreck, most of them hurt. The command card
  can drop only some of them (`Vehicle.dismount(n, sid)`): half the men aboard (the last in, so a squad's leader
  stays with its main body), or one squad of several. The rest stay aboard (`keep_aboard`) until dismounted too,
  or until the vehicle is moved on and stops again; badly hit, everyone bails out regardless.
- Armour classes: soft-skinned pickups and trucks bleed from rifle fire; light armour (Humvee, helicopters) shrugs
  it off and needs .50 cals, cannons, AA or rockets; tanks only fear anti-tank weapons.
- **Air defence** (`air_defence.gd`). Three layers, each with its own missile, and what the aircraft do about them:
  - *Gun vehicles* (Cheetah, Tigris, Nyx AA, the ZU-23 truck): cannon to about 110 m, and on the first three a
    heat-seeking missile to 160 m.
  - *Shoulder-fired teams* (`aa_team`: an AA Specialist with three Titan AA missiles and a rifleman; `igla_team`:
    an Igla Gunner and a fighter; from the Barracks, 90 and 80 supplies): a heat-seeker good for 18 to 120 m, a
    second and a half to shoulder and lock, thirteen to reload. The gunner looks for aircraft and nothing else
    (`Soldier._try_manpads`): he never fires it at the ground, fights with his rifle the rest of the time, and
    draws more missiles from an ammunition truck or a FOB.
  - *Missile trucks* (the Coalition's **MIM-145 Defender** on a HEMTT, CSAT's **S-750 Rhea** on a Tempest; Factory,
    tier 3, the doctrine step Area Air Defence after Air Defence): four radar-guided missiles reaching from 60 to
    300 m, fourteen seconds apart, rearmed by an ammunition truck. The truck has no armour and no other weapon,
    and can't fire on the move: it must have stood still for five seconds, when the launcher comes up off the deck.
    Its radar reaches 320 m and shows its side every helicopter and drone inside that the ground doesn't hide
    (aircraft only: `Vehicle.radar_mask`), so it engages without anyone having eyes on the target. A quadcopter is
    too small for any missile; the guns deal with those.
  - *How a missile leaves* (`AirDefence.MISSILES`: "len", "dia", "eject", "ignite", "ramp"; `Vehicle.pack_mouth`,
    `Projectile._sam`, `_build_missile`, `_burning`). Each is drawn at the size of the round it's modelled on and
    launched the way that round is. The Defender's (an AIM-120 out of a NASAMS canister, 3.66 m by 178 mm) is a
    hot launch: the motor lights in the canister and blows out of its back onto the blast plate, the missile comes
    out of the mouth slowly on a small flame that grows to the full plume over a third of a second, and it flies
    straight until it has the speed for its fins to bite, then comes round onto the target. The Rhea's (the Tor's
    9M331, 2.9 m by 235 mm) is a cold launch: a gas charge throws it out of its tube dark and silent, it coasts for
    half a second, and the motor lights with a flash a dozen metres up. A shoulder-fired missile (Stinger, Igla:
    1.5 m by 70 mm) is kicked out of the tube by its launch motor and lights its flight motor a few metres clear of
    the gunner. Until its motor is alight a missile neither steers nor climbs; the truck's pack is up before it
    fires (it starts to rise two seconds before the truck is ready), and the missile leaves from its mouth.
  - *Flares.* Aircraft with dispensers (the Blackfoot and the Kajman carry three salvoes, the Attack Helicopter two; the A-10 and
    Wipeout three; the AC-130 and Blackfish four) pop a salvo when a missile is launched at them: a fan of burning
    pellets falling away behind (`Fx.DECOYS`): white-hot, stopped by the air within a second or two and sinking as they
    burn, each laying a rope of dense white smoke along its path that hangs and drifts for a quarter of a minute
    (`GunFx.decoys`, smoke puffs born along the spark's own path, `GunFx.drag_at`). A salvo burns for two and a half seconds and each heat-seeker
    launched meanwhile has a chance to go for it instead (six in ten for a shoulder-fired missile, five in ten for
    a gun vehicle's), flying at the flares and bursting there. A radar-guided missile takes no notice. The
    transports, the light helicopters, the jets and the Xi'an carry none; a helicopter's load is replaced when
    an ammunition truck rearms it.
  - *Support aircraft can be shot at.* The jets, gun runs, orbiting gunships and drones that fly support are
    targets for missiles and anti-aircraft guns while they're over the battlefield (`Projectile.mark_air_target`,
    what each can take in `AirDefence.SORTIES`). One missile rarely brings one down, but hit below a share of
    its strength the pilot breaks off: a jet jettisons what it hasn't dropped, a gun run pulls up, a gunship leaves
    its orbit early. Enough hits and it comes apart in the air. Drones press on until they're shot down. So
    air defence near the target contains a strike; it doesn't make the sky safe.
  - *Launchers don't waste missiles*: one in the air for a target (two for a big one) and the rest hold theirs.
  - *The AI commander* buys shoulder-fired teams and, with the doctrine, a missile truck or two in proportion to
    the helicopters it has seen and the sorties flown against it (`AirDefence.air_threat`); the truck stands back
    with the artillery behind the forward base. It holds its helicopters out of an attack on ground it knows an
    enemy gun or missile vehicle covers (`AirDefence.covered`).
- **Off-map support**, from minute five (recon flights sooner), each on its own cooldown:
  - Coalition: **F/A-181 Black Wasp II strike** (a stick of four high-drag bombs across the spot), **A-10C
    Thunderbolt II** and **A-164 Wipeout gun runs** (diving on the target, nose down, walking a burst of 30 mm
    through it: the impacts land first, the BRRRT arrives after; each 30 mm round is a white spark and a thin spike
    of earth rather than a shell burst, so the burst is a running zipper of them that leaves a long, low wall of dust
    drifting off for ten seconds or more, `GunFx.cannon_strike`), **AC-130U Spooky** and the cheaper
    **V-44X Blackfish** gunships (a left-hand orbit, port wing down, for 26 seconds, hunting anything in the
    circle with the side-firing 105, 40 and 25/20 mm), **A-143 Buzzard** strafe, **A-149 Gryphon** precision strike,
    **MQ-4A Greyhawk** drone (circles firing guided missiles), **UCAV Sentinel** (two bombs, no warning to the
    enemy), **155 mm artillery** (eight heavy shells, visible arcs and a tearing whistle).
  - Rebels: **To-199 Neophron** strafe, **To-201 Shikra** bomb run, **Y-32 Xi'an** gunship orbit, **rocket barrage**
    (sixteen rockets) and **mortar barrage** (twelve rounds).
  - **Tactical nuclear strike** (`Nuke`, `NukeFx`): the Coalition's **Tactical Nuclear Strike** and the Rebels' **CSAT
    Tactical Nuclear Strike**, each locked behind the last step of its side's land branch (Nuclear Release / CSAT
    Special Weapons: 600 supply, two minutes, after Armoured Warfare / Armour Shipments), then 900 supply every
    fifteen minutes. A ballistic missile from 900 m behind the lines, ten seconds out, with both sides warned at
    once over the radio and a red ring on the map and the ground (100 m) counting it down. The burst: inside
    30 m nothing in the open lives and every vehicle and building goes; out to 75 m men take 55-450 damage (a
    third of it in a trench, under half behind a wall), light vehicles are wrecked and armour battered, buildings
    holed and flattened, cars thrown, drones knocked down, grass and timber set alight; out to 170 m everyone is
    suppressed and flinches, and every squad within 340 m loses morale. HQ depots, town dumps and bridges are
    battered to 40% at worst, never destroyed. It leaves 85 m of fallout for two and a half minutes: anyone on it
    (not inside a vehicle or below ground) is dosed every two seconds, worst at ground zero and in the first
    minute. Every squad inside the warning ring or the fallout drops what it's doing and runs straight out
    (`SquadBrain.nuke_on_us`, drill "nuke"; no assault or dugout keeps it there), then goes back to its order
    unless that's on hot ground; the danger maps make every route avoid both zones. The AI commander researches it
    late (tier 4) and fires it only on a dozen or more enemies' worth (armour and strongpoints counting more) with
    none of its own men, vehicles or bases within 120 m (`CommanderAI._nuke`). The look: a flash that whites out
    the screen for a blink and lights the field, then one ray-marched volume (`nuke_volume.gdshader`): the fireball
    swelling and lifting as it cools from white through orange to smoke, turning into a billowing cap that rolls
    round itself over a glowing underside, the stem it draws up, the base surge of dust and the shock shell racing out,
    a violet glow in the air round the fireball for its first second or two (the burst's gamma rays ionising it),
    a low wall of dust thrown up where the shock wave crosses the ground, a smooth veil of ice over the cap for its
    first seconds and a ragged collar of condensation round the stem, the dust inside the surge settling out over
    the next quarter-minute, a grey curtain of fallout trailing downwind out of the cap, then a brown pall of dust
    that hazes and dulls the whole field for a minute or two (`Atmosphere.fallout_haze`), the grass burnt off round
    ground zero and scorched far beyond it, trees blown down out to 1.6 times the blast ring, the long roll of the
    bang and the ground shaking when the sound arrives. Inside the blast ring nothing is left standing
    (`Nuke._raze`): what of a house the blast didn't bring down is swept to low heaps of rubble, cars to burnt-out
    wrecks. Radiation itself can't be seen, so it's shown as a game shows it: the fallout and the poisoned ground it
    settles on glow a sickly green (hottest at the middle, cooling over the minutes), the edges of the screen tinge
    green while the camera is over it, and a Geiger counter ticks faster the hotter it is. Scenario `nuke`: a hamlet
    round ground zero (houses, parked cars, a few vehicles, trees) to show what it does; `FL_DEBUG_NUKE_CAM=1` flies
    the changelog clip's camera.
  - Recon: **A-149 Gryphon Recon Pass**, **MQ-4A Greyhawk Overwatch** (Coalition), **Caesar BTT Spotter Flight**,
    **KH-3A Fenghuang Overwatch** (Rebels): see "Reconnaissance and the fog of war". Every aircraft on a run spots
    for its side as it flies.
  - **Airborne drops** (`Paradrop`): the Coalition's **V-44X Blackfish Airborne Drop** (260 supply, an Airborne
    Section: three riflemen, a machine gunner, an AT man and a medic) and the Rebels' **Y-32 Xi'an Desant Drop**
    (230, a Desant Cell: three fighters, a PKM, an RPG and a medic), every 210 s. Drag the line: the transport
    runs in along it at 75 m and 52 m/s, through a release point short of the spot by the men's forward throw and
    upwind of it by what the wind will carry them, and the stick goes out of the door 9 m apart. Each paratrooper
    is a soldier from the moment he jumps: a second of free fall, then the canopy fills and he comes down at about
    5 m/s (some fifteen seconds in the air), carried on the wind (`Fires.WIND`, as the flares and the smoke are)
    and slipping up to 3 m/s toward a clear place to land near the spot, each man a few metres off the line (from
    the battle's seed). Under the canopy he can be shot and cannot shoot, take cover or be given a move; a man
    killed there falls, one wounded comes down where the wind takes him. On the ground he spends a moment getting
    out of his harness, the canopy spills and lies in folds downwind of him with its cords strewn back to where he stood (about 24 s, then it
    sinks into the grass), and he goes to his place in the squad, which is
    its commander's from the first man out (orders given while they hang are carried out as each lands). A man
    steers clear of deep water, roofs and woods if there is open ground in reach; one who comes down in the trees
    or on a roof or a wall anyway may be hurt (30% and 50%; 4% in the open), and one in deep water is put ashore.
    **The transport can be shot down**: anything that engages helicopters engages it the same way (the Cheetah,
    Tigris and AA technical's guns, surface-to-air missiles; other heavy guns barely mark it). It takes 400
    damage, a missile doing 300, and when it goes down the men who haven't jumped are lost with it. No other
    off-map aircraft can be hit. The map shows the transport as any aircraft and a small canopy over each man
    still in the air. `FL_DEBUG_PARA=1` prints every hit on a transport and every landing.
  - Mortar and artillery shells are drawn a little larger than life with a smoke trail, so you can follow the arcs.
  - **The aircraft fly as aeroplanes** (`FlightModel`, flown by `Projectile._fly`). The flight model is a pilot's
    stick and throttle: the roll axis rolls it about its nose, the pitch axis asks the wing for g (neutral holds
    1 g, full back the airframe's limit), and the lift, along the aircraft's own up, bends the flight path; so a
    turn is a bank and a pull, a loop is a held pull, and inverted flight works. The wing gives no more than
    (V / v_stall)^2 g, so a slow aeroplane sinks however hard it's pulled; thrust against drag (more of it
    under load) and gravity along the path set the speed, so a dive gains it, a hard turn bleeds it, and speed
    brakes are the throttle's negative half. The support aircraft fly it by autopilot (a heading, a climb, a
    speed), banking no steeper than the wing can hold and climbing no steeper than the engine keeps up; a player
    could set the stick and throttle directly. They hold their height over the ground ahead of them, so a ridge
    is one smooth climb. Each runs in on a track that swings onto the line through the target (straight for
    110 m either side, a gun run 280 m so it lines up before it rolls in; the bends lengthen with speed, so each
    flies them at about 55 degrees of bank). A bomb run releases level at 60 m and breaks away in a climbing
    turn at 65 degrees of bank; a gun run aims its fixed gun with the whole airframe, pushing over from 70 m
    into a 12 to 15 degree dive, opening fire at 165 m slant range and walking the burst through by easing the
    nose up, then pulling off in a climbing turn; a recon pass swings away again along its track; an orbiting
    gunship runs in wings level, rolls into a pylon turn banked the 45 degrees its circle needs, and rolls out to
    fly off climbing. The nose rides above the flight path by the angle of attack the wing's load needs.
    Clients work out velocity and bank from the snapshots.
  - The AI calls them on dense groups of spotted enemies, never danger-close to its own troops, running gun runs
    in from its own lines. It drops its paratroopers (regular and veteran commanders, with supply to spare) onto a
    town or village that isn't its own, too far forward to walk a squad to and well clear of the enemy's base,
    where it can see no more than a couple of his men, none of his vehicles or gun positions, and no
    anti-aircraft vehicle within reach of the drop or of the run-in; the squad that lands then holds the town.

**Base building and supply** (`structure.gd`, `rules.gd`)
- Placed buildings are just construction sites. Soldiers walk over and build them by hand, even mid-fight (engineers are 2x faster).
- Each finished FOB raises the unit cap by 20, resupplies nearby soldiers, and lays its own road back toward your HQ.
  HQ sends each FOB a supply truck a minute down those roads (a Rebel lorry carries a little more), however near
  HQ it stands, so no map hands one side a richer start; a long road can only make a truck late for the next. A
  road that couldn't be laid when the battle began is surveyed again. If you ambush the trucks or block the road
  (tank traps, mines), every FOB past that point stops getting supply.
- **Comeback pressure** (`rules.gd` `hq_load`, `_fire_the_dump`, `_reserves`): HQ sends bigger loads to a side
  holding fewer towns and villages than the enemy, a quarter more for each one it is behind by (up to three), and
  says so on the radio; the side ahead loses nothing. A FOB or town dump that falls is half burnt by its holders,
  so the taker gets half its stock. And HQ sends a reserve squad now and then to a side down to its last few men
  or outnumbered three to one.
- **Towns** (`structure.gd` `_town_tick`, `rules.gd`): the town in the middle and every village are supply. Whoever
  holds one draws on it - food, fuel, lorries, labour - into its dump: 24 supply a minute from a village, 60 from
  the town, less as its houses are knocked down (a place shelled to ruins gives about a third), up to what the dump
  holds. Once there's a load, the town's own lorry drives it to the holder's nearest FOB along a supply road of its
  own (drawn on the map like the others, and just as easy to ambush or block); the truck's loss costs its load.
  - To take one, get men inside its ring (30 m round a village's middle, 42 m round the town's crossroads) with none
    of the other side's there: a squad takes a village in about half a minute, the town in nearer a minute (more
    men, faster). Both sides there and nobody gains; the holder's men push it back; half of what's in the dump changes
    hands with it (the holders burn the rest). The holder is warned as soon as the enemy starts.
  - Holding a town also lets you put a FOB up near it (not just near your own bases), your men round the dump
    refill their ammunition from it, and the townsfolk tell you who's about (it sees like a building).
  - Right-click a town that isn't yours with squads selected to send them to take it; select a dump to see who
    holds it, what it gives and how much of it stands, its stock and where its trucks run.
- **Supply on the HUD**: the top bar shows your supply and what's coming in a minute (truck and helicopter loads
  over the last two minutes) and how many towns you hold; beside the FOB lines, a line of its own (stock, rate,
  where its trucks go) for each town being taken or whose trucks aren't getting through, and the quiet ones in
  one line once there are more than a couple. The order of battle moves down to make room.
- Each side's HQ is a compound facing the way the battle puts it: a wall towards the enemy (HESCO for the
  Coalition, sandbags and drums for the Rebels), a yard behind it under a camouflage net between two shipping
  containers (the signals office and the stores), a precast command post sandbagged round its roof with a mast
  and a satellite dish, two generators and a long-range aerial behind the office, and on the road side the gate
  (barrier, guard booth, stop board) with the vehicle park inside it. The command post's door, the gate and the
  flag face the rear, where the traffic comes from and the side's commander first looks from. A regular army's
  containers are olive, tan or grey; a militia's are rusty, faded commercial ones.
- Buildings: FOB, barracks, factory, medic tent, research post, helipad (supply helicopters fly over cut
  roads; nothing may be built within 5 m of its pad), sandbags, HESCO walls and T-walls (Coalition), barricades (Rebels), barbed wire, minefields, tank traps,
  camouflage nets, ammo caches, watchtowers (see 85 m, 115 m with a lookout up; shoot over walls), and Rebel
  tunnel entrances (move squads through the network or bring them back out with "Exit here"): a shaft dug down,
  shored with timber round its mouth with a ladder into it, sandbagged, a sheet of corrugated iron propped over its
  back against eyes overhead, its spoil heaped behind.
- **Where they go up:** within 70 m of a working FOB (`Defs.BUILD_RADIUS`), but for the field defences
  (`Defs.FIELD_DEFENCES`: trenches, sandbags, barricades, wire, tank traps, mines and camo nets), which engineers
  make from what they carry and can put up anywhere. All are paid for from the side's supply either way.

**Base defenses**
- **Build grid**: buildings and works sit on a 1 m grid at 45 degree headings; a building's walls land on grid
  lines, a trench or wire line's centre line does, so separate lines meet cleanly. The AI and the map generator
  use the same grid.
- **Trench systems** (`trench_net.gd`): drag a trench line and it's laid as a crenellated fire trench: 6 m fire
  bays stepped back and forth by short traverses, all square to the grid (hold Alt for a straight communication
  trench). Every finished segment is dug into the ground and joins whatever it touches,
  so lines, junctions and communication trenches become one network: plank-revetted walls, duckboards on a muddy
  floor, spoil heaped along the lips. Loose clods lie on it for a man close by (`TrenchClods`,
  drawn to 20 m). The AI digs a fire trench across each FOB's front with a communication
  trench back to it.
  - Inside, soldiers stand on the duckboards a metre down: crouched they're out of sight, standing they show head
    and shoulders over the parapet to fire. They prefer a trench to any other cover and move along trenches
    rather than across open ground.
  - Blasts that don't land in the trench itself mostly go over the men in it. A tank round fired flat at an
    entrenched man bursts on the lip in front of him, unless the tank is looking straight down that bay (enfilade),
    which is what the traverses are for. Tanks close in to get at a trench line, into RPG range.
  - The IFV's 25 mm airburst rounds burst right over the trench. Mortars, artillery and grenades that drop into it
    are deadly. That's how trenches are cleared.
  - Tracks claw across a trench slowly; wheels drop in and stick, so vehicles path around trench lines.
  - **Excavation:** builders reserve separate reachable work stations, dig with their shovels, then move
    down into the excavation. Spare workers wait for space. Eight depth stages provide light cover before
    full protection; interrupted work stays put. A 6 m bay takes 60 work-seconds (engineers work faster),
    scaled by length, with compacted roadbeds taking 50% longer. Repair orders clear collapsed earth.
  - **Shape and materials:** floors and individual duckboard slats follow local terrain. Open ends ramp
    to the surface; connected ends stay continuous. Earth fire steps run along the walls, leaving the
    centre route clear. Uneven cuts expose dark organic topsoil, lighter subsoil and stony pockets,
    with scanned surface detail and damp litter below. Retaining boards brace loose cuts; weathered
    duckboards rest on bearers above the mud. Rain darkens the earth and expands puddles. Bunker banks
    use the same materials, form one continuous mound around the corners, and leave the doorway clear.
    An uneven soil cap rests over the roof logs. Banks meet sloping ground and clear new excavations;
    joined cuts remove retaining boards and parapet bags where their supporting ground is gone.
    Placing or removing a bunker refreshes the vegetation around its earth banks.
    The trenches scenario includes a rear bunker route, covered ammunition, sandbags and anti-tank obstacles.
  - **Fitting out** (`trench_fittings.gd`): kept deliberately plain. A finished fire bay (one running across the
    enemy's front) has a low parapet of sandbags along its front lip, two bags high, all one earth-caked hessian
    so it reads as part of the ground. Walls are revetted with planks behind posts, every third section with
    corrugated-iron sheets on round pickets instead. Along the bays: a scaling ladder against the front wall on
    some, ammunition boxes on the fire step, and the field telephone line along the back wall. Communication
    trenches get just the line.
  - **Rear bays:** occasional long sections include a recess off the through route: a dugout entrance (a
    timber door frame in the back wall, the stairs going down into the dark, a gas blanket rolled over the door;
    the dugout is mined deep under the ground behind, so nothing of it shows above), a timber-roofed funk hole or a supply shelf. Squads shelter in the dugouts under shellfire
    (see *Take shelter*); the funk hole's roof is physical cover, not a bombproof bunker.
    Moving soldiers yield and sidestep inside narrow passages; crossing a high lip takes a slower climb.
  - **Damage:** a trench remains excavated after bombardment. Damage affects one section's depth,
    exposes earth and broken timber, removes its fitted kit and slows passage until repaired. Neighbouring
    sections remain usable. Cover, ground contact and excavation stages agree on host and clients.
- **MG nest**: a sandbagged GPMG for pinning infantry - an M240B on the M192 mount for the Coalition, a PKM on
  its tripod for the Rebels, on a platform of bags behind a front wall low enough to fire over. The gunner kneels
  behind it with both hands on it; it traverses to where he aims within its arc, bucks as it fires and the
  tracers leave its muzzle. **Placed on a trench it becomes a gun bay**: the tripod on the front lip behind a low
  wall of bags, the gunner standing on the fire step, the trench left open. The bay's own parapet and kit give
  way to it. The AI sites its guns in its trench
  lines.
- **.50 cal nest** (M2HB on the M3 tripod / DShKM with a gun shield; also as a trench bay): 100 m range and crushing suppression. Its armour-piercing rounds shred trucks, technicals,
  helicopters and drones (they still bounce off tanks).
- **Mortar pit**: crewed automatically and fires on enemies your side has spotted, behind cover too, at 30â€“160 m.
  It holds fire when your own troops are within 8 m of the target. Select it to call 6-round HE or smoke fire missions,
  or two star shells (illumination: see "Night and illumination flares").
  Rounds whistle on the way down, so soldiers shout "Incoming!" and hit the dirt, or dive if a shell is landing right on them.
- **Mortar teams** (both sides) do the same on the move with limited rounds. Press F to call a fire mission (HE, smoke
  or illumination).
- **Bunker** (a concrete pillbox cast in place, with splayed embrasures and a steel observation cupola, or a
  log-and-earth dugout for the Rebels): firing slits soldiers shoot through, and a roof that stops shrapnel.
  Right-click it with a squad to garrison.
- **AT post**: a crewed guided missile (Coalition, top attack) or recoilless rifle (Rebels) that engages vehicles out to 130 m.
- **Walls and obstacles** (`works_models.gd` builds them all, from the real thing):
  - *Sandbags*: filled bags laid the way they are in the field, stretcher courses along the wall and header
    courses across a thick one, joints broken, the face battered back, the tied neck folded under; tan and coyote
    polypropylene with some olive for the Coalition, hessian and white feed sacks for the Rebels.
  - *HESCO wall* (Coalition): a line of earth-filled cells, chest high and a metre thick - geotextile behind the
    welded mesh, coil joints at the corners, weeds in the fill. Stand and fire over it; it stops even a .50 cal,
    and vehicles.
  - *Barricade* (Rebels): oil drums, tyre stacks, a sheet of roofing against a heap of rubble, a torn-off lump of
    concrete, pallets and sacks, chest high. Stand and fire over it. Tanks shove it aside, and the tyres burn black.
  - *T-walls* (Coalition): precast slabs on wide feet with lifting loops, too tall to see over; men fight round the
    ends. Light vehicles can't push through.
  - *Barbed wire*: triple-strand concertina - two coils of razor wire side by side and one on top - wired to steel
    pickets (the Rebels' to cut stakes). Infantry crawl through it.
  - *Tank traps*: Czech hedgehogs, three beams at right angles standing on three ends; steel angle bolted through
    gussets for the Coalition, welded lengths of old rail for the Rebels.
  - *Minefields*: anti-tank and anti-personnel mines dug in under loosened earth inside a cordon of pickets and
    tape hung with red triangles - all of which only their own side ever sees.
- **Camouflage net**: pitched over a gun pit, a mortar, an AT post or a parked vehicle (it goes up over anything,
  and anything can go in under one). Whatever is under it is spotted at half the range - by men, by vehicles and
  from the air - but it stops nothing, and it burns. The AI nets its mortar pits, AT posts and .50 cals.
- **Field bridge**: thrown across a river or a lake from bank to bank, up to 60 m: click on the water and it
  lies square across the stream, launched out from the bank nearer your FOBs (one end within 130 m of one). The
  Coalition's engineers launch a Bailey panel bridge, the Rebels' float a pontoon bridge; it reaches further
  across as they work, and nothing crosses it until it touches the far bank. Anybody can cross it once it's up,
  and it can be brought down and mended like any bridge.
- **Stone ford** (`StructureBridges.ford_check`, the ground kind `TerrainMap.FORD`): quarry stone tipped into one of the
  river's natural fords until it stands out of the water, graded into a firm bed with an apron up each bank. A click within 18 m of a ford
  lays it on that ford, square across the stream from bank to bank (the ford within reach of a working FOB).
  Once it's down the bed under it is raised clear of the water (`TerrainMap.raise_ford`), and nothing digs it out
  again. Men pick their way over it at two thirds of their pace instead of wading at half of it, and vehicles cross at 0.8 of their pace (0.85 on tracks) instead of 0.45, and routes count it as a good way over
  rather than a last resort. Every peer marks the same cells under it from its replicated place and size
  (`TerrainMap.ford`), as rip rap is. Stone in a river can't be shelled or blown away, so it's indestructible
  and belongs to nobody once it's laid. `--scenario=stone_ford` shows a humvee wading the ford, then crossing
  the paved ford back in about half the time.
- **Ammo cache**: forward stores on pallets under a fly sheet, a red flag on a stake. Every man of its side within
  7 m tops up his magazines, grenades, rockets and mortar bombs from it until it runs dry; a man who's out of
  ammunition falls back to the nearest cache before the FOB. Hit hard enough to wreck it (or burnt), it cooks off:
  a blast, then rounds and grenades going off round it for a few seconds. The AI puts one ahead of its front FOB.
- Soldiers in good cover are much harder to pin down than soldiers in the open, and only their head and shoulders are
  exposed when they pop up to fire. A fortified line beats a frontal assault by similar numbers.
- Everything can be shot up and repaired. Any FOB can be captured by whoever walks in and holds it. A FOB shot to pieces is wrecked (engineers repair it back to 50% to restore it); one shelled on after that is razed (`Defs.FOB_RAZE_HP` more damage) and gone for good, dump and all, so armour alone can finish a base. Lose your last FOB and you lose, but a side's last FOB is a last stand and takes four times as long to capture, and HQ sends a free reserve squad every 75 s to a side that is down to its last few soldiers.
- A side's HQ can't be knocked down, but it can be overrun: enemy men within `Defs.HQ_RADIUS` (22 m) of it with none of its own side there take it at a fifth of a FOB's pace (about half a minute for a full squad), and taking it wins the battle outright. One defender in the yard holds it. The AI defends its HQ like a FOB and targets the enemy's when it is about as near as any of their bases. (Not in missions.)
- Fog of war, drawn on the ground and the minimap, with intel pings and last-known enemy positions.

**Look and feel** (`atmosphere.gd`, `cinematic_fx.gd`, `physical_sky.gd`, `cloud_shadow.gd`, `mats.gd`, `vehicle_models.gd`, `vfx.gd`, `gunfx.gd`, `grass.gd`, `wildlife.gd`, `ui/`)
- Eleven lighting moods (midday, golden hour, dawn, dusk, overcast, hazy, **night**, **rain & thunder**, **rain at dusk**, **rain at night**, **snow**)
  with a procedural sky, AgX tonemapping, cloud shadows drifting over the ground, volumetric haze and a subtle film
  look. At night the sky fills with stars, and the illumination flares the mortars put up (see "Night and
  illumination flares") drift down on parachutes over the fighting, throwing moving shadows. In the rain, streaks fall around the camera, splashes hit the ground, puddles reflect the
  sky and lightning flashes are followed by thunder. Rain at dusk and rain at night (`rain_dusk`, `rain_night`; a random battle that falls at dusk or by night is a wet one three times in ten, `Atmosphere.DARK_RAIN_CHANCE`) bring the rain after dark: the street lamps, window lights and headlights on as at dusk and night, no moon or stars through the cloud, the fires damped as in any rain (`Atmosphere.is_rain`), the night as dark as a dry one (`is_night`), and every wet road and puddle smearing the lights down it (`WetLights`). Like rain, they are weather: Time passes holds them. At dusk the painted sky keeps its fire only on the sun's side: the far horizon
  holds the earth's shadow, a cold blue-violet band (`Atmosphere.EARTH_SHADOW`), and since that half of the sky is
  what lights the shade, the shade goes blue against the orange of the low sun instead of the whole field going one
  brown.
- **Snow** (`Atmosphere.MOODS.snow`, `snowfall.gd`, the `snow_cover` global; `Atmosphere._snow_tick`): a flat, cold
  winter light, the sun weak behind cloud and its shadows barely there, a pale blue-grey sky and the haze closing in.
  Flakes drift down with the wind (`Fires.WIND`) in a box of air the shader wraps round the view, so they keep their
  places in the world while the camera pans through them; each flutters on a spiral of its own, never drawn smaller
  than a pixel and a half, and fades at the box's edges. How deep it lies on the land is one rule the ground and
  the grass share (`SnowLie`, read from the ground's height ten metres round each point, no texture of its own):
  thin on rises facing the wind (`Fires.WIND`), on ridges and on slopes facing the sun, deep and smooth in hollows,
  gullies and the lee of hills, uneven over a few hundred metres and scoured in long streaks along the wind, and
  thinner under trees. Where it's thin, tussocks and dead grass poke through in small clumps dusted at their edges,
  bleached to pale straw (under the trees, a floor of dead leaves and needles), with snow still lying in the hollows
  between them, and further off the cover thins gradually rather than at a line; the grass's blades stand out of it
  there and nowhere else, bowed and pale, and most meadow shrubs go to a brown-grey tangle. Where it's deep the open
  ground is clean, and the wind-packed snow between is carved into low sastrugi along the wind, as shading (none
  under the trees). The powder scan is read twice at two sizes
  and angles and its dimples softened, so it doesn't repeat across a field. It stays dark on the steep; shell holes
  and their thrown earth, and wet spots in a bog, show as dark mud flecked with grey slush, and the tracks' prints
  run dark through it. Dirt roads become a lane of slush between white verges with the ruts open to the mud and
  the plough's low banks along the sides; town streets are ploughed, a rough bank along each kerb (shaded as a
  ridge), black wet slush in the wheel paths and a grey film scraped between them; pavements, paths and the square
  are trodden grey along meandering lanes over a light packing, and paths are worn through the gardens. Everything standing in it gathers snow on the
  faces turned to the sky (by the face's own direction, not its bumps: roofs, ledges, fence tops, sandbags,
  camouflage nets, trench spoil, the tops of trees and bushes, and the grass, which goes to winter straw), while
  walls stay bare but for a patchy crust on the face toward the wind. It never lies as an even coat: on a roof or a
  wall top a thin fall lies in the grooves first, a slope facing the wind is scoured and the one in its lee loaded,
  the sunny one thins, steep sheet (past twenty degrees or so) and steep tiles shed most of it in streaks down the
  fall line, and trees hold it in lumps on their boughs, one tree more than its neighbour. Each house's roof is
  dressed for it the first time it snows (`Structure._snow_roof`): how much it holds, and whether the house is lived
  in and warm (more than half are; barns are cold and keep a thick coat), ride in its `snow_k` with its chimney, so a
  warm roof thaws round the chimney and over the rooms, through thin snow (the tiles faintly showing) and a band of
  grey slush to bare tile darkened and glossy with meltwater; and `SnowRoof` gives it a body of snow its faces
  can't: a rounded lip curling over the eaves (thicker on steep sheet, broken where some fell, thinner up the
  gables), icicles in runs under a warm house's eaves, and on a flat roof drifts against the parapets, deep in the
  lee of the one the wind comes over. Under the trees (`Woodland`) the leaf litter, toadstools and root flares are buried, every
  trunk stands in a well of bare needles its crown kept the snow off, ferns and nettles go to winter brown with snow
  in clumps on their upper fronds (the pine saplings keep their green), and deadwood and mossy stones
  carry it on their tops. A vehicle
  (`VehicleSnow.tick`, the `snow_k` instance value) keeps it only on its flat tops (deck, turret roof, fenders,
  stowage), in patches of its own, while the glacis and sides shed it and the warm engine deck stays bare and wet;
  standing still it gathers a full load, and driving or swinging its turret shakes most of it off, faster the
  faster it goes, so a parked or wrecked hull carries far more than one in the fight. Its engine's warmth comes up
  through the deck: the grilles over the engine clear first, to bare metal dark and glossy with the melt behind a
  rim of grey slush, and the bare stretch creeps forward along the deck the longer the engine runs. A gun that has
  fired is bare until its barrel cools, and a vehicle on fire
  melts all of it off. Heat melts it (`SnowMelt`, fed by the fires and engines the heat haze knows): a fire thaws
  the ground round it to bare, wet earth with a rim of grey slush, and melts the snow off whatever is burning, roof,
  wreck or tree; a vehicle standing with its engine running works the snow its exhaust blows on to a small patch
  of slush just beyond the outlet (none under the hull: its warmth goes up through the deck). The
  ground and roads take the 24 thaws nearest the camera as a list (no extra texture), everything standing round
  a fire (paving, yards, the neighbours' roofs) the nearest eight as global shader values (`snow_thaw_0..7`), and
  the grass has them painted into its scar map, which the bushes and the woodland floor read too. The wind heaps it against whatever stands in its way (`SnowDrift`): every wall, house,
  hedge, fence, wreck and car drifts a bank against its lee face that rises to a rounded crest a little way out and
  tails off a few metres downwind, tapering toward its ends, (farther behind a tall wall, farther still behind a hedge or fence the wind half
  passes through), deeper along some stretches than others, with a smaller bank on the windward face, and none
  inside a roofed house. Each view stamps the drifts from the structures standing into a map a metre a texel (two on the bigger
  battlefields), so every peer gets the same ones, and lays raised snow over the ground where there are any, its relief shaded toward the sun
  and its colour the ground's own so the two meet without a seam; the grass in a drift is buried, a wall knocked down takes its drift with it, and a thaw or a scorch clears it. Thawed ground stays thawed once the fire is out and whitens again only slowly, while the snow keeps
  falling. Running gear, glass, charred hulls and floors indoors take none, and men only a dusting. A
  battle that opens in snow starts covered; snow that sets in mid-battle settles over four minutes, in the hollows
  first, and thaws over a quarter of an hour. The deep snow hushes the wind and the distant battle. A random
  battle's weather is snow about one time in twenty (a second draw from the seed, so no other seed's weather
  changes and never in place of rain). It's looks only: nothing sees, moves or burns any differently in it.
- **Cloud shadows fall on everything** (`cloud_shadow.gd`), not just the ground: soldiers, vehicles, buildings,
  trees, grass, roads and trenches darken in the same drifting shade, so a tank parked in it isn't lit up for the
  enemy to spot from above. Every surface reads one pattern at its own position (global shader uniforms the
  atmosphere moves downwind, with the smoke), and the shade takes direct sunlight only, never skylight: the shared
  surface, foliage and grass shaders light themselves with Godot's own light model and let the sun through the
  cloud, and in the browser, which lights per vertex, the albedo dims and AO hands the skylight back. It's a
  graphics setting (Cloud shadows on everything; on from High, and in Cinematic; off, the grass and bushes fold the
  shade into their colour instead), works in both renderers and is drawn only on each screen, never simulated.
  Vehicle windows and the opt-in mocap soldiers still take full sun.
- **Men read from the command height** (`Soldier.view_grow`, `Mats.MAN_LIFT_GLSL`): from 50 m a soldier in dark
  kit was a dozen pixels as dark as the shrubs round him. As the camera draws away (from 25 to 75 m) each man is
  drawn up to 1.35 times his size, still under a storey's ceiling, and his kit's colours are lifted toward the middle
  tones, the darkest cloth most, as RTS games draw their men. He is posed at his own size and scaled once posed, so
  the rifle and foot rigs work in true metres; only the picture changes, never sight, cover or fire. Up close, in
  the Field Manual and in photo mode he is as he is. Men hidden by fog of war or concealment aren't drawn at all,
  so it gives nobody away. Vehicles keep their own size and colours: they read by their shape. Over the same
  distances each side's men take on a little of its key colour (`Mats.MAN_KEYS`: steel blue for the Coalition, sand
  for the Rebels), most on the faces that catch the sky and matched to the cloth's own brightness, so whose squad
  is whose reads without the markers. Both renderers; `FL_DEBUG_UNIT_VIEW=0` turns both off for comparisons.
- **Smoke and dust throw shadows** (`smoke_shadow.gd`): a smoke screen, a shell's dust cloud, a burning house's
  column, a barrage's pall and a column's road dust each shade the ground, the soldiers, vehicles and trees under
  them and the sunlit haze, so the sun's shafts stop at the smoke. Everything smoking is laid down as a soft blob of
  optical depth on a small map (256 texels, over 256 m to 1 km round the camera's focus as it zooms out), each the
  smoke's own squashed-ellipsoid shape projected along the sun's rays, so at midday the shade lies under the smoke and
  at golden hour it stretches out long away from the sun, and darker, as the slanting rays cross more smoke. The map
  is a 2D scene of additive sprites drawn on the graphics card each frame (about 0.01 ms); it keeps the smoke's height
  too, so a hilltop or the air above a pall stays in the sun. Every surface reads it through the clouds' shade
  (`cloud_sun`), so it works whatever the Cloud shadows setting reaches. Looks only; not in the browser.
- **Contact shadows** (`contact_shadow_fx.gd`; Graphics > Contact shadows, on from High, Forward+ only): the
  sun's shadow map is a hand's width a texel at best and is pushed off the surfaces it falls on, so the shadow under
  a man's boots, a bollard's foot or a kerb's edge came loose and small things looked pasted on. After the depth
  pre-pass every pixel marches a short ray (a metre or two, a fixed share of the screen) towards the sun through the
  depth buffer and asks whether anything drawn stands in its way within a thin shell behind it (Sousa, Kasyan and
  Schulz, SIGGRAPH 2011; Bend Studio, SIGGRAPH 2023). The answer, and the depth it was worked out at, go into a
  screen-sized image every lit surface reads through the Cloud shadows light model, off the sun's light only. Grass
  and leaves take none (a ray from one blade finds the next and the tuft goes black), the ground takes it softer, and
  a surface drawn in front of what the image was worked out for (glass, smoke, water) ignores it.
- **Shade under men and vehicles** (`unit_shade.gd`; every renderer, the browser included): the sky's light shut
  out round a man's boots and under a vehicle's hull (ambient occlusion), soft, so from the command camera a man
  stands on the field rather than on a photograph of it, and a tank sits on the ground. The ground draws it itself
  (the ground's, the roads' and the town paving's shaders), so nothing covers it or flickers against it. Each frame
  the men and vehicles the view shows near where the camera looks go to those shaders as uniform arrays (no
  texture: the browser has none spare for the ground), each a capsule (round for a man, drawn out when he lies down;
  a vehicle's hull), sorted into a 16 by 16 grid of 16 m cells so a pixel tests only the few in its own cell. It
  darkens a little more and spreads a little wider further off, and is faint close up, where a man's own shadow
  does the work. Only what the view draws casts one, so the fog of war hides a man's shade with him; men on a
  floor, a roof or a bridge, in a vehicle or in the air cast none on the ground below. Looks only.
- **Men and vehicles seen through what hides them** (`unit_silhouette.gd`): in a town or a wood a commander lost
  track of his men the moment a roof or the trees came between them and the camera. Where a building, a wall, a roof
  or a canopy hides one of the player's own or allied men or vehicles, or an enemy he can see right now, a faint wash
  of its side's colour (`Defs.TEAM_COLORS`, a little stronger at the edges) is drawn over what hides it, as RTS games
  draw their occluded units. An enemy hidden by fog of war or concealment isn't drawn at all, so the shape gives
  nobody away. The shape tests the depth it's drawn over: what stands less than 0.6 m in front of a man (3.5 m of a
  vehicle) is his own body or her own turret, and what lies less than 1.3 m above the ground (from the landform's
  4 m grid, as a small texture) is the ground's: a fold of it, a trench's lip, long grass or a low wall a man lies
  behind outlines nobody. Only a man or vehicle that trees, a building's walls or the heavy cover along them may hide
  (in the cover map's cells towards the camera, 24 m out, looked at twice a second) gets a shape at all: most stand
  in the open. Men are drawn from the distant men's baked poses (close men too), one MultiMesh a pose and 64 m cell,
  so a platoon behind a row of houses is a few draws; a vehicle from the coarse meshes it shows from afar (some 28
  surfaces for a tank where its model is 150). Placing 500 men's shapes is about 1 ms of view time a frame (all of
  them shaped, the worst case); while any is on screen the renderer copies the depth buffer once a frame. Not on the
  dead, men riding, boats or ships, nor in photo mode. Both renderers (the browser's copies the depth texture too);
  through someone's own eyes there are none. `FL_DEBUG_SILHOUETTE=0` turns it off and `=all` shapes everyone, for
  comparisons, and `--scenario=hidden` is its stage.
- **Light from lit windows** (`window_lights.gd`): a house with a lamp on behind a window (Mats `window_lit`) lights
  the street outside it by dusk and night, as the lamplight curve (`Atmosphere.LAMPLIGHT`) has the glass glow. The
  builders record each lit window as they put it in (`BuildingKit.lamp`, kept as `Structure.lamps` in the model's
  space), and ten times a second the windows nearest the camera's focus (within 80 m; 16 on Medium effects, 40 on
  High, none in the browser, whose renderer recompiles shaders for each new light) are each handed a spot light from a pool. The lamp hangs in the room 1.5 m behind the
  glass and a little above the window's head and shines out through it, so its light falls out and down onto the
  pavement, brighter in some rooms than others. With Shadows from fire and flares on, the nearest 4 (10 at its highest)
  cast shadows, and the wall round the window and the frame's bars cut the pool to the window's shape; the rest
  are a soft cone the window's own size, which the wall's outer face, turned away from the lamp, never takes. A
  window keeps its light while it stays among the nearest and a newly lit one fades up, so pools don't pop as the
  camera pans; a house gone dark lights nothing. When men go into a house and its roof lifts away
  (`Structure._roof_view`), a room with a lamp lit in it (a lit window under the roof's footprint) is lit from inside by
  a shadowed omni light under its ceiling (`WindowLights.open_rooms`, the nearest two, only while the lights cast
  shadows, since without one it would light the street through the walls). Ten shadowed windows added about half a
  millisecond to the shadow pass and nothing measurable to the frame (RTX 3090, a night town at 1600x900).
  About one house in seven has a fire in the grate instead (`WindowLights.hearth`: an integer hash of its 4 m cell
  that the glass's shader in Mats takes the same way, so glass and pool agree): its glass and its pool flicker, redder.
  `FL_DEBUG_WINDOW_LIGHTS=1` prints each pick and `FL_DEBUG_WINDOW_AB=off|soft` turns them off or their shadows off.
  `FL_DEBUG_FLIP=window_lights` (or `room_lamps`, `headlight_shadows`) with `FL_DEBUG_FLIP_SHOT=PATH` holds the battle still
  `FL_DEBUG_FLIP_AT` seconds in and saves the same frame with them on, off and on again (`Atmosphere.debug_off`).
- **Rooms behind the windows** (`window_rooms.gd`, the glass in Mats `SURFACE_SHADER`): a house's or shop's window
  shows the room behind it by interior mapping (van Dongen, "Interior Mapping", 2008, as Spider-Man and The Matrix
  Awakens fill their cities' windows). There is no room, only the pane: the glass shader carries the eye's ray on
  through it into a box behind the window (a little wider and taller than the window, as deep as the builder says:
  half the house for an upper storey, 3.75 m for a ground-floor room, 5 m for a shop) and shows what it meets there.
  On desktops that is a painted room: `tools/rooms/bake_rooms.gd` builds sixteen furnished rooms (parlours with a
  fireplace, kitchens, bedrooms, dining rooms, a study, a nursery, two the war has been through, two shops) and
  photographs each by day and by night with its lamps lit, from as far out as the room is deep, into one picture
  (`assets/rooms/rooms.jpg`, after Ben Golus's single-texture interior mapping); the shader lands the ray's point on
  the box on that picture. A window picks its room, which way round it is and a cast to its colours from a hash of
  its middle's half-metre cell (`WindowRooms.room_hash`, the shader's bit for bit), so a window keeps its room on every
  screen and a street has 16 x 2 x 8 of them; shop windows look into shops. The browser's renderer has no texture to
  spare (ShaderBudget), so there the box is coloured face by face instead, the floor, ceiling, back and side walls,
  with a card for a table, a dresser or a sofa. Either way a curtain may hang half drawn just inside the glass. What
  the shader needs to know rides on each pane's UVs (`WindowRooms.pack`: the point's place on the window, the
  window's size, the room's depth), kept through merging for the `interior_rooms` surfaces (`glass`, `window_lit`);
  other glass (lanterns, vehicles) has UVs under 16 and shows no room. A pane blown in shows the same room through
  the hole (`WindowRooms.opening`: one face toward the street, `glass_open` / `window_open_lit`, the room with no
  glass sheen over it), and the shards left in its putty carry the room as a whole pane does (`WindowRooms.glass`). By day a room takes the light in at the
  window (`room_day`, a shader global from `Atmosphere.room_daylight`: the sky's light and a share of the sun's, by
  the mood), darker toward the back; by night a room with its lamp lit shows as its lamps light it, as bright as the
  glass's own glow (so a hearth's flicker too), and the rest stay dark, as does every room in a house gone dark. A
  Fresnel term hands a pane seen at a grazing angle back to its reflection. The only mesh added is the hole's one face.
- **Layered air and weather across the map** (`air_layers.gd`, `weather_grid.gd`): the air between the camera and the
  far side of the field lies in layers. Mist lies level in the low ground, a few metres deep over the valley floor (deeper and thinner at dawn), filling the valley, the hollows and
  the ground along the water and leaving the rises clear, torn into wisps by the wind (thickest at dawn, rising off wet ground as it
  dries after rain), and a hill rises out of it rather than wearing it up its flanks; it takes little of the sun
  straight through it and is lit mostly by the sky, evenly (an emission in its fog shader), so it reads as a pale sheet
  rather than flaring into a glowing band toward a low sun, thinning upward to a soft top so the ridges behind stand out as silhouettes.
  Open water has a smaller extra pooling weight than enclosed hollows: the weather grid already makes it humid,
  and applying both full weights had hidden nearby boats behind an opaque coastal band. A haze lies aloft, lit by the sun, so a cloud's shadow falls through it as a shaft;
  at a low sun the air throws its light forward (the fog's anisotropy follows the mood), so looking toward the sun the
  mist glows, and turned from it the sky lights it blue-grey. At dawn, golden hour and dusk a faint low haze fills the
  first tens of metres with the fog's anisotropy near 0.7-0.8 and little skylight in it, so it glows close around a low sun
  and stays clear across and away from it, and the air in shadow stays dark: the fog reads the sun's shadow map for
  houses and trees, and the air shader marches the sun's ray a few times over the ground's height for the ridges. Close up, the smoke a barrage or a fire leaves is a plume
  of its own (`smoke_plumes.gd`, up to 16 fog volumes laid along the wind): dense where it rose, drawn out, climbing and
  breaking into rags downwind, lit on top and grey underneath, until it thins away; shells landing close together feed
  one plume. A plume over a burning house or wreck stands as long as the fire burns and keeps its smoke lit: each puff of the fire's
  smoke leaves the flames lit a dull orange-red and darkens to grey as it climbs (the smoke particles' own light,
  set from the fire's strength), so the undersides of the billows nearest the fire glow, mottled as the smoke is, and a shell burst flashes the pall around it for a
  frame or two. Over that, a coarse weather grid sized from the map (32 cells
  across a 1 km map, 64 on the bigger ones) holds the mist, rain, dust and smoke over each patch of ground: rain
  comes over in heavier and lighter bands, shells on dry ground and vehicles on dry tracks raise dust (by the ground
  under them, `WeatherGrid.dust_of`: most off a dirt road or bare, churned earth, a little off a paved street or the
  leaf litter in a wood, none off thick grass or mud, out of the water, or in the rain; how fast each goes comes from
  where it was half a second before, since a peer isn't sent the vehicles' speeds), and barrages,
  burning buildings and smoke screens leave a pall (the far field's smoke, behind the close-up plumes). The grid drifts with the wind as a whole (a sub-cell offset the
  shader reads, the grid shifting a cell downwind once it reaches one), mist and rain settle toward what the weather
  makes of each cell, and dust and smoke thin away (half-lives of 22 s and 55 s); it's swept a few rows a frame
  and uploaded once a sweep, plus immediately when a whole-cell drift wraps so the texture and sampling offset
  move together. With volumetric fog it's one fog volume over the map with its own fog shader (ground
  height from the terrain tiles, the grid, a drifting noise, the cloud pattern); without it, and in the browser, the
  plain fog takes the air at the camera's focus and a height fog lays the mist in the low ground below it. All of it
  thins as the camera pulls back, so it never veils the battle you're looking at. It's looks only: who can see whom
  is the host's own smoke (`Combat.smoke_blocks`), so the grid runs on every peer from what it already has (the
  mood, the rain's wetness, replicated fires, smoke rounds and vehicles, the blasts' effect events), sends nothing
  and never touches the battle's seed. Close up, a vehicle's dust is a trail of its own (`dust_trails.gd`, up to 20
  fog volumes, each a stretch of the route up to 36 m long): a low, pale bank that billows up behind it, spreads,
  drifts off downwind and settles over about half a minute, so a column's route stays marked; a vehicle behind on the
  same road thickens the stretch rather than laying another. Without volumetric fog (the Low setting, the browser)
  the same plume is particles instead (`VehicleFx.make_dust`'s billow, switched by `VehicleFx.set_dust`), rising and spreading
  behind the vehicle and drifting off downwind; with volumetric fog it stays off. A vehicle's dust, the skirt at its
  wheels and the plume alike, is drawn with a dust shader of its own (`DUST_HAZE_SHADER`), not the baked smoke: a fine
  warm haze with faint wisps drawn out sideways, wide and low seen from low down, thickest near the ground, glowing
  where the sun is behind it (two noise reads a pixel). After dark the air lights up round the lights: at night
  a damp low haze lies over the field that the moon barely lights, and the street lamps (softly, a halo round each rather than a wash over the town), the flares, the muzzle and
  burst flashes (each light's `light_volumetric_fog_energy`) and the headlights of the vehicles driving near the
  camera (`headlights.gd`, a pair of narrow spot lights each for the six nearest on the move, none in the
  browser; with Shadows from fire and flares on, the nearest one or three vehicles' lamps cast shadows, so the grass,
  a bush or a man in the beam shades the road ahead; and a pair of red tail lights at the back, with a faint red glow on
  the ground behind) glow in it: soft halos round the lamps, a brief bloom with each flash. The fog's grid can't hold a beam's
  edge, so each headlight draws its own: a glare spot on the lamp and a cone mesh whose shader follows the view ray
  through the cone (24 steps, stopped at the depth buffer) and adds up the light thrown back along it, bright by the
  lamp and dying away past about 15 m, with a firm edge; the spot light lays the pool on the road. A column's dust shows thinner after dark, when only the headlights light it. Under rain the
  showers further off hang as grey curtains from the cloud base (`rain_curtains.gd`, 24 camera-facing quads scattered
  over a 3.6 km tile that drifts with the clouds and wraps round the camera, none within 360 m, where the falling
  streaks are): soft veils, uneven across, feathered into the cloud base and slanted by the wind, some trailing off
  before they reach the ground, under both renderers.
  The battle's own lights light the smoke too (`air_lights.gd`): the smoke is drawn unshaded, so the engine's lights
  never reach it, and each frame the sixteen lights that matter most to the camera (shell and muzzle flashes dying
  away as their lights do, burning wrecks and houses, flares, the nearest street lamps, and tracers in flight, scored
  by brightness, reach and distance, the nearest 24 steady lights looked at) go into a small texture every smoke
  shader reads. The puffs are lit per vertex from the side the light is on, so a shell bursting among the smoke of
  the last ones lights it from inside, a burning wreck lights the smoke drifting past it, and a muzzle flash lights
  the gun's own smoke. A flare's light falls off with the square of the distance, as real light does, and the smoke's
  own falloff is far gentler, so its energy is matched to what it really gives a quarter of its reach out
  (`AirLights.steady_energy`): the dust of a convoy under it is lit like the ground, not blazing white. A star
  shell's smoke hangs over it for thirteen seconds, a long column thickening as it goes. A tracer is a line of light the fog's grid can't take from a light, so the fog volumes (the air
  layers and the plumes) add the eight brightest tracers' streaks themselves, as thick as the air they fly through:
  faint in the night's haze, brighter through mist and smoke. The browser, with no volumetric fog and no flash lights,
  still lights its smoke this way. It costs well under a tenth of a millisecond of the GPU at 1600x900
  (`FL_DEBUG_AIR_FLIP_LIGHTS` flips it in a frozen moment; with `FL_DEBUG_AIR_AB` it times the frame with and without;
  `FL_DEBUG_AIR_LIGHTS=K` prints what's lit and thickens the streaks K times).
  A tracer lights nothing round it: its burning tip is far too small. Glass reads the list too: a fire's own glow behind a pane (on the inside of it, so a
  fire in the street doesn't count) makes it glow orange with flames climbing it (`air_fire_behind`, the glass
  materials' `fire_glass`), so a burning house's glazed windows read as on fire with the rest
  (`FL_DEBUG_TRACERS=S` fires a tracer burst across the camera's focus every S seconds).
  On wet ground the lights are seen in it too (`wet_lights.gd`): a street lamp, a pair of headlights, a vehicle's
  red tail lights, a lit window, a burning wreck or a shell's flash smeared down the wet road toward the eye, the
  long streak a film of a city at night in the rain shows. Each frame the twelve such lights that matter most to the
  camera (the steady ones AirLights finds, the bigger flashes, the Headlights' lamps and the WindowLights' panes,
  scored by brightness, size and distance, those behind the camera dropped) go into a small texture the ground, the
  town's road ribbons and the street paving (the pavements, kerbs and the square with the road: a town reads wet from
  the command camera too) read, and each adds a microfacet reflection of every one (anisotropic GGX, a narrow hot core in a softer lobe, with
  water's Fresnel and the light's own inverse-square falloff, not the engine light's range): far wider along the view
  direction on the ground than across it, the more so the lower the eye and the rougher the water (the rain-stippled
  film over the stone, which the shader takes as smoother than the stone itself), widened by the source's size
  (Karis), and a headlamp or a window seen only from in front. Looked down on (the command camera) the streak shortens
  to a soft, rounder glint, with no hot core and a steeper fall-off, rather than a comet. The water decides it: a puddle shows a short sharp
  stripe, wet asphalt a long soft one, a gravel track's ruts the light broken into pools, soaked grass only a faint glint. It fades
  as the ground dries: the ground's, the road ribbons' and the street paving's wetness follow `rain_wet` (the
  puddles filling over half a minute as rain sets in and shrinking over three once it stops), and it is none on dry ground, on Low, or in the browser. Brief flashes count only
  when they're big (light energy times range of 20 or more: a shell, not a rifle). Tracers stay out: a light on the
  ground under one was judged wrong, and their reflection would be a hair-thin line. It shows best in the rain at
  dusk and at night, with the lamps and headlights on; by day's rain it shows the fires, flashes and windows. `FL_DEBUG_WET=1` soaks the ground under any light for renders
  of wet streets at night or dusk, `FL_DEBUG_WET_LIGHTS_OFF=1` leaves the reflections off for "before" renders, and
  `FL_DEBUG_WET_LIGHTS=1` prints what's reflected once a second. The wet road is a dark mirror besides: soaked
  asphalt darkens by about 60% and its film is smooth (roughness 0.1 to 0.2, the puddles 0.03), so the street
  paving takes the engine's screen-space reflections; the road ribbons, drawn after the solid scene (their edges
  blend into the ground), march the reflected ray through the frame already drawn themselves (`WetLights.MIRROR_GLSL`:
  28 steps each a fifth longer, a thickness as long as the step just taken so no edge is stepped over, and a short
  refinement; near road only, gathered from five taps smeared up and down the screen and blurred as the water
  roughens, so the reflection is soft rather than a stair-stepped copy, faded at the screen's edge, where the sky is
  all it has; `FL_DEBUG_WET_MIRROR_OFF=1` leaves it off, and `FL_DEBUG_SSR_OFF=1` the engine's, to tell them apart in a render). Rain rings only in standing water, small and quick; the film on the asphalt
  just shivers. In the rain after dark the rain itself is lit, not glowing: drops and splashes take the lamps'
  and headlights' light (brightest looking into it) and all but vanish in the dark between; street lamps carry a
  halo in the wet air (`Decor.HALO`); the far hills and the mountain go into the murk, which thickens rather than
  thins with height there and is lit as the sky behind is (`Atmosphere.RAIN_VEIL`, `RAIN_VEIL_GLOW`, `FOG_SKY`, and no
  cloud banks on the peak); under the night's lid the cloud is one even grey-blue all round, with no glow round the
  hidden moon in the sky (`Atmosphere.SUN_GLOW`) or in the fog (`FOG_SCATTER`: the engine's sun scatter lit the murk
  on the cool rim light's side), the far showers the murk's own colour (`RainCurtains.SHADE`), and a weak, soft light
  from the cloud overhead keeping the fields just visible; grass darkens as it soaks, its beaded blades glinting dimly round a lamp or headlight
  that faces the eye (`WetLights.wet_light_sheen`). Its cost, priced by `--gpu-bench-only=wet_lights` (the bench switches the streaks, the mirror and the grass's glint off and on in place), is 0.25 ms a frame at 1080p on High with a wet road filling the view, and 0.08 ms on a town street (within its noise).
- **Light probes** (`light_probes.gd`): a grid of probes over the whole battlefield, one every 2 m at eight heights
  2 m apart following the ground, records how much sky each point sees, from which way, and the mean light off
  whatever hides the rest. Streets, courtyards, trench floors and the foot of walls take less skylight than open
  ground; a room under its roof is dim and lit from its windows (seen when soldiers go in and the roof lifts away);
  a sunlit wall throws some of its colour onto the shaded one across the street. The scene as the probes see it is
  a block model: every structure's boxes (and roofs, tree crowns and nets, half see-through; floor slabs and kerbs
  count as ground) laid into 1 m cubes up to 16 m above the ground in 64 m tiles, over the terrain's own heights. The GPU traces 32 rays a probe through it
  (a 2D pass into a 4096x1536 atlas, 8 bytes a probe: the first two spherical-harmonic bands of what it sees, which
  are also its bent normal, and the bounce), and every surface shader that opts in rebuilds its own light from the
  probes round it in five filtered reads. On Low its cosine-weighted share of sky is the exact two-band formula
  m0 + 2 m1.n; on High a tiny network with baked weights (10 inputs, 16 hidden, 176 multiply-adds a pixel), trained
  offline against sky occlusion traced from every pixel (ground, walls and roof tops), reads it from the same numbers
  with about 28% less error on towns it never saw. It multiplies the skylight (AO) and the cool fill light opposite
  the sun, which stands for skylight too; what it doesn't see comes back lit by the bounce. Where the probes see
  little sky in any direction, a room, the sun is cut to 40%: a roof lifted off to show the men inside takes its
  shadow with it, and this gives the room back its indoors without hiding them (wall feet, roof tops and narrow
  streets see about half the sky and keep their sun). The probes' trace lets the same 40% of sun through roofs, so they see
  the sunlit patch the player sees and bounce it, warm and floor-coloured, into the room's shade; skylight and fill
  never fall below 30%, so a room's corners are dim, not black (50% once the sun is low, below about 9 degrees and
  easing in from 27, when it no longer reaches a room's floor to bounce: dusk interiors stay dim, not crushed). Open ground under
  open sky counts as seen (the sky's lower half already stands for it), so open fields look as they did. Only what
  changes is redone: a structure built, destroyed or burnt marks its tile, which is laid again on the CPU and its
  probes traced again, two tiles a frame nearest the camera first; craters retrace the tiles round them (out in the open too: a crater's tile is traced from then on, and a pixel
  whose column stands below the ground 3 m round it, a shell crater's bowl, loses up to about a quarter of its sky at the floor, less up its sides), and trenches too (their mask cuts them into the ground the probes trace and
  stand on, though 1.4 m trenches are narrower than the 2 m grid, so trench floors stay mostly SSAO's); the bounce is
  kept relative to the light it was traced in (the sun at its height, never below a quarter, plus the sky), so as
  Time passes dims and reddens the evening it follows every frame with nothing traced; once the sun has swung 2
  degrees or its share of the light changed by 0.12, the bounce alone (not the cubes or the sky share) of every tile
  with something in it is traced again, one a frame after anything the battle changed, so a tile's step is a degree
  or two of sun; a doorway's leaf swung open, a tree burnt to a snag or a car thrown across the street lays its tile
  again on host and client alike; tiles with nothing in reach are written as open
  sky without tracing. Map size comes from `MapDims` (2 m and 3 m cubes on the larger maps, the same grid). It's
  light only (no gameplay reads it, no RNG, never on the server) and a graphics setting: High (from the High preset),
  Low (sky shade only, two reads, no bounce: the Medium preset and the browser) or Off. Reflections are shut in with
  the sky too (specular occlusion): Godot's own cone-against-cone test (after Jimenez et al. 2016), which runs after
  the battlefield's reflection probe, takes the visible sky's cone from AO (which carries the probes' share of sky) and
  its axis from a bent normal, so every surface that reads the probes hands it theirs (`BENT_NORMAL_MAP`, in the
  surface's tangent space, leaning back to its normal where the sky is seen nearly all round). Writing the reflection
  into RADIANCE, as this first did, came before the reflection probe, which painted over it. Hulls parked under the
  eaves, wet cobbles in an alley and windows across it stop mirroring the open sky, as do wet floors in
  trenches. Tree crowns are laid as leaves, sized to the tree the game grows (a
  fir's cone in two tiers, a field tree's dome, an orchard tree's small one), three fifths of the light stopped a
  cube; the trace tells them apart and what comes through or off them is green, so a wood's floor and the men in it
  sit in a dimmer, greener shade. The occlusion itself is one grey factor on the ambient, which would take away
  more green than red (the sky's light is greener than the sun's left behind), so the bake also keeps how much of
  what shuts a probe in is leaves, and the share of skylight the crowns took comes back tinted toward the light
  through leaves, (0.35, 0.55, 0.2) at grey's brightness, about their albedo squared. Grass, ferns and undergrowth (which cover most of a wood's floor) read the probes
  too, once a vertex rather than a pixel (`CloudShadow.PROBES_VERTEX`), each blade as if it faced up. Light leaks: a pixel on a floor by a wall sits between a probe in the room and one outside,
  so on High it reads the cubes halfway to the probes on either side of it, each way (six reads), and leaves out any
  with a wall or roof between (a cheap stand-in for DDGI's per-probe depth). Fires and lamps (lights in the
  `probe_light` group) light the probes round them: the 16 nearest the camera, at their steady brightness rather
  than their flicker, are traced from every probe within 1.6 times their range (20 m at most) through the cubes,
  so walls keep the glow in (the burning thing's own cubes aside: the flames fill its box), into the atlas's bottom
  block beside the heights; a light that comes, goes, moves a metre or changes by a quarter retraces only its own
  tiles, four a frame. It reaches the browser too, which has no fire lights of its own. The skinned riflemen, whose
  imported material can't read the probes, get a small shader that does what it did plus the probes' terms, and the
  procedural men's flat colours (`LightProbes.probe_surfaces`: every other soldier's uniform, face and kit, and the
  distant men's baked poses copied from them) a twin that does the same; both go through `CloudShadow` like the
  world's surfaces, so a man in a room or an alley has the sun cut and the fill light shut out with the sky as the
  walls round him do, and in a wood takes its green shade, rather than standing in open-sky light. Vehicles and men shut out a little sky round their feet (after Unreal's
  capsule and Frostbite's box occlusion): every frame their footprints, rounded boxes for hulls (half-metre
  corners), darkest along the contact line under tracks and wheels and fading out over a pad of 1 to 1.5 m that
  grows with their height, and faint discs for men (fainter crouched, a longer patch lying down), are
  drawn into a 256-texel map over 96 m round the camera that a pixel reads once and fades out over 1.8 m above the
  ground, so a parked tank sits in a soft dark pool, a man in a faint one, and a hull's deck and a man's head still
  see the sky; a helicopter in the air casts none.
- **Bounce light** (`ssgi_fx.gd`; Settings > Graphics > Lighting: Off / Medium / High; Medium on High, High on Ultra and
  Cinematic): sunlight thrown back off walls, roofs and roads lights what faces them, in their colours, so a sunlit
  wall warms the pavement and the shaded wall across from it, a statue's plinth glows from the square round it and
  the floor of a roofless ruin picks up its sunlit walls. It is screen-space global illumination, a compositor pass
  in Forward+ (the browser build has no compositor and draws without it): at half resolution, 4 (Medium) or 6
  (High) cosine-weighted rays per pixel march up to 8 m through the depth buffer (after Mara, McGuire,
  Nowrouzezahrai and Luebke, "Deep G-Buffers for Stable Global Illumination Approximation", HPG 2016) and bring
  back the light of the first surface facing them; rays that escape bring nothing, since the engine's sky light
  already covers the open sky. Last frame's bounce light, reprojected, is added to what each surface sends out,
  so light carries one bounce further every frame (a wall lit by the street lights the floor beside it in turn).
  What goes round again is the light each surface shows, at 0.8 of it, so each round is weaker by the surface's
  colour and that share, and the gather's cap (below) holds it to what its rays hit: on a still view of a ruin the
  further bounces add about a fifth to the first one's light, gathered in the room's inner corners and wall feet,
  and settle within two seconds with no creep after. The answer is accumulated over up to 16 frames by reprojecting each pixel through
  last frame's camera (so a pan or zoom keeps it), kept only where the same surface was there (depth and facing
  agree) and clipped to this frame's neighbourhood (Salvi's variance clipping, GDC 2016), so moving units and newly
  uncovered ground never trail a ghost; then an edge-aware blur and a joint bilateral upsample (Kopf et al. 2007)
  keep it off the wrong side of an edge. Forward+ keeps no albedo buffer, so each surface's colour is estimated
  from its pixel against the sky light it gets (exact in shade, where bounce light shows; capped in sun). Where
  ambient occlusion has darkened a pixel, that estimate would darken the bounce a second time, so a wall's or a
  room's colour is held to at least a quarter's reflectance in its own hue: contact shadows lift instead of staying
  black. Not level ground's, or a man's or a vehicle's: a cast shadow there is lit by the shade's light alone, so the
  estimate is right, and held up to a quarter the dark grass and near-black gear of a squad took several times their
  own share and lifted grey. Nor gloss black paint's (roughness 0.165-0.235, the bollards'; glass, smoother, and
  parked cars' paint and rain-wet walls, rougher, keep the floor): a dark glossy thing is dark because it is, and the
  square's black bollards came out tan. There the bounce is laid on at half its colour too, since it is pushed
  towards its source's colour past what that shows. On level ground the bounce may raise a pixel by 15% at most, so a cast shadow keeps its
  depth against the sunlit ground beside it (its rays run into the next blades of grass, and overstate what reaches
  it); walls and what stands in their shade keep the full light. A pixel brighter than the sky light alone could make it is taken to be in the sun and its colour is
  read against sky and sun together, so sunlit surfaces aren't veiled. The bounce is laid on at twice physical
  strength, to make up for what the rays can't see off screen and past 8 m, and its colour is brought back towards
  the wall it came from (mixed over many rays it greys). Further off (past 15 m, fully by 50 m, so
  the usual 55 m command height gets all of it) the rays reach twice as far and the light is laid on one and a half
  times as strong again (two and a half at first: capped at what its rays hit, that filled the shade at a wall's foot to
  nearly the sunlit grass's light, a hard brown band from the command height): there a wall is a few pixels tall, and a lift of a few levels in its shade went unseen (the
  first ramp ran out to 90 m and gave the command height less than half). From 55 m at midday, yards, wall feet and
  roofless floors lift plainly while open grass, lit by the sky alone, is untouched (it has nothing near to gather
  from); sunlit surfaces in the frame's brightest fifth gain about 5-7% (linear) on average. However strong it is laid on,
  the light a surface gathers never comes out brighter than the surfaces its rays hit (a yard walled in on every
  side gets its walls' own light, no more), and from afar it was laid on a quarter greyer, so a yard was tinted by its
  wall rather than painted it; once sunlit ground stopped taking it, that went back up to 1.3 times as gathered, so a
  red-brick house reddens the shade at its foot from the 55 m command height. Under cloud the walls have little light to throw, so there it stays subtle. Fires,
  lamps and flashes bounce the same way, since the pass reads the lit frame, flames and all: a burning car throws its
  orange onto the wall and grass beside it, and a shell's flash is thrown about the frame it bursts (the history is
  clipped to what this frame's rays see, so it comes and goes with the flash; cutting the history short on a jump
  was tried and only added shimmer). Rays that leave the screen count as misses, falling back to the sky light like
  any other (taking them as unknown instead, and letting the rest stand for them, lit open ground three times over
  up close, where most rising rays leave the frame): over twelve headings the outer 2% of the frame gets about as much
  as the band inside it, and in a fast pan the edge bands change no faster than the rest. Posts, trunks, foliage and
  soldiers were looked over for leaks and halos and show none; holding each ray's hit to its own step's depth, to
  keep thin things from catching rays that pass behind them, cost a third of the light off real walls and was left
  out. A rough surface also gives the gathered light back as a dielectric's sheen (Karis's split-sum fit), fading
  out on mirror-smooth ones, which the screen-space reflections handle: a few percent of the bounce on rough
  ground, a little more on wet patches seen at a slant. Vehicles and soldiers (what the renderer marks as moving) take only a fill: at most 15%
  again the shade's own light on them, at half the colour, and nothing from rays that run into a man or a vehicle
  (their own body first), so camouflage keeps its colours and their shaded sides their depth; a tank's shaded side
  gains about 5% at midday. The colour
  the gathered light is laid on with is brought back against the sun's own colour, not white: made richer along with
  the rest, the sun's warmth in everything it lights turned the light off a pale wall or lawn orange, and browned
  soldiers standing by it. In the sun the bounce is a few percent of a surface's light at most, and the short rays overstate
  it (from a lawn they run into the next sunlit blades, whose faces turn every way), so where a pixel's light is the
  sun's it is laid on at 0.15: sunlit lawn, decks and roofs gain under 1.5% while the shade beside them gains 11-16%.
  Which pixels the sun reaches can't be read from brightness (a dark lawn in the sun is no brighter than a pale wall
  in shade, and read as shade it was given a yellow near-white colour that tinted the light laid on it orange): the
  engine's shadow maps aren't open to the pass, so at half resolution each pixel facing the sun takes 16 steps
  towards it through the depth buffer, up to 10 m, as far as a house's or a tank's shadow falls on screen (a grass
  blade's own shadow is too fine to see, so a lawn reads as in the sun). That answer is brought up to full resolution
  weighted by how near each half-resolution sample's brightness is to the pixel's, and trusted only when it is sure
  and runs smoothly rather than as a switch; where it is mixed (only near a shadow's edge) the same steps are taken
  again from the full-resolution pixel, so the lift follows the shadow rather than the half-resolution pixels'
  steps (they showed as a sawtooth along a room's sunlit floor). Its sunlight is taken as at least what
  level ground of its facing gets, and the shade's light counts Atmosphere's fill light from the side away from the
  sun, which lights shaded faces turned to it as strongly as the sky does.
  Smoke, dust and flames are drawn over the lit world, and the pass needs them drawn (a flame is a light it
  throws), so it runs after them; with MSAA anything written before them is lost again when they are resolved. A
  picture of the world taken just before them tells it where they are: where they moved a pixel's brightness, the
  bounce light is laid on only in that ratio, so a dust cloud in front of a sunlit tank hides the tank's bounce
  light as it hides the tank (laid on regardless, the hull's outline showed through the cloud), and the fog of
  war's shade, a multiply, darkens it by exactly its own share. Level ground is spared where they darkened it: roads are drawn
  among the see-through things too (their edges fade into the verges), and the asphalt is darker than the ground
  under it, so a road over grass would otherwise read as a cloud; level ground they brightened is under dust or
  smoke. The light each surface sends out is read from that same picture, so a muzzle flash's or a flame's sprite
  doesn't light the gun barrel it hangs in front of; fires and flashes still throw their light off the walls and
  ground their own lights reach.
  At the edges of thin things (a man, a post) where all four half-resolution pixels belong to what stands in front,
  the upsample looks a pixel further out for one of the pixel's own surface; at 3x, soldiers against walls and
  grass showed no halo either way. With the roof
  lifted off a house (as when men are inside), its sunlit floor lights the shaded floor along its walls and the walls
  themselves. The light probes (`light_probes.gd`) shut out sky in streets and rooms and add a coarse bounce of their
  own; with both on, the two mostly complement each other (the darkest 30% of a ruin: probes alone -21%, bounce light
  alone +31%, both +2%; an alley -50%, +147%, +54%), and bounce light gives about a quarter less on top of the probes,
  since its colour estimate still reads a surface against the open sky's light. In a 60 fps golden-hour pan and zoom
  over the town, the bounce light changes about 1 level a frame (on a mean of 4) once the camera's shift is taken
  out, against 2.8 for the whole picture, with no shimmer or crawl; and with the camera still while a squad crosses a field at golden hour, the
  bounce light's mean on the still ground and walls holds within 6% over three seconds and each pixel varies about half
  a level round its own average. Godot's
  own SSIL (the Indirect light setting) and SDFGI (Global illumination) stay as options, but on the RTS camera
  neither shows colour bleed: SSIL mostly darkens corners (over the town it lowered the frame's mean by half a
  level and added nothing visible), and SDFGI lifts the whole frame evenly (its cells are too coarse for a street
  seen from 30 m) and sees only static geometry. Measured at 1600x900 on an RTX 3090, interleaved on the same frozen
  frame: SSIL 0.27 ms and SDFGI 0.83 ms (median of five runs), bounce light on High 0.32 ms (median of three, on
  the final shader); Medium is below what a shared card can resolve (its runs ranged from 0.26 to 0.46 ms). Later,
  with a heavier town and a busier machine (a frame without it 13-17 ms), High read 0.88-1.51 ms (median 1.04) and
  the same without the picture taken before the smoke 0.74-1.65 ms: its cost is lost in that noise. `FL_DEBUG_GI_CYCLE=DIR` saves the
  same frozen frame with each (`scripts/test/gi_compare.gd`), `FL_DEBUG_GI_AB=mode,...` measures what each costs
  the graphics card, and `FL_DEBUG_SSGI_VIEW=1..13` shows the pass's buffers (13: the sun's share, whether the sun reaches it).
- **Cinematic lighting** (`atmosphere.gd`, `cinematic_fx.gd`, `physical_sky.gd`), each part its own setting and all
  of it on the **Cinematic** preset (Ultra plus everything below; for a fast graphics card, screenshots and replays).
  None of it reaches the simulation, so it can't change a battle or its seed.
  - **Adaptive shadows** (on from Medium up): the sun's shadow cascades are fitted every frame to the ground the
    camera can see, instead of always reaching 800 m, so close in every cascade is several times as fine. The fit is
    worked out from the view's corner rays (the idea of sample distribution shadow maps, Lauritzen, Salvi and Lefohn,
    I3D 2011) and split by the practical scheme of parallel-split shadow maps (Zhang et al. 2006); the reach moves in
    tenths, so a still or panning camera keeps its fit and only zooming re-fits.
  - **Shadows from fire and flares**: explosions, muzzle flashes, burning wrecks, illumination flares and street lamps
    are in the `fx_light` group, and the two or six of them that light the most near the camera's focus are lent soft
    (PCSS) cube-map shadows, re-picked ten times a second. A shadow fades in and out over a third of a second
    (`shadow_opacity`) rather than snapping on or off, and the lights shadowed now count for half again when the
    next are picked, so two fires much alike don't trade the shadow back and forth as their flames flicker.
  - **Physical sky** (golden hour, dawn, dusk, haze): each view ray is marched through a spherical atmosphere with
    Rayleigh, Mie (Cornette-Shanks) and ozone, using Hillaire's coefficients ("A Scalable and Production Ready Sky and
    Atmosphere Rendering Technique", EGSR 2020, after Bruneton and Neyret 2008), with the sunlight reaching each sample
    marched too, so a low sun reddens and the earth's shadow rises at dusk; multiple scattering is an isotropic share of
    that light. Its brightness matches the painted sky's average over the dome, so exposure and ambient stay where each
    mood had them, and the copy the battlefield is lit and reflects by is nearly half way to a warm grey so shade
    turns cool without going cyan. The sun's direction is passed in, not read from the light: a reflection probe draws
    the sky with no light. Midday keeps its photographed sky; overcast, rain and night their painted ones.
  - **Volumetric clouds** (`volumetric_clouds.gd`, on in Cinematic and a toggle in photo mode; not in the browser):
    the painted or physical sky's flat cloud layer gives way to clouds with depth, after Schneider ("The Real-time
    Volumetric Cloudscapes of Horizon Zero Dawn", SIGGRAPH 2015). A slab of air over the battle (each mood its own
    base, thickness, deck fill, cumulus-or-stratus, density, variety and towers: `VolumetricClouds.LAYERS`) is marched along each view
    ray over a round earth. Where the cloud is and how thick comes from the cloud shadows' own pattern and drift,
    softened, read where the sun's ray through the slab meets the ground, so each patch of shade on the field lies
    under the cloud that casts it (the shadows spread 3.5 times wider while the clouds are on, to their size); far
    off a second, turned reading keeps the pattern's tile from repeating across the sky. Two baked tiling volumes
    carve it (`tools/vfx/bake_sky_clouds.py`). The pattern is only a wide ramp read through a turbulent offset that
    differs at every height, so the Perlin-Worley shape draws each cloud's edge and no cloud is its outline stood on
    end; the Worley detail then bites the whole surface into small billows and frays the base into wisps (it only
    takes cloud away, so no scraps stand off the surface). Cumulus are flat-bottomed and domed, thin at the base
    and dense towards the top. The ray strides through clear air and takes short steps (18 m near, longer far off)
    from just before a cloud until it has been clear of one a while (Schneider's cheap and full samples). A cloud's
    surface is as hard as the step there can resolve (crisp billows overhead, softer far off, where the finest
    detail is left out too): anything finer than a step would be sampled as grain. Each
    sample is lit by a march towards the sun (Beer-Lambert, its nearest two samples in full detail so billows
    shade one another), a dual-lobe Henyey-Greenstein phase for the silver lining round the sun, a few octaves of multiple
    scattering (Wrenninge 2013), Schneider's 2017 in-scatter term (light gathers in a cloud's body and leaks from
    its edges and creases, so billows stand out bright with dark folds between), a darker base and the sky's light
    from above and below, integrated over each step the energy-conserving way (Hillaire 2016); far clouds sink into
    the sky's haze. The sun's colour lights them, so golden hour and dusk paint them gold and orange against shaded
    sides the colour of the sky. Marching every ray of the view every frame is what clouds cost, and clouds change slowly: so
    the march is done for a map of the whole sky instead (`cloud_dome.gd`: the sky above the eye unfolded onto a
    2048 x 2048 square, half an octahedron, 14 to 20 texels a degree), a strip of it a frame, a whole drawing in
    about a second. The sky shader only reads the map: each view ray is followed to the level the clouds lie on,
    and the map is read in the direction that spot lay in when the map was drawn, from where the eye then was and
    at the wind's drift of then, so the clouds slide past a moving camera and drift every frame between drawings.
    The map is kept twice, one half read while the other is drawn, each from one place and moment so no seam shows
    between strips; a change of weather is drawn all at once. With no sky in view (the command camera's usual look
    down) a strip is drawn only every fourth frame. It costs about half a millisecond a frame with the sky in view and under
    0.1 ms without, whatever the screen's size (it was 1.9 ms at 1080p marched for the view), and the sky's lighting
    map reads the same dome. Each ray's start is dithered by a baked 64 x 64 tile of blue noise (void-and-cluster),
    whose error has no rows or clumps in it, so what grain is left is fine and even. One sky holds several kinds of
    cloud, arranged the way the weather arranges them. Every cumulus has its flat base at the one level where
    rising air condenses (low in the damp of dawn and rain, highest late in a dry afternoon) and most stop under
    the lid of warmer air over the day's stirred layer; the odd one breaks through and towers (congestus). Read
    broader still, the pattern says which stretches of sky are stratocumulus instead: a sheet a few hundred metres
    thick lying under that lid, parted into rounded cells with cracks of sky between, and a lane of clear air
    round it. In a wind the cumulus stand in streets along it, some three kilometres apart, and their tops lean
    downwind. The sun's heat makes cumulus, so each mood has its place in the daily round (`LAYERS`): sheets at
    dawn, heaped cumulus through the day, flattening towards dusk and gone by night. Far above them two flat layers
    are drawn in the sky shader itself from a baked pattern (`cloud_high.png`, `VolumetricClouds.HIGH`): cirrus at
    9 km, sheaves of fine fibres of ice all drawn out one way, brightest round the sun and the last cloud lit at
    dusk, and altocumulus at 4.5 km, a field of small soft cells in ranks with clear sky between them, bright
    rims and grey middles. They are the van of the weather coming on and lie in its order (`vc_system`): upwind
    the cirrus thickens into a white veil of cirrostratus, the altocumulus comes in under it and closes into
    altostratus, one grey sheet (the same that shows behind the breaks in a deck of rain cloud), and the cumulus
    beneath that shade thin out; downwind the sky is clear. A fine day has the weather far off and low in the
    upwind sky, dusk has it nearer, rain is under it. (The real order takes hundreds of kilometres; here some
    thirty, so one sky shows it.) `FL_DEBUG_VC_ONLY=cumulus|sheet|cirrus|veil|alto|altostratus` draws one kind alone. A broad second reading of the pattern
    leaves stretches of sky sparse and heaps the cumulus up in others. A deck's base hangs lower where it is
    thick and lifts where it thins, so overcast and snow skies show swags and brighter gaps. The sky's own flat cloud layer and the soft cloud banks round the mountains are hidden while
    these clouds are drawn. Midday trades its photograph for the scattered or
    painted sky, whose clouds would clash. The camera and the dome's own eye reach the sky shader through globals
    (`vc_eye`, `vc_dome_from`, `vc_dome_wind`), so neither moving the camera nor a new drawing re-renders the sky's
    lighting.
  - **Time passes** (`time_of_day.gd`, on in Cinematic): the battle's light moves on as it goes. The battle opens at
    its mood's hour (dawn 07:00, midday 13:00, golden hour 16:30, dusk 18:30, night 01:00) and the clock runs six
    times as fast as life, so golden hour reaches full night in about forty minutes and a night battle sees the sky
    pale towards dawn after an hour and a half. The sun follows a smooth path (Catmull-Rom through each daylight mood's
    own sun, on round below the horizon) and each mood blends into the next; twilight goes with the sun's depth below
    the horizon, not the clock (night from 12 degrees down). Below dusk's own sun the sunlight reddens as it sets;
    after sunset comes a blue hour (sky, air and land go blue with the sun 4 to 7 degrees down), and the exposure
    opens up over the dark gap before the moon is up, more under the physical sky, which darkens faster. The sun's
    light fades out and the moon's in, handing over only while neither lights the ground. With Physical sky on, the
    scattered sky carries dusk on past sunset (its battlefield light going from warm grey to the clear sky's blue)
    and fades into the painted night (stars and moon) as the sun sinks from 4 to 11 degrees down; midday's
    photograph fades in and out either side of 13:00, the scattered midday sky calibrated to its brightness
    (`tools/sky_calibration.py`). Lamps in windows, street lights, the night's flares, stars, the eye's night vision,
    sun shafts, water, smoke, fire light, mountain clouds, cloud shadows and the fog of war's shade all follow the
    blend (`Atmosphere.by_mood`). The light is a pure function of the battle's time (`World.time`, the host's) and
    the mood it began in, applied in two-second steps: every player with it on sees the same sky at the same
    moment, a replay or seed brings it back, and the sky's lighting is re-rendered only once a step (measured: no
    extra GPU time in the frames after a step). The hills' baked sun shadows follow the sun once it has moved two
    degrees (re-baked a few hundred cells a frame), and the mountains' reflection is re-captured every three quarters
    of an hour of clock. The meadows keep drying on the slopes facing the sun the battle began with. Rain, overcast
    and haze are weather and hold, and night stays looks only: nothing in the simulation reads it. Photo mode's time
    of day still overrides the light while it's open. `FL_DEBUG_TOD=1` prints each step and the GPU time after it;
    `FL_DEBUG_TOD_AT=S` and `FL_DEBUG_TOD_PACE=N` light a battle as it will be S seconds in, N times as fast.
  - **Camera and lens** (Settings > Lighting & Look): compute passes run on the HDR scene just before it is
    tonemapped (a `CompositorEffect`, Forward+ only), at a quarter of the resolution except the final composite.
    Sun shafts are a radial blur of the open sky near the sun (Mitchell, GPU Gems 3, 2007). Lens flare and glare:
    a Karis-weighted bright pass (Jimenez, SIGGRAPH 2014) feeds ghosts and a halo mirrored through the lens centre
    (Hullin et al., SIGGRAPH 2011, as approximated in screen space by Chapman), anamorphic streaks from the hottest
    cores only (Kawase's streak filter, GDC 2003; the halo too, so the sun throws a ring and a nearby fire doesn't), and the glare round each light lighting dust and grease on the
    front glass. Local exposure pulls the scene's large-scale brightness towards its average and keeps the detail on
    top (Durand and Dorsey, SIGGRAPH 2002), with the base blurred cross-bilaterally at quarter resolution and brought
    back edge-aware (joint bilateral upsampling, Kopf et al., SIGGRAPH 2007). Eye adaptation meters the frame
    (centre-weighted) and follows it quickly towards a flash and slowly back into the dark (Pattanaik et al., SIGGRAPH
    2000), relative to the scene's own long-term level so a night battle stays night; at night, dusk and dawn colour
    drains towards a cool grey as the rods take over (the Purkinje shift, after Thompson, Shirley and Ferwerda 2002).
    Each time of day is exposed a little brighter than its sky alone would suggest (a quarter brighter by day, a fifth
    at dusk, hardly at all in snow and not at night), so a sunlit street's mid-tones sit where a photograph's do, and
    the post pass split-tones the picture: cool shade and warm light, strongest with a low sun and hardly any under
    cloud, keeping each pixel's brightness (and none for the black-and-white look); this works in the browser too.
    Film look adds halation and contrast-adaptive sharpening (AMD FidelityFX CAS). Every pass scrubs NaN and infinite
    pixels, so a bad one can't be smeared across the screen. The browser build has none of these (its renderer has
    no compositor) and hides them.
  - **Heat haze** (Camera and lens; `heat_haze.gd`, the heat pass in `cinematic_fx.gd`): the air shimmers over fires
    and burning wrecks, over the engine decks of vehicles with their engines running and out of their exhausts (a
    helicopter's turbines too, beaten down by its rotor), and for a moment round a blast, a tank gun's muzzle and a
    launcher's back-blast. Each source is a blob of hot air stretched along its axis (a Gaussian: up for a fire, out
    of the pipe and up for an exhaust). `FireViews.heat_sources` and `Vehicle.heat_sources` add them every frame, the
    models mark their exhaust mouths (`VehicleModels.exhausts`), and the 48 in view that would show the most go to the
    graphics card. At quarter resolution the heat pass integrates each one along every view ray in closed form, cut
    off where the ray meets the scene, so whatever stands in front of a fire is never bent by it; the turbulence is
    noise carried up the source's axis in the world, and the bend is sized in metres at the hot air, so nearer haze
    bends more and haze too small on screen to read is left out. The composite then bends only what lies behind the
    hot air, and never pulls in the sky or anything in front of it. With Reduce motion on, the air holds still.
  - **Motion blur** (Camera and lens: Off / Objects / Objects + camera; Cinematic: Objects): the reconstruction
    filter of McGuire, Hennessy, Bukowski and Osman ("A Reconstruction Filter for Plausible Motion Blur", I3D 2012)
    with Jimenez's refinements (SIGGRAPH 2014), four more passes in `cinematic_fx.gd`. Each pixel's movement comes
    from the engine's velocity buffer (drawn only while the blur is on: `needs_motion_vectors`); the camera's share
    is found by reprojecting the pixel's depth with last frame's camera and taken out, so on Objects a commander's
    pan stays sharp while rotor blades, flung bodies and debris still smear (Objects + camera puts 60% of the pan
    back, none with Reduce motion). The blur is half a frame long (a 180-degree shutter), at most 32 pixels: the
    longest blur in each 32-pixel tile and its neighbours tells each pixel how far to look, and 14 jittered samples
    along it are weighed by depth and speed, so a blurred foreground smears over the background and not the reverse.
    Godot's velocity buffer holds where each pixel was less where it is, in uv (measured: `FL_DEBUG_CINE_VIEW=7`).
- **Rain on everything** (`Mats.SURFACE_SHADER`, the `rain_wet` global; `Atmosphere._wet_tick`): in the rain the
  vehicles, buildings, sandbags and gear standing out in it take a film of water, as the ground and streets
  already did (after Lagarde, "Water drop 2b: dynamic rain and its effects", 2013). Rough, porous stuff (cloth,
  timber, concrete) darkens as water fills its pores and gains little gloss; paint and metal barely darken but
  take a glossy film. Upturned faces soak most, faces turned down stay drier, and water runs down walls and hulls
  in streaks. A battle that opens in the rain starts soaked; rain that sets in mid-battle wets things over 30 s,
  and they dry over three minutes once it stops. It costs a few instructions per pixel, so every preset has it,
  the browser too.
- **No sun under a lid of cloud** (`Atmosphere.SUN_DISC`): in rain, overcast and snow the painted sky draws no sun's
  disc (only the broad glow round where it is) and the sunlight throws no mirror highlight, since there is no disc to
  mirror; wet glass, paint and puddles show the cloud from the sky's reflection instead. Before, a near-mirror wet
  windscreen caught the light's highlight at thousands of times white and the lens flared from it (the engine hardly
  widens a directional light's highlight for its angular size). Haze halves the glint; the light itself still lights,
  and Time passes blends it with the mood. `FL_DEBUG_FLIP=sun_disc` shows a held frame with the old disc and without.
- **Under a roof** (`rain_cover.gd`, `Mats.RAIN_COVER`): rain falls near enough straight down, so a roof (a
  house's, or the one on a barracks, factory or research post) keeps it off what's under it. Its walls stay dry up to the eaves, and its gable ends up under the barge
  boards, but for a ragged band about half a metre high at the foot of each outside wall that the drops splash
  back onto; the rooms, floors and furniture inside stay dry, and no drops burst or run there. A ruin with its roof
  fallen in takes the rain like the street. One float texture holds it: 4 m squares across the map, each naming
  the (up to four) roofs over it, then each roof's middle, axes, wall faces, eaves, floor, pitch and form (as
  its model was built), so the dry edge follows the roof's own underside (`BuildingRoofs.underside`) out to its
  eaves whatever the squares. It's rebuilt when a roof comes down.
- **Falling rain** (`Mats.RAIN_DROPS`, the `rain_fx` global; `Atmosphere._rain_fx_tick`): while it's still
  coming down, drops land on everything (after Lagarde's "Water drop 2a/2b", 2012-13, procedurally rather than
  from flipbooks). In puddles, ruts and gutters, and faintly on wet soil and asphalt, each lands as a ring that runs
  out 10 to 21 cm, a packet of crests 6 cm apart, sized and timed by its own drop. On roofs, decks and helmets each
  bursts as a crown of spray a centimetre or two across for a few hundredths of a second. Here and there down a
  hull's side or a wall with no roof over it, about one a metre, a rivulet runs, a bead sliding down it every two
  metres or so at its own slow pace with a wet trail behind, catching the sky on its swollen head; a vehicle
  carries its rivulets with it. All of it is laid out in world cells, one drop
  to a cell per period, so a pixel looks at one cell; it fades as it shrinks under a pixel (where puddles keep a
  rougher face in its place), so from the command camera's height nothing shimmers. Effects Medium has the rings
  and crowns, High adds a third layer of rings, denser crowns and the rivulets; Low has none of it. The browser
  lights the ground per vertex, so there it has the crowns only.
- **Lightning** (`lightning.gd`): every half a minute or so a strike lands somewhere ahead of the camera, a few
  hundred metres to a couple of kilometres out. The channel is a stepped leader's random walk down from the cloud
  base, kinked again at finer scales and forking as it goes, drawn as ribbons that face the camera, stay a few
  pixels wide at any range and glow far past white, so the glow blooms them; it grows down in a frame, then two to
  four return strokes flicker it over a few tenths of a second. The cloud base lights up round it (the sky shader's
  `flash`), the rim light swings round to shine from the bolt's side, and on Forward+ a light low on the channel
  lights the ground beneath. A near strike lights the field far more than a far one (falling off as 500 m over the
  distance). A third of the flashes stay in the cloud as a dimmer crawler along its base. The thunder comes as late
  as the nearest part of the channel is far (343 m/s), from its direction, a crack close by and a low, quieter
  rumble from kilometres off. `FL_LIGHTNING_EVERY=S` strikes every S seconds; `FL_DEBUG_LIGHTNING=1` prints each
  strike and its thunder.
- **Rain on the lens** (Camera and lens > Lens flare; the composite pass in `cinematic_fx.gd`): when the camera
  faces into the rain, drops gather on the front glass, sit a few seconds and dry, and now and then one runs down it
  leaving beads behind. Each is a small lens showing the scene behind it flipped, shrunk and out of focus, darker
  at its rim. Looking down from the command camera, the glass stays dry.
- **Level-of-detail cross-fades**: a vehicle and its distant single-mesh stand-in (`Mats.add_distance_lod`), cab
  glass, the street's fine stones and distant blast clouds dissolve into each other over a few metres (Godot's
  dithered visibility-range fade) instead of popping as the camera zooms.
- **Levels of detail in merged scenery** (`Mats.LOD_LADDER`, `Mats.lod_surface`): everything merged into one mesh
  (scenery blocks, a house, a decor chunk, a tree's shape) keeps levels of detail made of its parts' own, which the
  engine picks for the view and the sun's shadow maps alike: a scanned trunk or bough brings the lighter versions
  its import baked (weighted lighter under a crown, boughs going altogether far off), a crown of leaf cards thins
  card by card, and a kit part (a sill, gutter or post) goes once it's thinner than half a pixel. Each level only
  lists which of the mesh's corners to draw, so it costs index memory, not vertices. A low view across the town
  draws about a fifth fewer triangles in view and in its shadows. `FL_DEBUG_NO_LOD=1` merges without them, to compare.
- **Wildlife** (`wildlife.gd`), drawn only on each player's own screen and never simulated or sent by the server,
  so it can't change a battle or its seed. Flocks of sparrows and starlings (pigeons about the town) feed on bare
  ground - tracks, yards, pavements, mud, shell holes, where the grass doesn't hide them - hopping and pecking,
  and move on now and then; hares graze in the open; deer graze at the edge of the woods, a coyote or a pair goes
  about the country and, rarely, a black bear (now and then with a cub) forages deep in the trees; rats run along the walls in town and keep to their own
  stretch of it; crows and buzzards turn circles overhead (gulls along the coast), throwing shadows; fish swim
  under the surface of the rivers and ponds and sometimes jump; mallards paddle and upend to feed; dolphins
  cruise the open sea, rolling up through the swell to breathe and now and then leaping clear. Crabs sit about a beach's sand
  and go a few quick paces sideways; when a man comes within a few metres, or a round lands near, they run
  sideways down the beach and are gone under the water. Sanderlings, small pale waders, work along the
  same beach in a flock at the very edge of the swash: they run down the sand after each wave as it draws
  back, stab at what it uncovered, and run up again just ahead of the next (Wildlife asks WaterView how
  high the swash stands, `swash_at`); a man coming near puts them up like any other flock. At night the
  small and soaring birds roost, bats come out and so do more rats; in the rain fewer birds fly. They take
  fright at gunfire, shells and rockets (Fx tells them), rounds cracking past or striking near, grass fires,
  falling trees, low helicopters, a death among them and at the men and vehicles the local player can see coming
  near - never at a hidden enemy - and a flock goes up with a rush of wings (the flocks nearby going up after
  it), a rat runs for a hole in the nearest wall, a hare zigzags off, fish dart away, crows and gulls make off.
  Deer, coyotes and bears notice from further off: at the edge of that distance they stop and stare (a bear rears
  up on its hind legs for a look), and nearer, or at a shot, they run - deer bounding with their white tails up,
  for the most wooded ground nearby, a coyote straight away until it stops to look back. At peace a herd keeps to
  its ground: deer graze, step on and look up, a coyote trots its round, sniffs and pounces on mice in the grass,
  a bear ambles nose down; and a herd drifting out of the trees turns back for them. They walk, trot and gallop on
  legs the shader swings (each gait with its own footfall order), lower their heads to graze and lean with the
  slope. They're seldom seen - each kind only gets a chance to turn up now and then (a bear least often, and not
  in the snow) - and never in or by the town.
  They can be killed, only for the eye: every shot's path is tested against the animals round it (group first,
  then each), and a round through one, or a blast close by, kills it in a puff of blood and feathers - the round
  flies on as it would have. Birds tumble out of the air, the dead lie on their sides where they fell (up to 30,
  cleared out of sight later), fish stunned by a shell in the water float up belly-up. Calls: birdsong, a coo, caws, a gull's cry, a
  squeak, the splash of a fish or a dolphin. Only the camera's surroundings are alive: whatever falls behind is
  moved on ahead out of sight (birds fly in), so the cost doesn't grow with the map. Each kind is one MultiMesh
  written in one go a frame, with wings, tails and flukes moved in the shader; groups off the screen aren't
  drawn. How they look comes from the shader too, at no cost to the frame: each is countershaded (dark above,
  shading to a pale belly round the flanks, as nearly every animal is), with a grain of fur or feathers from a
  little noise, a sheen where fur catches the light at the edge, wet-skinned dolphins, and fish painted by species in the shader (a perch in the rivers, olive with dark
  bars and orange lower fins; a mackerel at sea, wavy black stripes over its back) on silver scales, with eyes, a
  mouth, a gill line, a line down each side and rayed fins. Bucks
  carry antlers (the same deer mesh: a doe's fold away inside the head); a bird on the ground stands on its
  legs, head up, wings folded along its flanks (in the air the shader draws the legs up into it); a leg carries
  the coat's colour down from the body. Settings > Graphics > Wildlife: Plenty, Some or Off (Off on the Low preset).
  Levels of detail: every kind is built three times, at falling cost, and each animal is drawn from the level its
  distance calls for, measured against its size (a sparrow drops its detail far sooner than a bear). Near, everything:
  eyes, a bird's toes, a deer's muzzle band and brow tines, a fish's paired fins, round legs and the full grain of fur
  and feathers in the shader. Middle distance: the eyes, toes and small fins go, bodies and legs are lofted from fewer
  sides, the grain stops and only the coat's colouring and markings remain. Far: the plainest silhouette, with
  markings gone too and fish just silver. Each level is a batch of its own, so the choice costs a distance check per
  animal and at most two more draws per kind; the far level carries a quarter to a half of the near one's triangles. The
  ranges follow Settings > Graphics > View distance / detail (Near 0.6x, Medium 1x, Far 1.5x).
  How they move and keep together: a flock in the air has no leader. Each bird steers for its own place in a loose
  cloud (thicker in the middle), matches the others' speed and keeps a wingspan off its neighbours, each a moment
  late, so the flock stretches, bunches and ripples through a turn, the birds banking into it; sparrows dip and rise
  as they bound. Frightened, the birds nearest the danger go up first and the rest follow in a wave; coming down,
  the front ones land first, about where each was in the flock. A feeding flock works slowly across the field in
  one direction, the starlings and pigeons left at the back flying over the rest to the front, and birds look up
  now and then. Ducks fly in a line or a ragged V and paddle in file. Fish are shoals of small fish packed close or
  two to four big ones about loosely together; each swims in flicks and glides, and a fright scatters the shoal
  outward in a burst before it closes up again. Buzzards and gulls climb circling in rising air, then glide off
  straight, sinking, to the next; crows go in twos and threes, and companions share a circle and leave it one after
  another. Dolphins weave and change places in the pod, a calf staying close.
- Ambient sound: wind that grows a little as you zoom out (air rushing past and a hollow howl, in gentle,
  irregular gusts: a bed under the battle, never a swell like surf), and a distant battle heard a gun at a time
  (`Atmosphere._far_guns`: one of five far-off guns, single, paired or a ripple, or once the fighting is hot a far
  machine-gun burst, at random times and pitches), the odd one every half a minute on a quiet field and one every few
  seconds in the thick of it. No loop: the old eight-second one repeated its thumps and droned like the sea.
  After dark the gun is seen before it's heard: its flash lights the skyline over towards the other battle (one side
  of the sky for the whole battle), a warm glow on the haze along the horizon and the undersides of the low cloud
  over it, a blink and a second round a third of a second behind, and the sound follows a second and a half to six
  seconds later, quieter the further off (`Atmosphere._gun_flash_tick`, the sky's `gunflash`;
  `FL_DEBUG_GUNFLASH=K` holds one up where the camera looks).
- Sound travels (`Sfx.play`, `Sfx.travel_time`): a bang is heard when its sound reaches the player, at 343 m/s
  from the ground the battle camera looks at (`Sfx.ear`, set by `RtsCamera`; from the camera itself in any other
  view), so a shell 300 m off flashes and is heard most of a second later. Closer than 25 m it's at once, and no wait
  is longer than 1.25 s. Big bangs (`Sfx.ROLLS_ON`) also roll on past the 300 m reach of the positional players as a
  muffled far-off thump (`far_boom_*`, one bang with the hills answering), fading in over the last stretch of that
  reach and out by two kilometres. A rifle or machine-gun round passing within 6 m of the player, zoomed in closer
  than the usual view or through someone's eyes, cracks overhead before its shot is heard (`Fx._near_miss`,
  `snap_*`: a supersonic N-wave and a tearing hiss). The film's buses keep their own microphone timing.
  `FL_DEBUG_SOUND=1` prints each battle sound, how far off it's heard and how long it takes to arrive.
- Camera shake (`RtsCamera.shake`) is trauma: blasts add to it and the view moves by its square on smooth noise,
  sideways, up and a little roll, so a grenade nudges and a heavy shell close by throws the view about, and it dies
  away quickly. The ground wave arrives with the bang (`shake(amount, delay)`), a heavy shell is felt further off
  than a light one, and the jolt is scaled to the camera's height so it reads the same at any zoom.
- Music (`music.gd`): recorded orchestral pieces (`assets/audio/music/`), one at a time, crossfaded. The menu has a
  theme for piano, solo horn and strings. A battle plays quiet pieces while little is happening and combat pieces once
  the fighting is hot; it goes back to the quiet ones when the fighting dies down or a combat piece has played
  through, and between quiet pieces it rests and leaves the battlefield to the wind. Victory and defeat each have a
  short piece of their own. On the website each piece is downloaded when it's first played.
- Separate volumes for music, effects, ambience and the interface (Settings > Audio).
- Art direction: minimal modern-military hard-surface. Every box is chamfered so its edges catch the light; the
  palette is muted (low-contrast camo at a realistic scale, near-solid vehicle paint, parkerized gunmetal, faded
  civilian paint, weathered concrete, subdued ID panels and faded flags).
- Soldiers (`soldier_model.gd`, `body_mesh.gd`) are sculpted from lofted cross-sections (a deep chest tapering
  to the waist, muscle on the limbs, a squared jaw and brow, gloves and boots) and dressed in today's issue kit, to
  sit beside the imported riflemen. The Coalition wear slate combat uniforms under square-cut plate carriers with a
  cummerbund and magazine pouches, black webbing, a dump pouch on the thigh, knee pads, and a camouflage-covered
  helmet with goggles and a radio headset (or a field cap). The Rebels are irregulars: balaclavas with goggles
  pushed up, berets pulled down over balaclavas, ushankas, field caps, watch caps and shemaghs, field
  jackets worn long with turned-up collars and breast pockets, sleeves rolled on some, AK chest rigs or
  bandoliers. Each side reads at a glance from the camera: cool slate against warm olive and khaki. Kit worn
  over the body follows its shape (straps, pads and plates sit on the cross-sections they cover). Weapons at real
  size: M4A1 with ACOG, Mk18, AKM, M249, PKM, AT4, RPG-7 with its grenade, 60 mm mortar.
- Carried kit sits in standard attachment sockets (forward -Z, top +Y, origin at the balance point): launchers
  slung diagonally across the back, or level on the right shoulder with both hands on the grips to fire.
- Vehicles: real tyres and hubs, segmented skirts, bins, sights, lights; the Humvee is an M1151, the BTR a
  boat-hulled 8x8; each vehicle is merged per moving part (hull, turret, wheels, rotor).
- Every surface is a procedural material: plaster with brick showing through, concrete panels, corrugated metal
  with rust streaks, plank walls, HESCO baskets, camouflage on uniforms and vehicles, canvas, bark. Sandbag walls are
  stacked from individual bags in proper courses, FOBs and camouflage nets throw dappled shadows, trees sway.
  Defences sit in the ground: trodden earth round the nests and pits, earth banked against the bunkers up to their
  slits.
- Camouflage (`camo.gd`): uniforms are printed, not tinted: hard-edged motifs at their real size, laid out so a
  blotch runs on unbroken round a sleeve or a helmet, each man cut from a different part of the bolt. The patterns
  follow real issue: woodland, leaf, three-colour desert, fleck dots, square-pixel digital, tiger stripe, rain
  dashes and multi-terrain, plus the Coalition's tonal slate. The Coalition wear their slate (the detailed riflemen
  its digital form); a Rebel's jacket and trousers are surplus from anywhere, often two different patterns, or
  plain. On the imported character the shader reprints the cloth in its texture space, keeping its folds, and its
  black webbing takes the man's rig colour. Detail too fine to see fades to the colour the print averages to.
  The Coalition's concrete bunker is painted over in
  big disruptive blotches of three colours, green, brown and black, running on
  across walls, corners and roof, sun-bleached on top and flaked through low down. Camouflage nets are garnish
  cut into leaves, each turned its own way, tied to a diamond cord mesh and printed in blotches, woodland for the
  Coalition and desert for the Rebels; the FOB's net is pitched over the block on its poles and hangs to head
  height.
- Vehicles are built from sloped, lofted armour: road wheels that turn, tracks, mantlets, cupolas, stowage, rotor blur.
  On the Abrams, T-55 and Bradley, each track cycles independently and its road wheels follow the ground under that side.
  Hinged shoes retain their place around the track. The T-55's upper run rests on its road wheels and sags in the gaps.
  Dust rises from the end of the contact patch that leaves the soil and switches ends in reverse.
  Rolling noise follows belt travel, including pivot turns, and falls silent at rest while the engine idles.
  Moving Abrams and T-55 tanks leave a faint exhaust trail at the outlet. Damage vents fire and soot through the engine grille, including on the wreck. Each eddy uses the heat and opacity baked from the same volume, so its bright base rolls into darker smoke.
  The ridge camera cuts from the eyepiece to the firing muzzle on discharge, then looks down over the tracks. Nearby shots and impacts jolt the lens when camera shake is enabled.
  The Abrams has a turbine note and the T-55 and Bradley use a diesel recording. Both tanks have a recorded gun report
  and elevate and recoil their main barrels independently of the turret. The visible cradle eases into elevation changes and brakes as it settles. A modern tank's or carrier's gun is stabilised (`Vehicle.gun_stabilised`): it stays on its line while the hull pitches, rolls and brakes under it. The Abrams has recessed wheel pressings,
  a second row of rim fasteners, stencilled turret bins and strapped canvas rolls. Its rolling loop comes from
  a moving Abrams and blends with the turbine as the hull accelerates. The ridge film uses fictional breakaway
  plates to show a dent and a tear, with the damaged skirt moving at its upper attachment.
  Paint, wear and grime on vehicle fittings follow the part as it moves.
  The ridge film opens above an Abrams and a T-55A, then cuts to an eyepiece mounted on the Abrams turret. Its lens opens wide on the far crest
  and zooms in while the etched reticle stays fixed in the glass.
  Sound is muffled inside the tank. Each contacting track shoe leaves a paired pad impression and presses down the grass it passes over. Each driver chooses among local relay and supply posts.
  A second relay claim unlocks the forward objective for either crew with a claim of its own.
  Reaching it wins the encounter and triggers the finishing impact. A camera beside the ridge holds on the struck vehicle before and after the hit. The film uses the same tank knockout event, fuel burst and burning-vehicle particles as a match. The short flash stays on the hull above the ground, and the hull settles on its suspension. Fuel smoke uses the baked directional lighting maps, with motion-vector interpolation in close views. A fuel vent releases billows at a steady rate as the smoke thickens or thins. The closing camera frames the surviving tank from the side of its turret, keeping the barrel in view as the hull turns.
  The T-55A has a grainier finish on its cast turret and rolled rims on its painted rear drums.
  In a match, hard hits can bend the skirt on the struck side. A complete repair straightens it.
  In a match, both the Abrams and the T-55A keep their last turret bearing on destruction and carry visible plate damage onto the wreck. The burn spreads over the original paint from the engine deck until the whole hull is burnt out. Cannon hits land on the battle clock when the tracer reaches its destination. A hull contact produces a metal strike, and nearby soft terrain takes paired tread prints. Select either tank and press F10 to cycle to its periscope.
  Its wreck rests on the grade beneath the front and rear of both tracks.
- **Shared vehicle finishes** (`vehicle_materials.gd`, `assets/vehicles/surfaces/`): armor paint, aircraft
  coatings, civilian clearcoat, marine paint, rubber, canvas, exposed metal, glass, nonslip decks and charred
  wrecks use distinct roughness and reflection settings. Eight shared, mipmapped detail maps (six derived
  from ambientCG CC0 sources) add fine relief without requiring UV unwraps. RHIB decks have raised tread;
  selected trawler fittings use nonmetallic rust over exposed steel. Paint is nonmetallic; texture and lower-body dust
  stay attached to the model as it moves or climbs. Faction palettes and distant merged meshes are retained.
  Eight companion normal maps retain the bundled CC0 surface relief; all 18 profiles tune weathering,
  roughness and grain independently. Metal brushing, canvas weave, moulded rubber, timber fibres and
  charred surfaces use separate treatments, filtered at distance.
- **Shared antennas, mirrors and gun tubes** (`VehicleFittings`): land-vehicle radio whips have bolted feet, rubber boots and spring mounts. Nearby visible whips lean with travel, braking and lateral acceleration, then settle; one visual spring per vehicle drives their pivots without physics bodies. Rear-view mirrors share jointed arms, moulded housings, seals and reflective faces. Major tank/artillery gun tubes use open bores, muzzle crowns and segmented thermal sleeves, while retaining family-specific extractors and gun pivots. The T-55 keeps its bare tube.
- **Shared service fittings** (`VehicleFittings`, `VehicleCloth.bag`): truck and Hunter radiator grilles have recessed cores and angled slats; HEMTT and Tempest exhausts have open, soot-lined outlets and heat shields. Shared rubber mudflaps have curved lower edges, ribs and clamps. Padded vehicle stowage uses softened canvas shells, sewn welts and retaining straps. These parts join the existing opaque material bake.
- **Material-aware panels** (`VehicleBody.panel`, `VehicleCloth.panel`): painted and metal panels
  include folded edges, gaskets and fasteners; fabric uses draped meshes, hems and filtered stitching;
  rubber/plastic use chamfered moulded sheets; wood keeps its grain and glass uses fitted seals.
  HEMTT, Zamak and Tempest troop canopies share cloth bays fitted to their own support profiles.
  Baked military body pieces retain edge coordinates for broken paint rubs and primer chips;
  upright paint has restrained runoff streaks. Vehicle camouflage uses larger separated colours,
  while aircraft paint is matte. See [military exterior comparisons](military-exterior-review/README.md).
- **Shared vehicle bodywork** (`vehicle_body.gd`): curved helicopter skins share crease-aware normals
  without moving the vertices beneath fitted glazing. Skin joins and flush fasteners follow the hull;
  deliberately angular stealth sections remain faceted. On the Black Wasp, the curved canopy catches the light along its rim and reveals the pilot and seat beneath. HEMTT, Zamak and Tempest families share pressed
  door panels, gaskets and fasteners, with shaped louvres on Zamak bonnets. Family builders retain silhouettes.
- All HEMTT, Zamak and Tempest bodies share open cabs with seats, dashboards and steering wheels
  behind separate transparent panes. Offroad pickups, hatchbacks and SUVs have open glasshouses with
  their original window outlines and painted pillars. Glass switches to opaque panes beyond 100 m;
  wrecks lose intact glazing. Rounded tyres, recessed rims and rotating tread extend across shared
  wheeled models, with finer road tread and smooth aircraft tyres. Tracked road wheels share twin tyres, recessed discs and hub bolts while retaining
  family-specific spoke patterns and sprockets. HEMTT and Zamak cargo covers share draped cloth and fitted restraints.
- **Shared helicopter rotors** (`vehicle_rotors.gd`): main and exposed tail rotors use tapered airfoil
  sections with spanwise twist, gentle droop, shaped swept or paddle tips, erosion strips and muted tip
  markings. Forked grips, hinge pins, pitch links and a stepped swashplate add depth to rotor heads.
  A dedicated matte nonmetallic finish separates composite blades from painted fuselages and metal hubs.
  Conventional, tandem and coaxial assemblies keep their existing blade counts, pivots and blur switching;
  enclosed ducted fans remain specialised. Detail is most visible while stopped or turning slowly.
- **Reusable vehicle components** (`vehicle_wheels.gd`, `vehicle_tracks.gd`, `vehicle_frames.gd`,
  `vehicle_glazing.gd`): running and spare tyres share profiles; tank and ED-1 track shoes follow each
  vehicle's own outline. Frames, struts, rails and window seals use common builders. Clear panes require
  an open cab; armoured panes stay opaque. Parked civilian cars have fitted windscreens, divided side
  windows and mirrors. See [the component guide](vehicle-components.md), [construction inventory](../tools/vehicles/README.md), and [30-technique review](vehicle-construction-review.md), and [shared equipment detail pass](vehicle-detail-40-review.md).
- **Shared guns and turret fittings** (`vehicle_weapons.gd`, `VehicleMounts`, `VehicleFittings`): heavy,
  medium and grenade machine guns, autocannon, coaxial ports, rotary barrel clusters and missile launch
  tubes each have one builder, used by every family that carries them; muzzle markers and turret pivots
  stay where they were. Autocannon tubes step down from a thick chamber end, carry a barrel clamp and end in a
  ported brake, a plain crown where the real gun has none (the M242), or a conical flash hider (the ZU-23, the
  KPVT); a machine gun's ammunition can stands open beside it, its lid off, and the belt (brass
  rounds in blackened links) lies in the can's mouth and rises over the lip into the feedway; the .50 has its feed-cover latch and retracting handle, the cooling
  holes through its barrel support, its trunnion block and side-plate rivets and a flash hider flaring to the
  muzzle, and spade grips that loop off its back plate round the butterfly trigger; the 7.62s are cut to an M240's
  slim proportions, with a slotted flash hider and front sight, the gas block and the bipod folded under it; the
  DShK carries its anti-aircraft ring sight. Gun shields with ballistic windows (the Humvee's O-GPK, the Abrams
  loader's) hold their glass as real ones do, a block a hand thick clamped behind the plate, dark and green. The
  guns themselves are phosphated steel, near black and
  matte, scuffed where hands and belts wear them. Each
  builder notes its gun, so the finished model lifts the machine gun onto a cradle the crew can lay. Turret race rings, sight heads, commander's cupolas, reactive armour bricks,
  rectangular hatches and bore evacuators are shared across the armour; helicopters share rotor masts and
  turbine exhausts, and aircraft and boats share red/green sidelights and dome lights. Trucks share fender
  sheets and saddle fuel tanks; rolled tarps are common stowage. See "Twenty shared components" in
  [the component guide](vehicle-components.md).
- **Gun stations as the real ones are built**: each family's guns are the weapons it really carries and work
  as their mounts do.
  - *Remote weapon stations* elevate whole: the gun, its sensor head (thermal, day-camera and laser windows
    under an armoured door) and its ammunition box ride one cradle, a chute of links arching over the yoke into
    the feed. NATO's (CROWS, the Samson pair) carry the .50 and the Mk 19; CSAT's (Arbalet pattern) the Kord and
    the AGS-17 with its finned barrel; the AAF's the .50 and the GMG with the box hung outboard.
  - *Pintles and rings* carry open cans and belts on the side each gun feeds from (a PK from its right).
  - *Tank roofs*: the Abrams loader's armoured gun shield with its windows, the Merkava's loader's and
    commander's MAGs, the T-100's remote Kord on its cupola, the T-55's DShK with its ring sight.
  - *Cannon mounts*: the Gepard-pattern velocity sensor behind the brake and the gun houses rising with the
    35 mm, the Marshall's mantlet and coax rising with its 40 mm, the Rh 202's twin feed, coaxial guns in
    armoured port collars.
  - *Boats*: the SURC's after gun on a yoke behind an armoured shield, the trawler's DShK behind a scrap
    shield, the patrol ship's .50s on braced stanchions with brass bags, the Mk 38 with its sight head.
  - *Aircraft*: the Ghost Hawk's door guns on swing-out arms, feeding from inboard; the Little Birds' guns on
    pylons with chutes; the gunships' guns through bolted port plugs and rubber boots, the 40 mm ending in the
    Bofors flash hider.
- **Second construction pass** (shared builders across `vehicle_cargo.gd`, `vehicle_aircraft.gd`,
  `vehicle_fittings.gd` and others): engine-deck grilles, track skirts and return rollers, smoke banks and
  lamp units are shared across the armour; trucks share cargo beds, box bodies with doors, roller shutters
  and ladders, pedestal gun mounts, roll cages, bull bars and wheel-well tubs. Box missile launchers show
  their tube mouths. Aircraft share missiles, store pods, engine intake faces (the A-10's fans now show),
  stub-wing pylons, rotor hub caps, whips and sensor necks. See "Second pass" in
  [the component guide](vehicle-components.md).
- **Third construction pass** (shared builders across `vehicle_mounts.gd`, `vehicle_equipment.gd`,
  `vehicle_aircraft.gd`, `vehicle_markings.gd` and others): track guards, tow cables with eyes, muzzle brakes,
  muzzle sensors, machine-gun pintles, travel locks and hydraulic rams are shared across the armour; wheeled
  vehicles share wishbone suspension, exhaust runs and silencers, air cleaners, searchlights, light bars,
  number plates, door levers and crew benches; trucks share cranes, crate stacks, roof racks, tanker walkways,
  pump cabinets and gas bottles. Helicopters share trailing-arm gear and tailwheels, aircraft share bombs,
  chin turrets, flare dispensers, formation lights and refuelling receptacles, and boats share bow eyes and
  fenders. See "Third pass" in [the component guide](vehicle-components.md).
- **Fourth construction pass** (`VehicleEquipment.drum`, `VehicleWheels.carrier` and a sweep of every family):
  200-litre drums and spare-wheel carriers are shared, and the remaining hand-built vision blocks, door
  windows, door and gear leaves, hatches, sights, radar panels, fuel tanks, bumpers, pintles and cannon barrels
  moved onto the shared builders. See "Fourth pass" in [the component guide](vehicle-components.md).
- **Lighter shared hardware** (`tools/vehicles/builder-profile.tscn` charges the roster's vertices to the
  builders that make them): tyres, bolts, hinges, lamps, shackles, dischargers and lockers draw only what can be
  seen, one band of cylinder sides, joints only at sharp bends. About 45% less vehicle geometry and 38% faster
  model builds (each vehicle, air-strike plane and wreck builds its model as it appears), with the same look.
  See "Fifth pass" in [the component guide](vehicle-components.md).
- **Markings and finish** (seventh pass): tanks and armoured vehicles carry tactical numbers (on CSAT and
  independent armour drawn from the vehicle's seed, so neighbours differ), chamfered or welded hull and turret
  edges, bolt-on armour modules (`VehicleMounts.applique`), tow cables, deck tarps and exhaust soot. Aircraft
  wear national insignia, serials and bort numbers, panel joints and exhaust soot (`VehicleAircraft.paint`).
  Car glass is tinted with a cabin behind it, bodies shade like pressed metal, and opaque panes reflect the
  sky. See "Seventh pass" in [the component guide](vehicle-components.md).
- **Mud, stencils, wheels and tracks** (eighth pass): armour and trucks carry wet mud low on the hull and
  running gear with paler dust above (cars road dust, boats a waterline stain), measured in the model's own
  frame so it stays put on a turning wheel. Every vehicle's tactical number comes from its seed in heavy
  stencil bars, and US vehicles wear battalion and company bumper codes. Cars roll on alloys or plastic
  trims; Russian-style tracks have single-pin links with guide horns between twin sprockets, Western ones
  rubber pads with end connectors and centre guides. Vehicle glass reflects the sky, and helicopter rotors
  blur into a soft disc with ghost blades that don't strobe. See "Eighth pass" in
  [the component guide](vehicle-components.md).
- **Rotor discs, wrecks, edges and kit** (ninth pass): a helicopter's rotor reads from above as a soft dark
  disc in its blades' paint rather than a pale ring, and tail rotors, ducted fans, drones' rotors and
  propellers blur too. Burnt-out hulks on the map and gutted cars are rust, ash and soot (a car's tyres
  burnt to the wire), not black shapes. Every crew's load is its own: crate stacks, tarps, bags, bedrolls, cans and canvas tilts vary by
  seed, so a column of one kind isn't stamped from one mould. Bonnets, roofs, consoles and deckhouses have
  chamfered edges that catch the light. See "Ninth pass" in [the component guide](vehicle-components.md).
- **Bolted armour and weather** (tenth pass): armour edges are chamfered and welded, with bolted modules, stowage baskets, walkways and
  gun covers; paint varies plate to plate and gathers dust and grime at a size the battle camera sees; car
  roofs show their paint; helicopter tails are aerofoils and cowlings carry panels; boats are wet at the
  waterline. See "Tenth pass" in [the component guide](vehicle-components.md).
- **Gun boots and matte steel** (eleventh pass): tank guns wear canvas boots, crews no longer heap cut
  branches and camouflage nets on their vehicles (a vehicle carries the kit it's issued), truck cabs have
  rounded roofs with gutters, helicopter fairings sit on the hull, the Merkava has its arrowhead turret, dark steel and
  ID panels are matte, and boats have moulded motors. See "Eleventh pass" in
  [the component guide](vehicle-components.md).
- **Cockpits, bellows and cab interiors** (twelfth pass): jets and the Kajman show their pilots under clear
  canopies, aircraft carry position lights and red beacons, gun boots are strapped bellows, military wheels
  are pierced steel, tracks show their pins, bolts and hatches stop glinting, soot fades into the paint, and
  the M35 and FIA truck have cabs you can see into. See "Twelfth pass" in
  [the component guide](vehicle-components.md).
- **Canvas, kit, seats and covers** (thirteenth and fourteenth passes): truck tilts drape over their hoops with
  laced hems and rolled curtains, bags and bedrolls look packed and strapped, webbing, nylon, vinyl and rope each
  have their own finish, cockpits and cabs have real seats, helicopter doors open on troop seats, and some
  vehicles carry air-recognition panels and covers. See "Thirteenth pass" and "Fourteenth pass" in
  [the component guide](vehicle-components.md).
- **Bolted plate, painted marks and armoured glass** (fifteenth to seventeenth passes): some rebel vehicles bolt
  on improvised plate, team marks are painted chevrons and bands, tyres stay rubber, armoured glass is dark and
  thick, tilts open on their benches, rotors shimmer, vans, tractors and the Blackfoot show their crews, and boats
  fly slack ensigns. Two critics ranked the roster's worst-looking parts to steer these passes. See "Fifteenth
  pass" to "Seventeenth pass" in [the component guide](vehicle-components.md).
- **Helicopter crews, wheel arches and tarps over boxes** (eighteenth to twentieth passes): helicopters show their
  crews through clear cockpits and a faint dark rotor disc in flight, wheeled carriers turn their wheels in proper
  arches, roofs and cabs carry crew kit and rolled tarps, tarps take the shape of the boxes under them, engine decks
  are louvred, perforated or meshed by army, and the SUV, MB 4WD, quad bike and kart are remodelled. A cost pass
  left the roster 3% lighter than before the eighteenth pass. A third critic steered the last two passes. See
  "Eighteenth pass" to "Twentieth pass" in [the component guide](vehicle-components.md).
- **Canvas over loads, dark buckles and perforated decks** (twenty-first pass): a fourth critic's two regressions
  fixed (tarps over boxes now read as canvas, NATO engine decks as finely perforated plate), dark buckles on kit and
  harnesses, flatter matt sandbags, shaded floors under truck tilts, cab panels varied by body, painted M35 wheels,
  and spare wheels that skip the face nobody sees. See "Twenty-first pass" in [the component
  guide](vehicle-components.md).
- **Faded markings and glass that reads as glass** (twenty-second pass): every vehicle reviewed against the morning
  before the thirteenth pass; side markings are faded tactical paint near the hull's value, truck cabs carry no
  recognition panels, canopies, armoured windscreens and vision blocks read as glass, rotor discs show again, and
  tonneaus, tops, windscreens, truck beds, tilts, coils, brackets, grilles and kit that had come out worse are fixed.
  See "Twenty-second pass" in [the component guide](vehicle-components.md).
- Explosions are layered GPU particles: a flash and light burst, a rolling fireball that cools from the edges in
  until it's dark smoke, a lit smoke column that drifts with the wind, a dirt plume, sparks and debris that
  bounce on the ground, a rolling dust ring, a faint heat-shimmer shockwave and a scorch mark. Heavy rounds
  throw a fountain of earth high into the air that rains back down, fling burning fragments out in arcs that
  burn on where they land, leave flames licking about the crater for a moment, and irregular stones and clods tumble and land around the
  crater once the debris has fallen.
- **Explosions** distinguish fragmentation grenades, high explosive shells and fuel explosions. Grenades
  give a short flash, fast dark fragments and a small dirt burst. HE shells, including the visual scale of a
  roughly 110 mm round, throw a fountain of earth, falling clods and a ground dust cloud; sustained flames
  and burning fragments belong to vehicle fuel explosions. Calibre is an artistic scale reference, not a
  physical blast calculator. Airbursts omit ground layers, and impacts use height above the local terrain.
  The charge itself shows inside the dust: a ball of fire for a few frames (the fuel simulation played small and
  quick), then the dark smoke of burnt explosive climbing out of the cloud and thinning away; a glare round the
  flash, white-hot casing splinters, a ring of dust driven out along the ground by the blast wave, and the
  bigger pieces arcing clear with smoke trailing off them, all laid out at the burst and flown by the GPU.
  An autocannon's high-explosive round (an IFV's 30 mm, the attack helicopter's chain gun, a gunboat's 25 mm,
  the ZU-23) is too small for any of that: no shell burst, but a crack, a hard white flash, a tight black puff
  that greys as it drifts, fragments spraying out low and a short fan of earth (`GunFx.autocannon_burst`); in
  the air, on a man or over a trench, the puff and fragments alone.
- **Grenades and shells in flight.** A thrown grenade is drawn a little over life size, turns over in the
  air, sheds its lever as it leaves the hand, leaves a thread of fuze smoke along its arc, and knocks up dust
  (and is heard) each time it lands. A smoke grenade pops and spins on the ground with smoke jetting from its
  vents before the cloud builds. Mortar bombs and gun shells have their own shapes, and a dark streak behind
  them as long as the eye would smear them at their speed. The host draws all of them between simulation ticks.
  On Medium effects and up, bursts on the ground and in water are footage: two heavy shells' columns of earth, a
  narrower one, a mortar bomb's or grenade's low fan, a fuel fireball and a water column, plus a view from straight
  above for a camera overhead. So are the rest of a battle's blasts: a shell or rocket on armour (a white flash, burning
  metal flung out of it and a knot of dirty smoke), a burst in the air, the ammunition jet out of a tank's hatch, the
  bank of dust when masonry comes down, and the flames of burning vehicles, spilt fuel and buildings (`FilmedFire`, a
  loop laid out as a few sheets in whatever burns). Each is lit by the battle's sun and fires, tinted to its ground (mud, dry earth, snow,
  stone), held behind walls and casts its shade on the field. Fragments, clods, a skirt of dust and a ring over the
  ground are added in the scene (`FilmedBlasts`, `assets/blast_films`, `tools/vfx/film_flipbooks.py`).
  Elsewhere (Low effects and the browser) smoke and dust billows come from CC0
  JangaFX fluid simulations baked into animated textures.
  Six directional lighting channels let them respond to the battlefield's sun and sky. Two elevation views and
  motion-assisted frame blending preserve detail as the cloud rolls and expands. Depth fading softens its
  contact with scenery. Road and rubble bursts are greyer; mud and rain suppress the fine dust.
  The initial flash uses the immediate shared batch, followed by thinner soil dust that clears sooner than
  fuel smoke. Ground-only decals keep scorch off walls and smoke. HE leaves lighter char, while crater
  shading follows the fine height field so the bowl and raised rim remain legible. Ground chunks use local
  height bounds for distance detail, keeping the fine crater mesh near the camera and the coarse grid far away.
  A low dust skirt spreads along the ground and upper dust drifts downwind.
  Reports layer a pressure crack, turbulent bass, irregular ground returns and scattered grit, with clean
  endpoints and peak headroom. Fragmentation grenades use the shorter report rather than a shell's boom.
  Each blast uses one pooled surface. Per-frame bounds trim empty pixels before drawing; quality sets the pool
  budget, and quality and distance limit interpolation. Low and medium settings leave optical-flow maps unloaded
  until a higher-quality burst needs them.
  Fast fragments, curved fans of earth, tumbling clods and delayed landing dust use shared GPU instance rings
  without per-fragment nodes. The fluid simulation runs offline, and expired surfaces stop drawing.
  The same animated volumes and batched fragments work through WebGL; the remaining flash and flame emitters
  use CPU particles on the Compatibility renderer. Source licenses and reproducible baking tools are in
  `assets/vfx/LICENSE.md` and `tools/vfx/`.
- **Illumination flares** descend under a rounded, open cloth canopy with suspension lines, drift with the wind,
  shed fine sparks and leave animated smoke behind in world space. The charge lights its freshest smoke,
  fades as it burns out and stops emitting before its remaining smoke disperses. Each flare uses two bounded
  particle emitters, and the canopy mesh is shared.
- **Gunfire** (`gunfx.gd`), sized to life: a rifle's muzzle flash is a hand's breadth of flame gone in a frame,
  a .50's a forearm's, an autocannon's a man's height - a hot core and a short jet split into petals by the flash
  hider (thrown out sideways by a heavy gun's muzzle brake), with a moment's light on everything round it
  (striking at night). The gas that follows the round out glows for an instant and cools into a breath of smoke,
  and the case spins out of the ejection port to lie in the grass (brass piles up round a machine gun). A vehicle's
  gun throws its cases from its receiver, and a belt-fed one its links too; a coaxial gun keeps them inside the
  turret. 25 and 30 mm cannon (the Bradley's Bushmaster, the chain guns, the ZU-23) flash and bark as cannon. A
  mounted gun hot from its bursts goes on smoking when it stops: thin wisps curl up off the muzzle and drift away,
  thicker after a long burst and from a cannon. However
  small, a flash never shrinks below a few pixels, so you can still see who's firing from high up. The weapon
  kicks with each shot: the rifle back into the shoulder and the muzzle up, the mounted gun on its pintle or its
  vehicle cradle, the main gun back in its mantlet. One round in so many is a tracer, red for the Coalition and
  green for the Rebels (Soviet-pattern ammunition): a thin bright thread at night, fainter and shorter by day,
  with distance-dependent dimming and a short ignition delay for small-arms tracers. What a round hits decides what flies, small and quick as in real footage: a
  crown of dust and soil thrown up out of the ground, a puff of stone dust and chips off a wall, a dry burst of
  sand off sandbags, splinters, leaves fluttering down, sparks and a glint off steel, a dark mist off a man, a
  spout off water - shown when the round gets there, not when it's fired. Now and then one skips off steel, stone
  or the ground. A tank's gun throws out a fireball of burning gas that's full size within a frame or two and
  rolls into a cloud of smoke left hanging in front of the gun, with burning flecks and the blast driving dust
  off the ground; a rocket's back-blast burns into a cloud behind the launcher. In flight an RPG round,
  recoilless round, ATGM or SAM shows what real footage does (`Projectile._build_rocket`): a small white-hot
  flame flickering at the nozzle and a dense white trail laid along the whole path it flew each frame (so it's a
  line, not a string of puffs, at any frame rate), swelling to a metre or two as it hangs and thins on the wind. The
  first couple of metres glow with the motor's heat, and the flame lights the smoke round it (AirLights' motors,
  the browser too), so at night the trail is orange near the rocket and greys off into the dark behind it. After
  dark a small, harsh light moves with the flame and reaches the ground only within a few metres of it (none in
  the browser build). Each is drawn at its own shape (a little over life size): an RPG grenade's long ogive warhead,
  its motor and finned tail boom (`_build_at_grenade`), and a recoilless gun's slimmer rocket-assisted round with
  its tracer; a helicopter's rocket off its pod (`_build_rail_rocket`); a wire-guided missile with its stand-off
  probe, its wings and its two side nozzles, its tracking flare burning at the tail (`_build_atgm`). An RPG grenade
  is kicked out of the tube dark by its booster, lights its sustainer a dozen metres out with a spurt of flame, burns
  for about a second and flies on dark (`_ignite_after`, `_burn_for`), its folded fins springing out on their hinges in
  the first couple of metres and spinning it (`_fin_view`); a recoilless round's assist lights about
  twenty metres out; a pod rocket is lit on the rail; a small heat-seeker's motor is spent after a couple of seconds
  (AirDefence "burn", only how it looks), so a long shot coasts the last of the way at the end of its trail; an anti-tank missile's flight motor lights a few metres out
  and burns until it's there, and it rolls slowly and weaves a little about its line as the guidance corrects it
  (`_atgm_view`). Behind it the missile pays out its two control wires (`GuideWire`): they lie along the way it
  flew and settle to the ground, already down by the launcher while its end is still in the air, a faint thread
  that catches the sun in twinkling points along the reflection cone of a thin round wire, broken up by the wire's
  crinkle off the bobbin; cut when the missile goes, they lie across the field for half a minute. Their trails are finer: a thin rope at the nozzle swelling behind. A Grad (`_build_grad`) is drawn at its own length - the coalition's launchers fire the
  227 mm rocket, nearly four metres of it, everyone else the 122 mm one - with the same flame, trail and light
  while its motor burns, for the first 1.8 s of the flight, and then coasts dark up its arc, so a ripple at night
  is a column of lit smoke climbing away from the launcher. Mortar bombs and shells lay a fine grey thread along
  the way they came each frame (`_trail_along`, shared with the rockets' particle trail), a continuous line to
  follow the arc by rather than a string of pale puffs. A bomb from a jet is a drab 500 lb bomb with the yellow
  band of a live filling and its tail can, and behind it on its tether the air bag the tail lets out, which fills
  in a moment and shakes in the airflow (`_build_bomb`, `_ballute_view`): it's what brakes the bomb and stands it on
  its nose. A tank round fired at a vehicle is shot, and its three alloy sabot petals peel off a few metres out of
  the muzzle and tumble away short (`Fx._sabot`). A grenade machine gun's 40 mm grenade, which has no tracer, is
  a dark blur lobbing out to the target (`GunFx._grenade_round`), and the burst of any gun's high-explosive round
  is shown when the round the eye follows gets there (Combat's `seen_after`, the EXPLODE event's seventh field,
  held back in `Fx._later`); the damage is done when it's fired, as before. A mortar's smoke round is white
  phosphorus: where it lands it bursts into a dozen burning lumps that arc up and out and fall back, white-hot,
  each trailing a thick rope of white smoke (the "octopus"), and go on burning where they come down, while the
  smoke screen builds up in the middle (`Fx.WP`, `GunFx.wp_burst`). `FL_DEBUG_ROCKETS=S` fires one across the camera's focus every
  S seconds for renders (`FL_DEBUG_ROCKETS_KIND` for the others: any round from a tank's `cannon` or `apfsds` to a
  `grad`, `arty`, `mortar_smoke`, a thrown `frag` or `smoke` grenade, `bomb`, `ac105`, a helicopter's `pod` rocket, a `gmg` grenade, an aircraft's
  `decoys` (`FL_DEBUG_ROCKETS_UP` m up) or an `a10` gun run; `FL_DEBUG_ROCKETS_AT` delays the
  first, `FL_DEBUG_ROCKETS_OFF` sets how far off it's fired). The smoke is shaded as a volume
  from a warped density field - lit on the sun's side, in its own shadow on the far one, its thin edges glowing
  against the sun - so no two puffs come out round. All of it is drawn on the GPU, each kind in a single draw
  call, with nothing moved from script once it's spawned, so a heavy firefight costs about what a light one did.
- **Physics** (`physics_fx.gd`, `ragdoll.gd`, Jolt): the dead become ragdolls - eleven jointed bodies with
  anatomical limits (knees and elbows bend one way). A bullet knocks a man back and he folds; a blast throws him
  limbs flailing and he tumbles to a stop, into a trench if that's where he lands. Later blasts throw the bodies
  about again. Clods, stones and the pieces of anything destroyed are rigid bodies that bounce, roll and lie there.
  Heavy blasts throw cars and crates across the ground (they can land on their side or roof, and the cover goes
  with them), shove vehicles bodily, and a destroyed vehicle's wreck is thrown by the blast that killed it -
  a pickup flips, a tank barely lifts. Hulls ride on springs: they squat pulling away, dip braking, lean in turns,
  pitch over trenches and craters, rock when a shell lands close and kick back when the main gun fires.
  Where a wreck or a car ends up is decided on the server, so every player sees the same battlefield; the flight
  itself is run on each client. Ragdolls can be switched off in Settings (Low preset: off).
- Every shell, bomb or rocket that lands leaves a plume: smoke keeps billowing out of the crater for several
  seconds (up to a quarter of a minute for heavy rounds), swelling and leaning downwind as it rises, while dust rolls
  out along the ground and hangs there. Hits close together feed the same plume, so a barrage leaves one great
  drifting cloud over the target. Smoke is shaded like a volume (sun, sky, self-shadowing) and fades
  softly where it meets the ground. Burning wrecks burn, then smoulder (see Fire). On high native effects settings, a smoke screen rises from a narrow source and spreads downwind. Lower settings
  and the Compatibility renderer draw the screen with particles.
  The particle smoke and dust (a fire's column, the screen's particles, a collapse's cloud, a vehicle's dust, a
  shot's puff of earth) are drawn from the same two baked simulations as the explosions' clouds
  (`Vfx.dust_smoke_mat` plays the dust bake, `flare_smoke_mat` the fuel bake, `flare_smoke.gdshader`): each puff
  plays a stretch of one, lit from the bake's six directions, so it has the billows, light and shade of a real
  cloud and thins into wisps as it ages. Each emitter picks its frames (`Vfx.baked`): a fuel fire the dense early
  billows, a smoke screen and a grass fire the softer late ones. Helicopter dust spreads in a shallow sheet over dry ground. All effect shaders are compiled during loading, so the first explosion doesn't hitch.
- A minimal HUD: the status line along the top, the order of battle and the ready fire missions down the left,
  the latest radio lines top right, a terrain minimap, and the selection and its orders along the bottom only when
  something is selected. Zoom in and every soldier shows what he's doing ("Bandaging Doyle",
  "Pinned down", "Manning the .50 Cal Nest", "Dragging Hakim to safety"); hover one for a small card.
- The main menu sits over a live 3D scene: a .50 cal crew at golden hour with a burning wreck and shelling on the horizon.

**Field Manual** (`ui/field_manual.gd`; main menu, Esc menu or F4): every soldier, squad, weapon, vehicle, building,
defence, fire mission and upgrade, with what it is modelled on (M4A1, PKM, M2HB, Bradley, BTR-80, AC-130J...), its
numbers read live from the game's tables with counted bars against the rest of its kind, derived figures (rate of fire,
sustained damage, squad firepower, km/h), what carries or trains it, and a 3D model to turn over and zoom. The website's Field Manual embeds this same model stage beside its own pages of every entry (vehicles, infantry, squads, weapons, buildings, fire support; upgrades have no model): the model, lighting, rotation and zoom come from the manual; the search, filters, figures and accessible camera buttons use the site UI.
The shared survey grid has occasional subtle interference, disabled by reduced-motion settings. Armed support aircraft have a demonstration button: a stationary training range runs the real support command, aircraft flight, weapons and impacts inside the viewer. Replay retains the prepared range and resets its aircraft and targets; returning to inspection releases the simulation.
A **Cover** chapter covers every kind of battlefield cover - stone and brick walls, hedges, sandbags, cars,
crates, wrecks, rubble, tall walls, windows, trenches, craters and woods - with what it stops, how much blast
gets through, how a man fights from it, and a diorama of a soldier doing so. **Drills & reflexes** shows what a
soldier does without being told: the grenade reflexes, cooking a grenade, clearing a house and kicking a door in,
each posed - and what squads and vehicle crews do (battle drills, morale, driving, smoke, waiting for the infantry).

**AI commander** (`commander_ai.gd`): spare squads go forward to hold the town, the villages and the larger
woods between its front and the enemy's, lying in wait, so the fighting is over the ground in between; a
forward FOB falls due every few minutes and supply is held back for it (each FOB runs its own supply truck,
so whoever expands first pulls ahead). **Towns** are supply, and it goes after them from the start: a squad at a
time to each village or the town within reach that it doesn't hold (two to one the enemy holds), the near ones
first; it stays a few minutes once the flag is up, sends the nearest squad back when the enemy starts taking
one of its own, and gives up on one it can't get into. Its attack waves count an enemy-held town as a softer
target than a base, and a town it holds out beyond its bases gets the next FOB beside it, on its own side.
It lays **ambushes** (`ambush_plan.gd`) on straight stretches of the
roads the enemy uses - his supply track above all - where there's cover to lie in: the squad moves to a rally
point back from the road, then into an L - the assault line 20-odd metres off the road, the gun at one end
firing down the killing zone, a man watching the flank - and holds its fire until they're in it. A short,
violent burst, then smoke and away (the Rebels, more often ambushers, simply melt away); an ambush nobody
walks into is given up after a few minutes, and one bumped on the way is called off. Its **navy**
(
aval_ai.gd`): once it has a factory it builds a dock on its stretch of coast and keeps a gunboat or two -
going after whatever of the enemy it can see near the water, else patrolling off the front - and a ferry that
runs raids, picking up a reserve squad at the shore and landing it on a beach near an enemy FOB or whatever's
being attacked. Spending draws on all of a side's FOBs (nearest first), so a big purchase - a tank, a dock -
isn't stuck waiting for one FOB to fill up; the AI saves for its factory and its first boat rather than
spending every round of supply on infantry. Armoured vehicles fire their smoke dischargers when a missile, rocket
or recoilless round is launched at them, and a guided missile whose operator loses sight of its target in the
smoke flies on blind.

The AI commander plays through the same command interface as a human. It places
buildings that its engineers must build, trains a mix of squads, saves for vehicles, expands with new FOBs,
garrisons, answers attacks on its bases, sends waves at your FOBs and ambushes your supply roads. The Rebel AI
digs forward tunnel entrances and moves its attack waves through them. AI-vs-AI results swing a lot between
batches of six games (from 5â€“1 one way to 5â€“1 the other with small parameter changes), so the sides are close
but balance needs real playtesting. With the base defenses, most games last 10â€“23 minutes.

**AI difficulty** (`Defs.AI_LEVELS`, `CommanderAI._apply_skill`): Play vs AI's **Opponent** choice and the lobby's
**AI difficulty** row (the host's setting `ai_difficulty`, for every AI commander in the battle, the enemy's and any
fighting beside the players) set how good the AI is, through how it thinks rather than what it's given. Each
level is a skill between recruit (0) and veteran (2):

| | Recruit | Regular | Veteran |
|---|---|---|---|
| Looks at the battle every | 3.5 s | 2 s | 1.25 s |
| Answers a threat to a FOB | every 45 s, one squad | every 20 s, two | every 12 s, three |
| Attack waves | a squad smaller, at least 70 s apart, goes with what it has after 320 s | 3 squads (4 after ten minutes), 25 s, 200 s | a squad bigger, 20 s, 160 s |
| Attacks | head-on (no base of fire, no flanking) | fix and flank (AttackPlan) | fix and flank |
| Ambushes, recon flights, airborne drops, answering a call for help | never | yes | yes, ambushes and recon more often |
| Fire support | only on a big target (9+), every 90 s at most | on 4+ | on 3+ |
| Battered squads pulled out | never | under a third left | under half left |
| Towns and outposts | looked at every 15 s / 40 s | 6 s / 15 s | 6 s / 15 s |
| The next FOB | 1.6 times the wait | 2 to 3.5 min after the last | as a regular |
| Its lorries' loads | -15% | as they are | +15% |

The supply handicap and bonus apply only to a side no player commands (an AI beside you never costs you supply),
and the menu says so. **Adaptive** starts as a regular and, from five minutes in, weighs its side against the
other every minute (men, vehicles, FOBs and towns): well ahead (1.5 to 1), it eases off a fifth of a level; well
behind (0.7 to 1), it presses a fifth harder; in between it drifts back towards regular. The level shows on the
loading brief and as **AI** on the status line. `--ai-difficulty=veteran` sets every AI, `--ai-difficulty=0:recruit,1:regular`
one per side (for AI-vs-AI comparisons); the test port's world query lists each commander's level.

**Command by intent** (`delegation.gd`): a commander can hand any of his squads and vehicles to his XO with an
intent instead of an order, and the XO carries it out with the AI commander's own drills, giving the squads
their orders, giving them again when the fight knocks them off, and reporting on the command net ("XO: Charlie 1,
Delta 1 - take objective, D4. Wilco.").

- **Hold sector:** the squads spread across the sector facing the way you dragged, each digs in on its piece of
  the line, and one that is knocked off it (displaced by shellfire, broken contact, chased something) is put
  back once it has collected itself. Vehicles wait a little behind the line.
- **Take objective:** a deliberate attack (`attack_plan.gd`), one squad the base of fire and the rest the
  assault, or one squad's own fire and movement; when the objective is clear they consolidate on it and hold
  it like a sector. A failed attack is re-formed and sent in again, up to three times, then they hold where they
  are and the XO says the attack has stalled. A click near a town aims at its square.
- **Screen:** a thin, wide line well forward, there to see the enemy coming. It reports contacts, and a squad
  pressed by more than it can hold falls back a bound (45 m) to the next line, twice, then holds.
- **Reserve:** the squads wait out of the fight until a squad of yours within 260 m is pinned, bleeding or stuck
  at the fix of an attack, then go to help it, joining its attack plan when it has one, and come back to the
  waiting place once that fight has gone quiet.
- **Ambush:** each squad lays an ambush (`ambush_plan.gd`) on the nearest road, side by side along it, on the side
  you dragged from; sprung or given up, it lays it again a little later for as long as the intent stands.
- A squad cut down to a third of its men is pulled back to refit and handed back to you, and the XO says so.
- **Taking them back:** any order of your own to a delegated squad, vehicle or one of its men (a move, an
  attack, a build, a fire mission), or **Take back**, returns it to your command, and the XO says it is back
  with you. Delegated units stay yours (and every allied commander can still order them); the AI commander
  never counts them as its own, so the two never pull a squad different ways.
- **On the map** each intent is drawn in the side's colour with an XO tag, its grid and phase: a sector's
  forward edge with its ticks, an objective ring, a screen's dashed line, a reserve's ring (and, committed, the
  arrow to the fight it went to), an ambush's killing zone; a faint tether runs to it from each squad still on
  its way. The squads' symbols carry an XO tab, and the order of battle and squad card read "XO HOLD Â· DEF E5".
- The intents are commands like any other (`delegate` and `take_back` through `World.execute_cmd`), so a client
  delegates exactly as the host does; each side's intents reach its players in the team summary.
- **An AI ally answers your pings** (`CommanderPings.answer`): with an AI commander on your side, an "attack here"
  or "enemy spotted" ping gets up to two of its free squads (not a garrison, nor one already in an attack)
  sent in, two as a deliberate attack; "defend here" gets them dug in there; "need support" sends them to you.
  It says who's coming on the net, or that nobody is free; the squads go back to the company after a few minutes.

### Imported rifleman and shared impacts

When a soldier changes direction, the visible body finishes its outgoing stride and turns toward the new heading. The close-up skeleton and distant formation share the same motion. The host keeps the model within 32 cm of the simulated position, and clients use their existing position interpolation.

The detailed rifleman uses imported rifle locomotion, a captured kneel-to-prone transition, contact IK, hand-attached weapons, moving reloads with a separate magazine, directional hit recovery, and a thirteen-body constrained ragdoll. Locally installed Male Injured Pack clips supply standing limping and dazed recovery with the rifle slung. Installed Talking, Laughing and Arm Stretching clips also replace the standing relaxed idles and recover to the armed pose; Rifle Idle supplies the armed lookout. Foot plants retain the visible boot position when acquiring contact. The shared motion and impact helpers also serve the procedural soldiers and tank. Damage and movement remain server-authoritative; the skin is presentation.

When the local Mixamo prone family is installed, forward/backward crawling, stops, idle, firing, reload and grenade throw use captured clips. The installed crouch-to-prone and prone-to-crouch transitions supply entry and recovery; the kneeling pair remains the fallback. A prone-specific captured flinch supplies frontal hit reactions while keeping the weapon grips. The shared controller preserves hand contacts during prone idle/fire and releases the hands for crawling, reloading and throwing. These local evaluation assets are not bundled automatically; missing clips retain the procedural fallback.

Ordinary battles automatically use the bundled SWAT character for every man on foot of both sides, reprinted in his side's camouflage: riflemen keep the character's own carbine, and every other job holds his own weapon (M249, PKM, AKM, carbine) on the character's rifle grip and carries his launcher, mortar tube or spade (a scan, `SoldierModel.spade`; the same one he digs with) on its back, the launcher still swinging to the shoulder to fire. The medic keeps the marked aid pack and armband as the character moves or crouches to help a casualty. Vehicle crews, stretcher bearers and the drone operator keep their procedural models, as do the distant men's baked poses (`SoldierViewBatch`) and missing-asset installations. With only the original skinned pack installed, riflemen use that character instead. `--scenario=lineup` stands every kind of man on foot of both sides in two rows. The viewer supports clip selection, scrubbing, bones, wireframes and projectile impacts; the playable controller exercises terrain, walking, crouching, jumping and reloads. Setup and exact limitations are in [the evaluation guide](../tests/mocap/SKINNED.md). Imported models, textures and animation sources are excluded from Git and releases.

Soldiers check space for the whole kneel-to-prone transition. If a wall blocks it, a stationary soldier can take a short backward step into clear space, settle the feet, and then lower into prone. The retreat is collision-swept, navigation-checked and bounded to 1.8 metres. New movement orders or a new obstruction cancel it. If no safe space exists, the soldier remains crouched. This authoritative movement is replicated normally.

Captured contact IK anchors low supporting feet in world space, blends the ankle/forefoot support for running, and releases overstretched contacts. Ragdolls retain bounded limb and root momentum, anatomical joint limits and dropped-weapon collision cleanup. The optional skinned mode runs physics contacts at 120 Hz; the battle simulation retains the current 30 Hz cadence, including when physics runs faster.

This is an opt-in evaluation, not a complete production animation library. Authored directional crouch, precise finger wrapping, mounted reloads, vehicle boarding/seating, prone get-up, final art quality and large-crowd performance still need work. The M2 fixture passes; mounted M240 and original-model DShK reach/clearance are known remaining issues.


### Taking a vehicle's controls

Any vehicle on your side can be driven, flown or steered by hand, the supply haulers that otherwise run themselves
included (`scripts/game/player/pilot.gd`, `pilot_drive.gd`, `pilot_input.gd`, `pilot_view.gd`; `scripts/ui/hud/pilot_hud.gd`).

- **Taking and handing back.** Select one vehicle and press M. Its crew drop what they were doing, orders pass it
  by, and nothing fires unless you fire it. F, M or Esc hands it back where it stands (or flies) and the crew carry
  on. One player to a vehicle; a vehicle that is destroyed, shot down or slung under a helicopter is let go.
- **The same machine.** A piloted vehicle keeps its engine, brakes, grip, turning circle, hull and rotor
  (`PilotDrive`). Cars steer no tighter than full lock or than their tyres hold at speed; tracked hulls pivot on
  the spot; boats answer an engine order and a helm order as slowly as they do for their coxswain; helicopters fly
  by tilting the disc (`HelicopterFlight.step_manual`): cyclic, collective and pedals, a bank that carries the nose
  round at speed, and a hover hold that stops her when the stick is let go.
- **Controls as games have them.** Driving, flying and the weapons each have their own keys (`Keys` contexts
  `drive`, `fly`, `pilot`), so the same W means the throttle in a tank and the stick in a helicopter. Aircraft fly
  the way a game's helicopters do: the `FOLLOW` button has the pedals swing the nose toward where the player looks
  (`PilotDrive.follow_rate`, a rate proportional to the angle off, as hard as the airframe turns), so the mouse
  steers and W / A / S / D fly her relative to her nose; Space and Ctrl are the collective and holding neither
  holds the height. Q / E turn the look, and with it the nose, without the mouse; holding Alt looks round with the
  nose left alone. Armed wheeled vehicles and boats seen from outside swing the sight back to the hull's line after a second
  of a still mouse while moving (`PilotView._centring`), as a driving game's camera does; never in the other
  views. F1 draws the controls card (`PilotHud.controls`): every key that
  vehicle answers to as the player has them bound.
- **A camera that rides the hull softly** (`PilotView._ride`). The hull is put at the height of the ground under
  its middle, which jumps over every crest and rut. On the ground the camera instead rides the height of the ground
  under the hull's whole length (`bed_shift`: ±40% of its length either side, so a sharp ridge is bridged rather
  than climbed) on a critically damped spring, quickest from the driver's seat and slowest through the stabilised
  gunner's sight (`RIDE_LAG`), never more than 0.6 m off the hull. Over a 1 m ridge the view rises about 0.2 m; up
  a steady slope it keeps pace. The sight is laid from where the camera is, so the gun still meets what's in the
  middle of the screen. Aircraft and boats ride as they are.
- **Guns.** The mouse lays the sight and the turret follows at its own traverse rate, so the gun can lag the
  sight. Weapons keep their rates of fire and reloads. The main gun and machine guns fire along the gun's line;
  self-propelled guns drop a round at a range set by how high the sight is laid; missiles need a vehicle, aircraft
  or bunker near the sight line; a gunship's rockets go where the nose points. Soldiers are no bodies a ray
  strikes, so the sight also looks for an enemy standing in its line (`Combat.man_on_line`, a little more room the
  further out he is) and the guns fire at him rather than past him.
- **The gun is laid on what the sight is on** (`PilotView.lay`). The player's eye is not where the gun is (a metre
  above the barrel from the hatch, metres above and behind it from outside), so a gun laid parallel to his line of
  sight would pass under what he has in the middle of the screen, into the ground short of a man lying down. As a
  tank's fire control does, the gun is laid from its own muzzle onto the point his line of sight meets (the ground,
  a wall, a hull or a man in view: `PilotView.ranged`, out to 400 m), and the gun's mark is drawn at that range, so
  once the turret has come round it sits on the sight's. Not for aircraft or for guns laid by range.
- **Hand-laid fire on men.** A main gun's round bursts on the first enemy whose body is in its path
  (`Vehicle._cannon_round`), for a crew's shot and a player's, rather than flying on through him to the ground
  behind. A machine gun the player has laid on a man hits more often than a crew's (`PilotControls.MG_ACC`: the aim is his),
  out as far as the sight shows men (the gun's range times `Vision.PILOT_REACH_MG`), the odds thinning with range.
- **What a crew with a player sees** (`Vision.piloted_eyes`). The commander's head out of the hatch watches
  `PILOT_ROUND` (3) times the vehicle's usual sight all round, and the gunner's magnified sight sees down the gun's
  line as far as it reaches (400 m for a cannon, missile or gun; a machine gun's range and a half), as a chain of
  circles along the line widening with distance. Unarmed vehicles see only the wider ring.
- **Views.** Outside (behind the vehicle), Seat (the driver's, pilot's or coxswain's head), Sight (down the gun,
  three magnifications) and Hatch (the commander's head out of the top). From Seat, in anything that flies and in
  unarmed vehicles the view turns with the hull; otherwise the sight holds its bearing while the hull turns under it.
- **The cab round him.** From Seat he sits in a modelled cab (`VehicleInterior`, models in
  `assets/vehicles/cockpits`), one for each kind: a military truck's, a civilian pickup's, a tank's driver's
  compartment, an attack helicopter's and a transport helicopter's cockpit, an open boat's console
  (`VehicleInterior.cab_of`). Quad bikes, open buggies, drones and ships over 12 m have none and keep the plain view.
  The dashboard's blank panels carry pictures the vehicle's own HUD draws twenty times a second
  (`PilotHud.draw_panel`, `panel_readings`): dials for what drives, a flight page and the radar's or the engine's page
  for what flies, so the glass keeps only her name, hull, weapons and heading. His own arms (`FirstPersonArms`, one
  fist and its mirror image, closed on a bar) hold the wheel, the tiller or the stick, which follow his controls. He sits on the
  left in a road vehicle or a transport helicopter.
- **What he feels.** The cab lies as the hull is drawn (`PilotView._hull_lie`: springs, flight or swell) and his head
  goes 0.6 of the way with it, so she's seen to squat, dive, lean and rock; a helicopter's cockpit dips half as far as
  she noses over and banks with her. The engine and the road shiver the view with speed (more in tracks), his own
  main gun knocks it back (`gun_fired`), and shells bursting near slam it (`blast_near`, less in a tank). All of it goes
  through `jolt` and is off with the camera shake setting.
- **Instruments.** `PilotHud` shows speed, heading tape with the sight's bearing, height and climb for aircraft,
  engines and helm for boats, the hull's state, and each weapon's readiness and count. A vehicle family's own
  instruments are a script at `scripts/ui/hud/pilot/hud_<family>.gd` extending it (`PilotHud.family`: armour, aa,
  arty, heli, uav, naval, wheeled), picked up by name.
- **One glass for every vehicle.** The families build from shared parts in `pilot_hud.gd` (`part_dial`, `part_lamp`,
  `part_readout`, `part_scope`, `part_eyepiece`, `part_console`, `part_ident`...) and one layout, in Signal's tokens:
  the heading tape top centre; her name, where the player sits, the hull's state and a row per weapon bottom left;
  the console's dials and readouts along the bottom on the edge's scrim; a scope, where she carries one, bottom
  right; the keys on one line along the foot. Sizes scale with the glass's height. The only colours outside the
  tokens are what real instruments glow or are etched in (a radar's phosphor, a graticule's red or amber, a
  telescope's white, a ship's port and starboard), named once in the base and kept to sights, scopes and symbology.
  The paragraphs below say what each family shows; where a panel or list is described, it is drawn with these parts.
- **Armour's instruments** (`hud_armour.gd`: tanks, APCs and IFVs). Through the sight, the gunner's primary sight:
  a round picture with the graticule on it, the laser's range (to the ground or the first vehicle in view on the
  gun's line, read five times a second), the loaded lamp, and beside the eyepiece the field in use (3x, 8x, 20x),
  each weapon's state, smoke, and the turret drawn over the hull. Team 0's vehicles carry the NATO pattern (open
  centre, mil lines, stepped stadia); team 1's the Soviet one (chevrons, a range scale down the side with a
  pointer, the rangefinder's curve). Mil marks and stadia are true at every magnification: a 2.5 m target between
  the base line and a step is at that step's range. A diamond shows where the sight is asking a turret still
  traversing to go. From the seat, the driver's panel: speedometer, rev counter and gear (worked out from speed
  and throttle), heading, and warning lamps lit by the hull's state. From the hatch and outside, only the sight
  and gun marks, the heading tape, weapons and the turret-over-hull drawing.
- **Anti-aircraft instruments** (`hud_aa.gd`, built on armour's). Vehicles with missiles carry a search radar:
  a scope with the sight line up it, the sweep going round every three seconds, and a blip for each aircraft
  within one and a half missile ranges that the side can see (hostile ones as red squares), fading until the
  sweep comes round. The optical sight has lead rings and spokes. The seeker rings the hostile aircraft nearest
  the sight line that a missile would take ("tone", by the host's own rule in `PilotControls._missile`) and boxes
  the one a missile is flying at; the panel gives that target's range, height and speed, and a pip per missile.
- **Cars and trucks** (`hud_wheeled.gd`). Seat: a dial cluster (tachometer, speedometer, fuel, temperature,
  volts, gear, lamps); trucks, vans and haulers get a lorry's plain panel (speed, fuel, temperature, brake air).
  The game has no fuel or engine speed, so fuel stands steady, the engine's speed follows road speed and throttle
  through the gears, and a hurt vehicle runs hot and lights its lamps. Sight: what the weapon is aimed with, by
  `sight_kind()`: a ring and post (pintle guns), a reflex window (light machine guns, miniguns), a remote weapon
  station's screen (range along the gun line, belt, bearing, elevation, the next field of view's brackets), a
  launcher's tracking sight with its lock gate (ATGM carriers), a telescope with a range ladder (recoilless
  rifles). Outside and Hatch keep the plain overlay.
- **Artillery** (`hud_arty.gd`). A gun-laying panel in every view: bearing laid and ordered and the elevation in
  mils (6400 to the circle for western pieces, 6000 written 00-00 for eastern), range to the fall of shot
  (`Vehicle.pilot_fall_of_shot`), time of flight, charge, the piece's state (ready, traversing, laying, firing,
  loading) and its rounds or tubes; a north-up plan with the piece's reach as rings and the fall of shot with
  its spread; the fall of shot marked on the ground. Sight: a panoramic telescope graduated in true mils at
  each magnification, under an azimuth scale.
- **Afloat** (`scripts/ui/hud/hud/pilot/hud_naval.gd`). From the seat an open boat (under 9 m: the RHIB, the motorboat)
  has an outboard's console: tachometer, knots, compass, running trim, helm, engine and the depth under her.
  Anything bigger has a bridge: gyro repeater (the card turns, the lubber line stays), speed log, rudder angle
  indicator (the pointer is `_rudder`, the marker the helm ordered) over a rate-of-turn bar, engines (levers, or
  an engine order telegraph on a displacement hull), revolutions, an echo sounder (`WaterMap.depth_at` less her
  draft, amber under 0.8 m and red under 0.3 m) and a head-up navigation radar. Port is red and left, starboard
  green and right, everywhere. The radar keeps its echoes by bearing off the bow and by range (90 by 28) and
  sounds the water map along each bearing only as the trace sweeps it, so the shore costs a few dozen lookups a
  frame; boats her side can see are plotted four times a second, and the bearing line follows the sight. Through
  the sight: a director's cross with lead marks for 10, 20 and 30 knots (the angle is the target's speed over the
  round's), the mounting's bearing true and red or green off the bow, elevation, and the range along the gun's
  line to the water. From the hatch and outside: course, knots, rudder and engines.
- **Helicopter instruments** (`hud_heli.gd`), modelled on an attack helicopter's helmet display, in phosphor
  green. From the seat: a horizon and 5-degree pitch ladder (dashed below the horizon) that roll and pitch with
  the airframe's `flight_pitch` and `flight_roll`, a bank scale, a heading tape read in tens, airspeed in knots,
  radar altitude in feet with a 0-200 ft bar and a ±1000 ft/min climb caret, and the hover symbols: a velocity
  vector of her drift over the ground (6 kt full scale in the hover, 60 kt moving) with an acceleration cue from
  the disc's tilt ahead of it. Torque is reckoned from the hover's power, less translational lift with speed,
  plus the climb and any sling load; rotor speed is the rotor's spool. Cautions flash for low altitude, low
  rotor speed and hull damage. Gunships add their stores; through the sight the gunner gets a line-of-sight
  reticle with the range to the ground, the gun cross, the rocket pipper (where the nose would put a salvo) with
  a steering cue, the missile constraint box (solid when one is ready), the lock and the field of view.
  Outside: speed, height, climb, heading, hover hold and weapons.
- **The tactical picture on the helmet display** (`heli_picture.gd`, drawn by `hud_heli.gd`). Every unit her side
  knows of within 1.5 km (men: one contact a squad, within 700 m; friends: within 900 m) is marked over the world
  where it stands, in every view, in the NATO frames (a diamond round an enemy, a circle round a friend) with the
  kind inside: tracked, wheeled, air defence, helicopter, drone, boat, infantry. Enemies are ranked as a
  fire-control computer ranks them, by threat to a helicopter (air defence, helicopters, armour, drones, wheeled,
  boats, men) then range; the first eight are numbered and the next to shoot is boxed. The contact nearest the line
  of sight gets a data block (its place in the order, kind, range, name, whether her own radar holds it and whether
  it moves); a friend there inside gun range flashes FRIENDLY. The field-of-regard box at the foot shows ±120° by
  +20/-60° round the nose, the view's own box in it and the enemies as dots; cueing dots on the reticle point the
  way to the next to shoot when it's out of view. Refreshed five times a second.
- **Fire-control radar** (`HeliRadar`, `vdef.fcr`: the Attack Helicopter 300 m, Blackfoot 320, Kajman 300,
  Hellcat 260). A mast-mounted millimetre-wave set: in the air, every 0.4 s, it finds enemy vehicles (not men)
  within 45° of the nose and aircraft all round, moving ones out to its reach and still ones to 70% of it, with a
  clear sight line from the dome, and shows them to her side for two seconds (`radar_mask`, as AirDefence's
  radars do). Its page sits bottom right in the seat and the sight: the sector as a wedge with range arcs, the bar
  scanning across it, the range scale stepping out (a quarter, half, all of the reach) to hold every enemy ahead,
  enemies the radar holds bright with their firing order, those only the data link knows faint.
- **Drone instruments** (`hud_uav.gd`): every inside view is the ground station's camera feed, in white:
  platform, sensor mode and field of view; mission clock, link strength (falling with distance from where she
  was taken over, better higher up) and a north arrow turned to the sensor's bearing; heading, height, ground
  speed and her grid; the sensor's bearing and elevation, slant range and the grid and height of the ground
  it's on. A reticle with an open centre; armed drones show their missiles and lock.
- **Multiplayer.** The host still moves the vehicle. The pilot's computer sends his controls thirty times a
  second, each tick numbered (and each sent three times against loss), and flies the same ticks itself at once
  so the vehicle answers without waiting for the line. The host flies each tick exactly once (catching up after a
  hitch, never more than one a tick over time) and reports where that left her; the pilot's computer puts her
  there and flies again the ticks not yet answered. The two agree exactly on open ground. Clients keep no map of
  obstacles, so running into a wall, a wreck or the bank is the host's word, eased in rather than snapped.
  Shooting is the host's alone.

### The commander

Each player has one soldier who is himself: his commander (`scripts/game/player/commander_body.gd`, `commander_view.gd`,
`scripts/ui/hud/commander_hud.gd`; the seat and the wire are `Pilot`'s, as for a vehicle; his parachute is the
paratroopers', `paradrop.gd`).

- **Towers.** At the foot of a tower's stairs or ladder the use key takes him up it (the prompt says so); up
  there his keys don't walk him, but he looks, aims, crouches and fires as on the ground, and the use key brings
  him down again.
- **The barracks.** From the map, Shift+M (or "Your soldier" on a Barracks' orders, or Drop in in Trench Assault)
  opens `BarracksScreen`: his rifle on a bench in a hut (`BarracksRoom`, a small world of its own; the battle goes on
  but isn't drawn meanwhile) with himself beside it. Nine slots (`Loadout.SLOTS`): his weapon (his side's rifle,
  a pump shotgun or his side's marksman's rifle; what the next slots offer goes with it), sight, muzzle, grip, magazine,
  light or laser, stock, armour, pouches, each with up to four choices, the first what he's issued. The M4 takes a
  holographic sight, a micro red dot, a 4x scope or its own irons; the AKM its irons, a red dot with a chevron or
  a 4x scope; both a suppressor or a muzzle brake, a vertical or angled grip, magazines of 20, 30 or 40, a torch or a
  laser; and three stocks each (the one issued, a heavy one with a cheekpiece that holds a burst down and is slower to
  his eye, and a bare one, the M4's a skeleton and the AKM's folding, that is quicker and jumps more). The bars on the right show what the whole kit comes to, green and red against what he was issued. Each
  choice costs something: a grip or a brake holds a burst down but slows the rifle to his eye, a 40-round magazine is
  slower to change, heavy plates (+30 health) slow him to 0.92 and a light rig (-25) quickens him to 1.08. A
  suppressor hides his flash, so firing at night no longer shows him to the enemy, and is heard as a dull crack.
  What he picked is kept for next time, a kit a side (`kit_0`, `kit_1` in the settings).
  The kit goes to the host with the order to drop, one small number a slot; the host checks it
  (`Loadout.clean`) and works out the same weapon from it as the player's computer does (`Loadout.weapon`), so what's
  drawn, heard and hit agree. The attachments are modelled as the rifles are (`tools/weapons/m4_kit.py`,
  `akm_kit.py`) and hung on them by `ViewmodelRifle`; his hands move to the grip or the magazine he took.
- **Optics.** With a magnified scope at his eye the camera looks as closely as the scope does, and one pass over the
  screen (`ScopeView`, `scope_view.gdshader`) makes the rest of it, so the battle is never drawn twice: a sharp picture in
  the eyepiece, tinted by its coating and fringed at the rim; a haze with the sun ahead and nothing in its way; the back
  of the scope and the rifle (photographed from the models by `tools/weapons/scope_backs.tscn`) and the world round it, out of
  focus. The eyepiece goes where the rifle's own kick and sway put it, and a shadow slides over the picture as far as his
  eye is off its line. The wires stay on what he aims at (`CommanderHud`). Red dots and holographic sights have a coated
  pane (`sight_glass.gdshader`); with any of them, or the iron sights, at his eye the weapon itself is out of focus, its
  back the most (`near_focus.gdshader`, with the lens's depth of field on: High and up).
- **The marksmen's rifles.** The M110 (`Defs.WEAPONS.m110`, 58 harm, 20 rounds) and the SVD (`svd`, 66 harm, 10), each
  only in its own side's players' hands: a round for each pull of the trigger, two to the chest or one to the head, the
  sight thrown well off by each (`Gunplay.M110`, `Gunplay.SVD`). The M110 comes with a six-power scope whose wires are
  marked every thousandth of the distance, the SVD with its four-power one: chevrons below the first for 600, 800 and
  1,000 m, as far down as its round really falls by there (`Ballistics.height`), and a scale to stand a man in that reads
  how far off he is. Both take suppressors and other sights, and each side's hands hold them as they do its rifle
  (`ViewmodelRifle.like`). Both bolts stay back on an empty magazine. Modelled in `tools/weapons/m110.py` and `svd.py`,
  the stocks in `m4_stocks.py` and `akm_stocks.py`; what others see him carry is `m110_carried.py` (724 triangles, then
  226 and down to 6). A battle reads and keeps only the weapons his own side can carry (`ViewmodelRifle.of_side`).
- **The shotgun.** `Defs.WEAPONS.shotgun`, only ever in a player's own hands. One shell is nine pellets
  (`CommanderBody._charge`), each with its own way inside the pattern and a ninth of the harm: a man across a room goes
  down to one shot, and past 30 m little of it finds him. A choke draws the pattern in to 0.62; slugs are one ball that
  carries to 80 m. After every shot he hauls the pump back, the empty flies, and he slams it home (`PumpGun`, 0.5 s of the
  0.82 s between shots). It's loaded a shell at a time (`ShellLoad`): empty, the first is dropped in at the open port and the
  pump slammed on it (1.3 s); then the gun is rolled over and shells are thumbed up the tube, 0.64 s each, till it holds eight.
  Fire or sprint while he's at it and he stops after that shell. The host works the steps and the player's own hands go through
  the same ones, so the count on his glass goes up as each shell goes in. The model is `tools/weapons/shotgun.py`; everybody else sees a lighter one
  (`pack_carried.gd`: 1,200 triangles, then 198 and 94 further off). Its sounds are laid together from the game's own
  (`tools/weapons/shotgun_sounds.py`).
- **The pistol.** Every player's soldier has one on his hip (`Sidearm`, `Defs.WEAPONS.sidearm`): **1** and **2** or the
  mouse wheel change over, 0.48 s to have it up and 0.6 s to have the other back. Which one he wants goes to the host with
  his hands (`PilotInput.SIDEARM`, held as long as he wants the pistol); the host swaps `wdef`, `mag` and `reserve`, so
  everything that asks what he's holding is told the pistol. It fires a round a pull (`semi`); a pull up to 0.14 s early
  counts. In his hands (`PistolWorks`) the slide runs back with every round and stays open on the last; the magazine drops
  free, the next is started in the grip and slammed home with the heel of his hand, and from empty he hauls the slide back
  over the top and lets it fly. The model is `tools/weapons/pistol.py`; others see a lighter one (1,240 triangles, then
  620 down to 70 further off). A soldier the player leaves goes back to his own weapon.
- **Grenades by hand.** G is a grenade in the player's own hand (`HandGrenade`: the pin, held, the arm coming over). The
  weapon goes down, a finger of the left hand goes through the ring and hauls the pin out, the lever flies, and from
  then on the fuze burns (3.8 s). A tap throws it at once; held, he keeps it back, a ring round the cross showing what's
  left of the fuze, and past the end it goes off in his hand. It leaves him along his look and a little up
  (`HandGrenade.thrown`), so it can go through a window or over a wall. The host runs one for each soldier in a player's
  hands and his player's computer runs its own, a moment ahead, for the picture. `GrenadeHands` draws it: an M67 for the
  Coalition, a ribbed F1 for the Rebels (`tools/weapons/grenades.py`), and the battle's own
  grenade takes its shape and its place as it flies (`ProjectileModels.as_thrown`). He can walk and run while he's at it, and starts
  a magazine change again if he was in the middle of one.
- **How he carries it.** `WeaponSwing` moves what's in his hands with the rest of him: up across his chest in a sprint
  and thrown from side to side by his shoulders, down onto each foot (his strides lengthen as he runs); low and canted
  on its way to his eye, with a small jolt as the stock comes home; laid over and hauled along a reach at a time when he
  crawls, his free hand reaching out ahead and hauling him after it (`CrawlReach`); leaned over in a slide. A magazine
  change he breaks off is eased down from wherever he'd got to. Crouching and getting up throw its weight about as a step does. Only this computer's
  picture: where his rounds go is the host's and doesn't change.
- **Thrown by a blast.** Close to a burst he's flung off his feet and sees it: his head goes back and over in the air, the
  ground comes up hard, and he's up again 1.15 s later with his weapon back in his shoulder (`BlastThrow`; the host has
  him down for exactly as long, where a man of the battle's own is dazed for 2.5 to 5 s).
- **What he hears** is timed from his own ears, on foot and in a seat; the commander above hears from the ground he's
  looking at (`Sfx.ear_at`).
- **Grass under a parachute.** The silk presses down the grass it settles on, four parachutes at once, and the grass gets up
  again as it goes (`Grass.press`).
- **Walls.** The map's squares are too coarse for a man seen from inside his own head, so the walls themselves stop him
  0.46 m off and he slides along them (`CommanderBody.beside_walls`, his player's man only). So does what stands in a room: wardrobes, settees, tables, a
  shop's shelving and counter (`RoomStands`, worked out from the house alone, so a host that draws nothing agrees). Within
  12 m of a house its windows show the real room and who's in it, not the painted one (`LightProbes.light_rooms`).
  The painted room dissolves into it between 11 and 5 m off, and glass stays in the frame: the sky in it and some dust (`GlassSheen`).
  His hands and weapon take their sky light from the probes, never from the engine's bounced light (`NearLight`), so
  they don't go black beside a wall. With no room to hold his
  weapon out he draws it in, muzzle up; firing or aiming he levels it and draws it straight back (`CommanderHands.cramped`).
- **His free hand talks.** Marking a spot throws a finger out at it, and opening the supplies puts two fingers to his
  headset (`HandSignal`), when that hand isn't needed: not aiming, sprinting, firing or reloading, any of which ends it.
  A shut door he comes to he shoves open with that hand, or bursts through at a run, as loud as one kicked in.
- **The drop.** He walks out of the door of his own nearest finished Barracks (`Pilot.walk_out`), or drops by parachute over the ground that was under the cursor: anywhere on land,
  the enemy's ground included, but not off the map or into deep water. He comes down as the paratroopers do
  (`Paradrop.fall`, the same canopy over him; in first person his own fists on its steering toggles, `ChuteHands`, which he lets go of as his boots come down, his knees giving and his eyes coming up off the ground): out at their 75 m, a second of free fall, then down at about 5 m/s
  on the wind, some 14 seconds in the air, where anyone who sees him can shoot him and he cannot shoot back. With
  no aircraft to throw him he jumps straight out, upwind of the spot by what the wind will carry him, so that left
  alone he lands on it. The movement keys slip the canopy the way the player looks, as hard as any paratrooper
  slips his (3 m/s, on top of the wind); with the keys let go he makes for his spot again. A ring on the ground
  marks where he lands if he holds his line. He lands as they do: moved to the nearest clear ground if he comes
  down on a roof or in deep water, with their small chance of a hard landing, and a moment getting out of his
  harness before he can move, 0.7 s for a player's man (`Paradrop.HIS_HARNESS`) against 1.6 s for the rest.
- **On foot.** The player's keys are his hands: forward, back and sidesteps relative to where he looks, Shift to
  sprint (not while aiming or firing), C or Ctrl to crouch (out of a sprint, a slide: off at 1.15 times his running
  speed, slowing to a crouched walk over 0.9 s, the way he was running), Z prone (a crawl at 0.28 of a walk; a man who would
  walk while prone is stood back up, so he crawls), Space to jump (3.6 m/s up, over low walls), the left button
  to fire, the right to aim (0.6 of the pace), Q to strike with the rifle's butt or the pistol (`ButtStroke`: the man struck is thrown over by it, `SkinnedRifleman.hit`; one
  blow a press, on the move, landing 0.2 s after it on the nearest enemy within 2 m and in front of him,
  `CommanderBody.melee_mark`; his weapon is ready again at 0.62 s, and a reload he was at is begun again). Going
  over a low wall he plants his free hand on it (`WallHand`, seen by him alone).
  As he lands or steps out of the barracks his weapon comes up and he makes it ready, by the M4's charging
  handle, the AKM's bolt or the shotgun's pump (`FirstRaise`, 1.25 s, dropped for anything else he's asked to do), R to reload (he reloads by himself when the magazine is empty), G
  to throw a fragmentation grenade the way he looks (`HandGrenade`, above). He walks at a soldier's pace
  over a soldier's ground: slowed by what slows them, stopped by walls and deep water, over low walls, through
  doors. He has 130 health against a rifleman's 100 and two grenades.
- **Shooting** (`Gunplay`). A soldier under his own head rolls for each shot; a player's rounds go where he puts them.
  Aimed, a round goes exactly where the sight is, moving or not. From the hip it goes somewhere inside a cone (1.5
  degrees standing, tighter crouched or prone, wider on the move, in the air and through a burst), and the cross on his
  glass is drawn to that cone. What a round meets is the man's own shape, a body and a head: four body shots or one
  in the head put down an unhurt rifleman close in. A running man is also hit where the player's screen still showed
  him, 0.12 s back. The M4 fires 800 a minute and the AKM 600; the rifle is at his eye in 0.2 s (0.23), and ready
  0.18 s out of a sprint. A burst climbs along the same path each time, hardest in its first rounds, so it can be
  learnt and pulled down; let go of the trigger and the sight settles back to where he was aiming, less whatever he
  pulled down himself. A click shorter than the host's tick still fires, with the sight as it was at the click.
- **Into a vehicle.** Within 4 m of a vehicle of his side that nobody else is driving, F (or M) climbs in and takes its
  controls (the same piloting as above; he takes no passenger's seat). M hands the vehicle back and puts him on
  the ground beside it, still in the player's hands; from a boat he steps onto the bank within reach, and with no
  bank in reach she isn't handed back; out of a helicopter more than 15 m up he jumps as a paratrooper does and comes down under his canopy. If
  the vehicle is destroyed he is thrown out of the wreck with its crew, hurt, and is the player's again if he
  lives.
- **Leaving him and losing him.** B or Esc goes back to the map. He stays where he stands as a lone soldier
  under his own wits, takes no orders, and Shift+M puts the player back in him. Killed or downed, the player is
  back at the map camera over where he fell and can drop again 60 seconds later; there is no other penalty. One
  living commander to a player.
- **Views.** Through his eyes by default, as a first-person game has it (`CommanderView`): his rifle and gloved
  hands in front of the lens (`CommanderHands`, drawn a quarter size a quarter as far off so it never pokes
  through a wall), held at the hip, brought to the eye with the right button (the sight on the line of the lens,
  the view narrowing to 0.62 of the field), swung across him to sprint, rising and falling with his breath, and
  kicked by each round with a flash, on springs that let it run forward again past where it was. To reload he brings
  it up and rolls it over while his other hand takes the magazine out, fetches the next, drives it home and slaps the
  bolt catch (`CommanderHands.CHANGE`). The hands are modelled for this view alone (`FirstPersonArms`, from
  `tools/weapons`: `gloves.py`, `sleeves.py`): the Coalition's tactical gloves or the Rebels' leather ones, with bones in
  every finger, and sleeves in his uniform's camouflage. How they close on each grip, handguard, foregrip and magazine
  is worked out beforehand, finger by finger, against the rifle itself (`hold_rifle.py`, read from `holds.json`); his
  first finger lies along the receiver till he aims or fires, then pulls the trigger, and the other hand opens to let go of one thing and closes on the next. They hold
  a rifle modelled for it too (`ViewmodelRifle`, from `tools/weapons`): the M4, whose
  holographic sight lights its ring and dot when aimed and whose bolt stays back on an empty magazine, or the
  rebels' AKM, aimed over its iron sights, whose bolt he draws himself after one (`CommanderHands.RACK`). Without the infantry pack (the
  browser build) the simple rifle and hands stand in, the M4's ACOG aiming as the scope's eyepiece at 0.27 of
  the field. The camera rides his eye height (1.62 m standing, 1.05 crouched, 0.36 prone),
  bobs and rolls a little with his stride, and his own shots are shown and heard at once on his computer ahead of the
  host's word on what they hit: a flash of burning gas for two or three frames (`MuzzleBlast`, drawn in a shader), a different one each round, smaller when aimed
  and never so bright that a burst strobes; the puff of smoke it turns into, which stays behind in the air as he turns; the empty case
  thrown out of the port (`ViewmodelCarbine`: turned brass in the cartridge's own shape, smeared along its way as a camera would see it), a thread of smoke after a burst, and the shot in layers (`Sfx.own_shot`: one of three
  takes, the action working, the echo rolling off once he stops, the rest of the battle ducked under it). The red dot
  stays on the line of his eye while the rifle jumps round it (`CommanderHud._draw_reflex`). Over his right shoulder is the other view (V);
  aiming brings it in close. Under the canopy the camera sits behind and above him, far enough back to have the whole canopy on the
  glass, looking down the descent.
- **Instruments.** `CommanderHud` is a `PilotHud`, built from the same parts: the heading tape
  (here a compass: the eight points in large letters, fading out to the sides), his name, stance
  and health as steps bottom left, the magazine large bottom right with his reserve, a reload bar and grenade
  pips, a crosshair that opens with his spread and fades as he aims, a hit marker with a tick of sound
  (heavier for the head, red with its own sound for a kill, from `hits`, `heads` and `kills` in his telemetry, sent
  the tick it happens), the edge reddening when he is hurt with an arc toward where it came
  from, the prompt to climb into a vehicle in reach, and the keys along the foot. Under
  the canopy the console reads height, rate of descent, seconds to the ground and drift (how he is going
  across the ground, wind and slip together, read off how he moves).
- **The AI** has no commander and treats a player's as any other soldier.
- **Multiplayer and its limits.** The host moves him, from the same thirty numbered inputs a second a vehicle is
  driven with. Unlike a vehicle, the player's computer doesn't move him ahead of the host: he answers one round
  trip late, which is nothing in solo play and noticeable on a slow line. How high he looks isn't sent to other
  players, who see his rifle level. His health, ammunition and grenades reach only his own player, three
  times a second.

## Battle recordings and browser spectators

Every battle is kept as a replay StarCraft's way: its set-up plus every order, ping and hand on the controls (a `.flr` file of a few kilobytes), played again exactly when watched. **Replays** in the menu lists them; watching starts the battle playing in a background process and the viewer follows it with pause, speeds to 16x, a timeline, either side's view and instant seeks to anything already played. A replay plays only in the version it was made in, and says which. See "Replays from orders" in [REPLAYS.md](REPLAYS.md).

Hosts save seekable observer recordings. Unchanged scenery is cached and completed chunks are encoded on a worker so recording does less work on the simulation thread. Listed public battles can broadcast only a few seconds behind play; the website lists broadcasts and seven days of replays when persistent recording storage is enabled. The browser uses the game renderer, with camera controls, pause, speed and a timeline. Private battles stay local. Recordings are not independently verified. See [REPLAYS.md](REPLAYS.md) for the format, deployment and limitations.

## Large battles and shared AI work

Desktop skirmishes and observer games can select 1,024, 2,048 or 3,072 metre maps.
Solo games and missions launch a private headless simulation with the same game
executable. The visible game sends commands and draws interpolated snapshots;
the simulation remains authoritative for every soldier, including off-screen units.
Pause, resume and returning to the menu control the owned simulation process.
Web retains the in-process host path.

Squads stagger their planning and share nearby threat assessments (up to 0.25 s)
and building contacts (up to 0.75 s, invalidated by new contacts). Men separated
from the squad assess their own sectors. Individual line of sight, weapon fire,
damage and urgent reactions still run independently. Land orders queue through
bounded path work; destroyed obstacles trigger incremental graph rebuilding.
Native route search skips intermediate cost nodes while preserving their costs
and waypoints; platforms without the extension retain Godot route search.
Repeated blocked sight checks reuse their result only while both endpoints,
exclusions and every blocking collision box remain unchanged. Opening a door,
moving, resizing, disabling or removing a blocker invalidates the result;
smoke and positive visibility are checked afresh. Detection timing is unchanged.

Distant soldiers use shared baked poses of their procedural models, including
standing, crouching, prone and walking poses. Nearby soldiers retain articulated
animation. Distant batches outside the camera frustum and its shadow margin do
not upload transforms; panning restores them immediately. Distant palette variation and subtle gestures are simplified.
Distant vehicles use a single material surface per moving part beyond 100 m;
turrets, wheels and rotors keep their pivots. Near vehicles retain their original
materials. Wrecks retain their original materials to avoid baking meshes during
combat. Squad overview status refreshes at 10 Hz; selection remains immediate.
The battlefield status overlay retains a rasterized image between 15 Hz refreshes when the camera
is still. Panning, zooming and command input refresh it immediately; blast shake does not
invalidate this cache. Cursor hints, selection boxes and placement previews draw in a separate
layer each frame, so moving the pointer does not rebuild all squad counters. Hiding the HUD
also stops its raster updates. Smoke sight checks visit smoke grenades directly rather than every
projectile; cloud growth, movement and dissipation still take effect immediately.

Views build scenery in and around the camera first and cache visited models; local games and hosts
share the clients' spatial draw batches. Distant models and client cosmetic collision bodies remain
inactive, while host collision and the complete simulation stay active. Returning to cached scenery
does not consume the new-model construction limit. Each 64 m block is merged as soon as all of it is built, and a merged model's opaque surfaces cast one shadow together from a shadows-only mesh, so a town costs a few draws a block in each shadow cascade rather than several a wall. New scenery and grass coming into view are built nearest first within a few milliseconds a frame, so a camera move fills in over a few frames instead of freezing one. Nearby movement orders can reuse a checked route corridor, with separate
destinations and invalidation when terrain or danger changes.

Grass, bushes and stones are generated around the camera, beyond their visible
fade distance. Panning reuses nearby chunks and evicts distant ones; returning
to an area recreates the same vegetation from its seed.

See [SIMULATION_SCALING.md](SIMULATION_SCALING.md) for the native perception
boundary, measurement results and remaining limits.

Captured digging and smoking play when the optional rifleman's local activity clips are installed. The rifle follows a torso sling anchor, digging uses a hand-aligned shovel, and a lethal hit releases both rifle and shovel into physics. Sling transitions still blend between poses rather than use an authored handoff.

The optional SWAT preview uses locally installed Mixamo source and movement clips, including crouch locomotion. Its M4 mesh/textures are baked with `tests/mocap/bake_rifle.gd` into a binary resource; the legacy MoCap FBX sources are excluded from exports. Local rifle locomotion packs and prone/stow clips appear in the animation inspector; catalog availability does not automatically add new gameplay actions.

The SWAT action transitions keep the rifle slung during free-hand work, blend the existing back-reach clip into stow/draw, and preserve prone/leaning body poses during magazine handling. A visual-only low-wall continuation holds the tucked-knee pose until the model clears the barrier; simulation speed and vault timing are unchanged. `tests/mocap/action_transitions.tscn` checks equipment continuity, magazine replacement and dive clearance; `tests/mocap/vault_traversal.tscn` checks the actual soldier crossing in the motion scenario.

The local **Character Playground.cmd** launcher opens a controllable terrain lab using the shared soldier renderer. WASD/Shift/Space/C/Z move, run, jump, crouch and go prone; left mouse fires, R reloads, F toggles work, G throws and H tests the selected impact. Movement cancels work. Every gameplay action is available in a pose dropdown; the linked review screen contains all installed source clips and retains comment/approval storage. This lab requires the local SWAT assets and is not an exported game mode.

The Character Playground also supports Alt + mouse free look, preserving the character heading and movement axes while orbiting; Home resets the view. Installed Rifle 8-Way Locomotion clips supply matching crouch directions. The full catalog contains multiple Mixamo packs: owning the eight-way movement set does not provide authored vehicle, partner or every activity interaction. Those remain preview/procedural actions where no clip is routed.

The imported preview routes grenade throws through the installed Mixamo toss while retaining stance legs and grenade release timing. The installed prone family supplies armed crawling; missing clips retain the procedural alternating reach. The installed stand/kneel pair supplies stationary crouch transitions, blending from the current pose to avoid a snap on rising. The crouched grenade clip uses its throwing section with the existing visual release timing. Crouch stops settle toes; posture changes release previous foot anchors before planting again.

The Coalition mortar specialist also wears the textured character and carries his role-specific kit on the animated back. Native macOS OpenGL uses articulated soldiers because animated skin geometry disappears on that driver.

Rebel fighters and medics use the same close-up animation rig, with faction-tinted uniforms, their own rifles and a marked medic pack. Soldiers crossing trench lips step between ground levels in both directions.

The default close-up SWAT infantry presentation ships in a compiled runtime bundle (assets/infantry/infantry.zip), shared by the game and animation playground. Original authoring files are not required. See assets/infantry/README.md for rebuilding and the separate asset licenses.

Standing rifle melee uses the captured rifle punch, trimmed to meet the existing 0.55-second hit. Watchtower climbing uses a captured ladder cycle with server-controlled elevation: soldiers approach the rear ladder, climb for four seconds, then transfer onto the deck before walking through the platform's railing opening. The cycle follows elevation, with hand and boot contacts constrained to the rungs and upper side handholds. Hands-free actions blend into and out of their poses without abruptly pulling the support hand back to the rifle. The additional carrying family and turn-and-door-kick remain inspector clips: gameplay uses a two-person stretcher, and its KICK action also serves ground-level grenade kicks, so those motions are not interchangeable.

The active camera gets visible grass, shrubs and scenery on its first frame, including after a camera cut. Nearby off-screen scenery builds ahead of the view. Grass and shrub culling bounds follow their local ground heights, keeping distance fading correct beside taller mountains; small cosmetic stones use the ground height at placement. Meadow density fades towards the snow line and on steep slopes, with zero-density habitats kept empty. Smaller photographed shrub branches form seeded patches with open gaps, independently of gameplay randomness.

Alpine stone clusters combine slabs, blocks and small fragments in shared batches. Fine fragments cull beyond 180 m with a 20 m hysteresis margin; larger rocks remain visible.

Daylight uses a bundled CC0 photographic cloud panorama, aligned with the sun and cached for sky lighting and reflections. Other lighting moods retain their procedural skies.

Generated towns have distinct garden plots, narrow foundation aprons and paths leading to their generated front or side doors. Front fences leave pedestrian and driveway openings. Driveway aprons continue across sidewalks through lowered kerbs with sloping shoulders; grass stays out of the crossing. Paving follows immutable terrain elevation and retains crater cutouts; street furniture and both wire endpoints carry authoritative ground heights. Long fences are broken into short, independently destructible sections. Streets and junctions share scanned asphalt; sidewalks, drives and door paths use scanned paving slabs. CC0 photographs include mipmapped normal and roughness maps, with source credits in assets/town/LICENSE.md. Meadow and garden turf combines photographic soil/blade detail with moisture variation from sheltered soil and exposed patches. Grass uses thirty pointed blades per ninety-triangle clump, with shorter clumps in towns; grass stays outside the carriageway. Blades are drawn a little broader and taller than real grass, and meadow shrubs are dense balls of leaf cards rather than the open scanned shrubs of the woods: anything finer falls below a pixel from the battle camera and the meadow reads as bare ground (tests/unit/grass_stream.gd holds both to that).

Town entrances blend gravel into asphalt through irregular edges. Local repair patches, staining, aged tile roofs, concrete roof slabs and weathered timber fences use bundled CC0 scans with mipmapped relief; metal fences retain rust and worn paint.

Trees, hedges and shrubs use photographed needle/leaf cards, preserving batched rendering, burning and destruction. Broadleaf crowns use smaller cards with open gaps at the same triangle count; photographs blend in linear light and both sides receive skylight. A fir's card is only a fifth needles, so its cut-out loosens with distance (`leaf_far_cut`) and a far crown stays a crown rather than a few specks. Beyond the playable boundary, patchy hillside forests use a four-variant, five-elevation prebaked fir atlas and two triangles per tree; slope, height and coast masks keep cliffs and water clear. The two nearest elevation views blend around the physical crown centre as the camera tilts; isolated texture-array mipmaps keep neighbouring views from bleeding together. Shared seeded density masks connect trees with woodland ground cover. High/Ultra shadows also ground those trees with cast shadows; Low/Off avoids that pass. These scenery-only trees add no combat cover. Setting View distance / detail to Near disables distant forests.

Scenery terrain and forests share a cached sky-visibility and sun-shadow map generated from the same height field as their geometry. It renders once when the map or lighting mood changes; switching moods reuses the forest batches. Ridge shadows continue across the playable boundary, while gameplay heights and visibility rules remain authoritative. Rain puddles are limited to gentle slopes.

## Fire missions

Every indirect-fire weapon shoots by a firing table (`FireMission`, `scripts/game/combat/fire_mission.gd`): the mortar
teams, mortar pits, self-propelled howitzers, rocket trucks and the batteries behind the lines (155 mm, mortars,
rockets, smoke).

- **Aiming.** Press F (or the card's button) and the cursor shows what the fire direction centre would tell an
  observer: each gun's reach (its nearest and farthest range), a dashed line from it to the target, a cross where
  every round is aimed and the ground most of them fall in (twice the probable error, longer in range than across),
  and in figures the range, bearing in mils, charge and elevation and time of flight. Out of range turns it red.
- **Sheaf and rounds.** A click lays the mission on one spot (converged: a bunker, a gun), F again while aiming
  opens it over an area (men in a field), and a drag lays it along a line (a trench, a treeline, a smoke screen).
  Shift+wheel sets the rounds for an on-map gun (a mortar team 1-8, a pit 1-10, a howitzer 1-6); rocket launchers
  only ever fire an area or a line. A battery behind the lines fires its fixed volleys: four 155s twice each, four
  mortars three times, sixteen rockets; each volley's rounds arrive within a second of each other.
- **Flight.** Mortars and howitzers fire the upper register on the lowest charge that reaches, so a near target is a
  steep, long flight (a mortar 5-8 s, a howitzer 7-9 s, the batteries 9-12 s); the shell climbs as high as that time
  in the air takes (g·T²/8).
- **Dispersion.** Rounds fall normally distributed about their aim, not evenly over a disc: half within one probable
  error, the odd one well off, with a gun's error in range two to three times its error in deflection. On top of
  that, the first mission on new ground carries the gun's unregistered aiming error, shared by all its rounds; a
  second mission within 45 m and two and a half minutes of the last keeps only a third of it, as an observer
  correcting onto the target would.
- **Feedback.** The radio calls "Shot, over" with the time of flight as the first round leaves, "Splash, over" five
  seconds before it lands, and the crew call "Rounds complete". Each of your rounds in the air shows on the ground
  where it was aimed, a ring closing as it comes down and the seconds left, turning to SPLASH in the last five.
