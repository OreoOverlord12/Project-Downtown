# Project Downtown: handoff

**Read this before changing anything. Update it with every version.** The rules for updating are [at the end](#keeping-this-file-up-to-date).

| | |
|---|---|
| **Version this describes** | 0.10.1 on `main`. It's out once the owner has pressed Run workflow: look under Releases. The version before it is 0.10.0, 29 December 2026 |
| **Last updated** | 29 December 2026 |
| **Protocol** | 27 |
| **Newest beta** | 0.9.95, out since 29 December 2026. 0.10.0 was the same game. `beta` is at the same commit as `main` until there's a new beta |
| **Being worked on** | Nothing. What he has agreed to for later is below |
| **Engine** | Godot 4.8-stable, GDScript only |

This file is the same on `main` and `beta`. Change it on both.

Player-facing rules and controls are in `READ ME FIRST.txt` and `HOW TO PLAY.txt`. The history of every version is in `whats_new.json`. This file has what those don't say.

---

## 1. Where things stand

**Just finished**

- **0.10.1:** Tucker 15% slower, walking and sprinting (he's "just too fast"), nobody is told any more that a ping grenade found them (his wish), and the Grease Gun's model is back.
- **0.10.0:** Creekside, and everything from the betas 0.9.90 to 0.9.95. The six beta pages in `whats_new.json` became one, because normal players have seen none of them. After playing 0.9.95 he said "very happy with this one".
- **0.9.2:** betas by choice in Settings > Updates, with a way back, a backup and their own release button. Beta and normal players never meet online.
- **0.9.1:** burning cars hurt everybody and nobody gets the kill, damage stages and wreckage, Stubby and Thumper tuning, controller aim assist about 15% weaker.
- **0.9.0:** camos, weapon skins, impact grenade, burning vehicles, movement speed by weapon.

**Agreed for later:** a random next map instead of the vote, splitting matches of more than 16 people, and a friends list.

**How 0.10.0 came about, and what he said about it**

- Larger suburban map with a creek through the middle and bridges, about 5 times the ground of the city, with many two-story houses.
- Stages, all **done**: (1) tools and a game with more than one map, (2) plain version, 0.9.90, (3) one finished corner, 0.9.91, (4) everything in full detail, (5) final light and sounds, (6) Quick Match with both maps, all three 0.9.92. 0.9.93 adds the map vote and squads.
- Creekside in 0.9.91 ran "exceptionally well" on a handheld PC (ROG Ally X), even at 10 watts. On a laptop with integrated graphics, the city runs above 60 pictures per second on low.
- He likes Creekside "from my playing" and says 16 v 16 against bots feels good (0.9.92).
- New in 0.9.95, all asked for by him: the spawn screen (classes small at the top, the map with the own spawns, a list with the same spawns, and Deploy still has to be pressed; his model was War Thunder, and he approved drawings of it first), the "spawn radar", the whole map on M, FPS and ping above the minimap, the Character tab, everybody younger, no IP addresses anywhere, new swings, a health pack in a random room of every house (back after 60 seconds in another room), ping grenades that work from roofs (20 m around the spot at any height; as a ball they reached only 13 m on the ground from high up).
- Decided without him in 0.9.95: Tucker's decoys show on the spawn radar like real enemies, so they don't give themselves away, and only a ping grenade tells them apart. A picked spawn stays until it's changed or the team changes. Picking another spawn while at home moves you there at once.
- He heard that RC cars don't blow up when shot on Creekside. They do: `t_rc` shoots 600 on each map, from 3 to 100 meters. If it comes up again, ask whether it was a teammate's car, or whether its driver was killed (then it breaks without a bang).
- New in 0.9.94, all asked for by him: one Custom Match button instead of host, join and practice, a list of matches that anyone can join and that Quick Match stays out of, a minimap, squad marks, kills and assists in the upper middle, broken windows that are open from any distance, and bots that are less precise with grenades. Enemies are **never** on a map, except while a ping grenade has found them, and since 0.9.95 within 10% of the map's width of one of our spawns (`GameConst.SPAWN_RADAR`, `GameClient.near_our_spawn`).
- Decided without him in 0.9.94: without a squad only you see your mark, a mark stays 10 seconds, and the list has no ping (there's no connection to a match before joining it).
- New in 0.9.93, all asked for by him: the window next to Quick Match with the game mode and the maps, a vote on the next map after each match, squads with a code, planks that clear the houses, no gaps below the terraces, landings at the top of the spiral stairs, only the picked class is highlighted, and Y on a controller only switches between the main gun and the second weapon ("quick melee is enough for controllers").
- Decided without him in 0.9.93: the vote ends early once everybody has voted (at least 8 seconds after the match), whoever takes longer than 14 seconds to load the next map comes in later, at most four maps to choose from, and house 21 lost its ramp because the plank next door ends there.
- New in 0.9.92, all asked for by him: a room in every camper with windows to shoot out, real water in the pools, trampolines that bounce, six roofs near the middle that people can get onto, rounded banks, no sliding on slopes, menus that work with a controller from end to end, shotguns whose pattern never changes when somebody moves (movement only shifts the point of aim), and the battle that was fought in Creekside (see the rules below).
- Decided without him. Ask him about these after he has played: no shooting while swimming, 100 kills to win at 12 v 12 and 150 above that, 12 against 12 as the usual size, one vehicle's explosion practically never sets off another any more, which six roofs, and that Quick Match takes turns between the maps when somebody has to host.

**Agreed for later**

- The next map is **random instead of voted** once there are more maps. He sees the vote as something for now.
- For that, a match with more than 16 people has to **split in two** when the next map is a small one: somebody else becomes the second host, and squads stay together. Until then a map that's too small can't be voted for.
- A real **friends list** (who is online, invite with one click) needs a service that knows who is online. Squads with a code are the way until then. Ask him before picking one.

**Ideas nobody has approved yet.** Ask before building any of them.

- Toilets that teleport to other bathrooms
- A sixth class
- A dedicated server on a spare PC
- Another boost for Stubby, which is still the weakest secondary in bot matches. Wait for how it feels to real players.
- Taking out the "Reset progress" button. It stays until the owner says so.

---

## 2. Rules from the owner

**Working together**

- Agree on a plan first. **Build nothing until he says "go".**
- Show him pictures while you work, not only at the end. **Whenever you put test pictures together into one sheet for yourself, send him that sheet as a file too.** On his phone he can't open what you only look at yourself. No extra pictures are needed for him.
- Always start from the newest version on GitHub, not from a copy an older chat still has. More than one chat may be working on the game.
- **Only he releases.** Push, wait for the green check, then tell him to press Run workflow.
- Say plainly what wasn't tested.
- He doesn't use the terminal. Give him steps he can click.
- Every file he downloads has the version in its name.
- His name stays out of everything here, tests included. The test player is called Tester.

**Design**

- Fast, readable and fun with a handful of friends. Bots fill the rest.
- Best class at most 1.5 times the worst in bot matches. How it plays with real people counts more.
- To fix a class, change the class. All bots keep the same logic.
- He dislikes damage drop-off. Only add it where he asks for it.
- Own team is always blue and on the left. Camos must never make a team hard to tell.
- The scoreboard never shows which classes the enemies play.
- He likes the city's lighting as it is. Don't change it.
- **Creekside is a nice suburb where a battle was fought**, and it should look like a real war went through. Whatever doesn't belong to a nice house has to look like somebody put it there in a hurry: planks lead up to balconies, never proper wooden stairs. Only a few of the biggest houses have something finer, like the iron spiral staircase.
- It has to run on weak PCs, including laptops with integrated graphics.

**Unlocking**

- **Everything new is bought with Tokenz by everybody.** Never add to `OLD_GIFTS` or `ALSO_FREE` in `catalog.gd`.
- Nobody ever loses something they own.

**Interface and texts**

- The mouse wheel always scrolls the page and never changes a value under it. Controls from `Kit` do this already.
- Every page has to work with a controller from end to end: the selection never gets lost, holding a direction keeps going, lists go around at both ends, and what's selected stands out on every color. See "Menus with a controller" below.
- Save buttons go at the top of settings pages.
- Texts are short and factual, with details behind Info buttons.
- Weapon names hint at the real gun without using its real name or a trademark.

**Turned down. Don't suggest again:** a Trapper class, a grappling hook, a construction theme, the old name "Class Shooter".

---

## 3. Mistakes that cost the most

1. **"Run workflow" ships to every player.** A push to `main` only makes a test build. There is no undo: players on a new version don't go back, so fix problems with a higher number.
2. **Update zips keep the old file names inside, forever** (`Class Shooter.exe`, `ClassShooter.x86_64`). Versions 0.5.5 and 0.5.6 accept nothing else, and people can skip versions.
3. **Raise `PROTOCOL_VERSION`** in `game_const.gd` when a message, `PlayerState`, the map or a shared rule changes. Otherwise old and new versions meet online and disagree.
4. **Raise `Baton.FORMAT`** when what the next host gets changes. It has to fit in 3600 bytes.
5. **A new field in `PlayerState`** needs all five of `reset`, `copy_from`, `write`, `read` and `matches`.
6. **`scripts/shared/` runs on both sides and has to give the same result.** No clock, no `randf()`, nothing that only one side knows.
7. **The bullet loop exists twice:** `GameServer._fire_bullets` and `GameClient._draw_bullets`. Change both.
8. **Never reuse an `ENetConnection`** for a second dial. It crashes release builds. See `Caller._dial`.
9. **Never rename a shop id** like `weapon/dmr`. Progress is saved by those. If it has to be, use `RENAMED` in `catalog.gd`.
10. **Never number a beta like 0.10.0.1.** The finished 0.10.0 would look older, and testers would be stuck.
11. **Never delete files by a pattern without reading the list.** `models/*_old.res` was meant for the older faces and took `smg_old`, the Grease Gun, with it. It was invisible in 0.9.95 and 0.10.0. `build.sh` now stops when a model is missing, and `weapons_test` would have found it too: run it before every version.

---

## 4. How the game is built

| Where | What |
|---|---|
| `scripts/main.gd` | Start page, starting a match, Quick Match, updates, moving between hosts |
| `scripts/server/` | `game_server.gd` is the whole match. Also bots, spawns, vehicles (`car_fires.gd`), breaking things (`wreckage.gd`) |
| `scripts/shared/` | The rules both sides run |
| `scripts/client/` | `game_client.gd`, drawing, sound, voice, settings |
| `scripts/online/` | Finding and reaching other players, changing hosts |
| `scripts/progress/` | Tokenz. All prices and rewards are in `catalog.gd` |
| `scripts/stats/` | The logbook and the Stats page |
| `scripts/update/` | Updates, betas, What's new |
| `scripts/ui/` | Menus and HUD. `kit.gd` is the shared look |
| `classes/`, `weapons/` | Balance numbers (`.tres`) |
| `extras/` | Map tools and tests. Not in finished copies |

`main.tscn` is nearly empty. Almost everything is made in code.

**A match**

- Whoever hosts runs a second, invisible copy of the game as the server. Their own game joins it like everybody else's.
- 60 ticks per second. Every player and bot makes a `PlayerCmd` per tick, and `Sim.step` runs `Loadout.step` and `Movement.step` on it, the same on both sides.
- The client goes ahead by itself. `_reconcile` corrects it when the server disagrees.
- The server rewinds other players by up to 0.6 s to check shots.
- Snapshots go out 30 times per second. The network is raw `ENetConnection`, without Godot's RPCs.

**Things that surprise people**

- `SimWorld.ray()` leaves its details in fields like `ray_pos`. The next call overwrites them.
- Players aren't physics bodies. The map is.
- Decoys are in `players`, with `decoy_of != 0`. Every loop over players has to decide about them.
- Red and blue are swapped per viewer. Never show an internal team name.
- What somebody sees and what stops them are separate on the map: `look.tscn` against `solids.res`.
- Leftovers of the old name, like `classshooter-`, `clshoot/`, `CSHOOT` and "class shooter seat", are needed to stay compatible.

**Online**

- Players connect directly. They find each other by LAN, PeerJS, two public MQTT brokers and game codes. These are free services of others and could go away.
- Two players who both have strict routers can't connect.
- A slow PC can stand still for a long time while it loads a map and draws it for the first time. The host waits 35 to 45 seconds for it then, and 15 to 30 later (`_set_patience`).
- When the host leaves, `Baton` carries the score, clock, seats, broken things, damage and vehicles to the next one. Positions, mines, fire and grenades are lost.

**Breaking things and vehicles**

- What a thing can take is in `Breakable.KINDS`.
- Vehicle health, burning time and blast are at the top of `car_fires.gd`. One car should set off another at most 10% of the time (`t_chain.gd` checks it).
- A footbridge is such a thing too, with `bridge = true`: its own stages of damage, pieces that fall into the water one after the other, and an own region in the bots' walk map that gets switched off (`BotNav`).
- `SimWorld.props_near()` finds things quickly. Never loop over all of them for every shot or blast: Creekside has 1,100.

**The city**

- `extras/map/README.txt` says which tools run in which order.
- Some files those tools need were never put on GitHub, so the city can't be fully rebuilt from here. **Save the sources of every new map in this repository.**

**Menus with a controller**

- `scripts/ui/pad_nav.gd` moves the selection, draws the white frame and scrolls. It works by itself for every button, slider, list and text box, so new pages need nothing special. `pad_keys.gd` is the keyboard on the screen.
- A page can help it with `set_meta`: `"tabs"` on a row of tabs (LB and RB), `"start"` on the main button (Start presses it), `"first"` where to begin, `"reading"` for long texts, and `"keys"` for what a text box takes (`"digits"`, `"code"`, `"name"`).
- When a page builds itself anew, `PadNav` finds the place again. Never call `grab_focus` with the mouse in use.

**More than one map**

- `scripts/shared/map_list.gd` has the maps, with the size of the teams and the kills to win. Settings that differ per map have its name at the end, like `practice_bots_creekside`.
- The very first message of a server says which map it is (`Protocol.S.PLACE`). The client loads that one.
- The city stays the first map: the menu shows it in the background.
- `quick_off` and `host_off` have the maps somebody has taken off, so a new map is on for everybody (`Settings.maps_on`). Quick Match only joins games on maps that are on. When it hosts, the maps take turns for the first match, and after that people vote.
- A new map needs a line in `MapList`, a picture `textures/map_<id>.webp` (480 x 270), and settings with its name at the end. Every list of maps in the menus comes from there, and so do the game modes (`MapList.MODES`, only one so far).
- With `homes_alike`, a team starts in any of its houses that's safe. In the city the middle one is preferred.
- Everything that draws needs room for the largest map, see `Effects.EVERYWHERE`. `Wire.put_place` reaches 255 m from the middle.

**The next map**

- `GameServer.opts.places` has the maps of this match with their sizes. With two or more, `_open_vote` sends the list (`S.BALLOT`) when a match ends. Counting is done by the server only.
- `_change_map` throws the old `SimWorld` away and loads the new one, while everybody stays connected. The clients get `S.PLACE` again: `main.gd` builds a new `GameClient` and hands it the old connection (`hand_line`, `adopt`). Id, team, squad and settings stay, the rest starts anew.
- Whatever the server keeps about a map has to be cleared in `_drop_map`. Doors of the old map once opened on the new one.
- The next host gets the list too (`Baton.places`).

**Custom matches**

- `host_who` is 0 for only me (`local_only`), 1 for friends, 2 for anyone (`opts.listed`). `opts.open_to_all` is only for matches that Quick Match itself has started.
- `OpenListing` puts listed matches at other places than those for Quick Match (`list_topic`, `list_name`). `MatchBrowser` asks there every 5 seconds. A match on the list only gives its game code, no address, and joining goes the same way as with a typed code.

**Maps, spawns and squad marks**

- `map_view.gd` draws who shows up on a map, for all of them: `minimap.gd`, and `map_sheet.gd`, which is the big map (`big_map.gd`) and the one on the spawn screen (`class_picker.gd`).
- **Health packs:** `MapPlan.health_spots` has one spot in every room, found by `find_rooms.gd` (its top says how, run it after a map has changed). The server picks one per house. Decided without him: they heal half like before, all of them take 60 seconds now (it was 15), the shops in the city count as houses, and the three on Creekside that lie outside stay where they are.
- `C.DEPLOY` carries the picked spawn: 0 for the safest one, otherwise the number of the house (`GameMap.get_homes`, from 1). The letters A, B, C go from north to south and are only for people (`GameClient.spawns_of`). The next host gets it too (`Baton.Seat.home`).
- **No IP addresses** in anything players see or type: his rule. The game uses them inside, and the connection report says "(address 1)" instead. `--join=` still takes one, for tests.
- `minimap.gd` uses the pictures of `MapPlan`, the same as the heat map. A new map needs them.
- A mark goes to the host (`C.MARK`), and from there only to the squad (`S.MARK`).

**Squads**

- `scripts/online/squad.gd`. There's no server for them: everybody says every few seconds on the public MQTT boards that they're there. The place is made from the code, so nobody else finds it. The one with the lowest number leads, and everybody follows into the leader's match by its game code.
- The host only learns a number for the squad and how many are coming (`HELLO`). It puts them on one team and keeps places for 90 seconds (`_team_for`, `_held`).
- `GameConst.SQUAD_SIZE` is 8, a whole team in the city.

**Creekside**

- Made by `extras/map/creekside.py` out of `creekside.json`, which has every road, house, fence and tree. `extras/map/setup.sh` sets the tools up, and `README.txt` there has the steps. Nothing is missing on GitHub.
- `fine.py` gives houses, gardens and streets their details. It works from the floor plan, so it fits every house. `FINE` and `FINE_AREA` at the top of `creekside.py` say where; that's everything now. Beyond the edge of the map things stay simple.
- `with s.thing('chair'):` around what draws something makes it breakable. `broken.py` turns that into hit boxes, pieces and the light behind them.
- The end of a chunk's name says how far away it's drawn, see `map_look.gd`: `_in` rooms, `_in_near` small things in them, `_near` small things outside, `_mid` what stands in the gardens. Put new things into the right one. On low, medium and high, 320,000, 430,000 and 550,000 triangles are in view on average, and never more than about a million.
- `CLIMB` in `creekside.py` has the six houses with a way onto the roof. `t_roofs` walks up all of them.
- Planks between houses are the `planks` in the json, from the middle of one end to the other. `creekside.py` opens the railings there and says "!!" when one goes through a wall. The landing of the spiral stairs has a slanted edge, because people walk up below it. `t_planks` walks over all of it.
- `war.py` has everything the battle left: planks, spiral stairs, shell holes, holes in walls and roofs, sandbags, wrecks. Where it all is: the lists in `creekside.json` (`battle.py` looks for places) and `HITS` in `creekside.py` for the houses. The houses people start in stay whole.
- `s.soot.append(...)` burns a place into the light, `build.py` does the rest. `s.smolder` puts thin smoke there. The smoke behind the roofs is part of the sky (`sky.gdshader`), for maps whose `background` is `suburb`.
- A shell hole has to be cut out of the ground first (`land.gone` in `build_ground`), so its place has to be known before anything is built.
- Pools are in `GameMap.pools`, with their own water level: always ask `SimWorld.water_at()`, never `GameMap.water`. Things with `bouncy` in `Breakable.KINDS` throw people up.
- `MapSounds` plays the surroundings. `GameMap.background` says which ones. The sounds are made by `extras/tests/make_audio_100.py`.
- Rooms are only drawn up close (`MapLook.INSIDE_FAR`), and whole windows turn solid before that. A house with a broken window or door keeps its rooms from much further away (`OPEN_FAR`, `window_broke`), and a hole in the glass is always see-through. Somebody could stand behind it.
- `screens` in the json are the hedges, walls and trucks that cut long views. `screens.py` finds places for them.

**Water**

- Everything below `GameMap.water` is under water. The rules are in `movement.gd` and `loadout.gd`, the numbers in `game_const.gd` (`WADE_FROM` to `WET`). Too deep to stand means swimming: slow, and with both hands busy.
- Bots have separate walkable maps for it, `walk_wade.res` and `walk_swim.res`, made by the importer. They cost more than land, so bots prefer bridges. RC cars never use them.
- Don't cut the water into pieces whose edges don't match. Bots can't get from one to the next and get stuck.
- After moving furniture, run `t_doors`: on Creekside it once found 17 doors with something right behind them.
- Rocks in the water need a meter between them, or people get stuck in there (`t_swim` finds such places).

**Bots on Creekside**

- `BotMap` knows the crossings and where people died lately. Bots pick a crossing by its length and the trouble there, and stay with it for 15 seconds.
- `GameMap.lookouts` is the share of bots that like upstairs windows. Whoever shoots from up there gets hunted.
- One path search per tick for all bots together (`may_ask`), otherwise the host stutters with 32 people.

---

## 5. Testing

Import once with `godot --headless --path . --import`. Set `HOME` and `XDG_DATA_HOME` to an empty folder first, a separate one for each run at the same time.

```bash
# The file starts with "extends SceneTree"
godot --headless --path . --script res://extras/tests/t_rules.gd
# The file starts with "extends Node"
godot --headless --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_beta.gd
```

A file that starts with the name of another test, like `t_090`, runs the same way as that one: the first way here. Started the other way it waits forever. "SCRIPT ERROR: Compile Error" at the top of the first kind is normal. The last line counts.

| For | Run |
|---|---|
| Rules and guns | `t_rules`, `t_070`, `t_073`, `t_074`, `t_081`, `t_090` |
| Breaking things, vehicles | `t_075`, `t_cars`, `t_chain`, `t_sync75` |
| Tokenz and shop | `t_progress`, `t_shop`, `t_economy`, `t_090shop` |
| Betas | `t_beta` |
| Footbridges | `t_bridge` |
| Pools, trampolines, slopes, roofs, planks, spiral stairs | `t_pool`, `t_roofs`, `t_planks` |
| Shotguns | `t_pellets`: the pattern stays the same, whatever somebody does |
| Menus with a controller | `t_pad` for the start page and everything behind it, `t_pad2` for the menus in a match. Both press thousands of random buttons too. `t_pad3` for the Quick Match window, squads and the vote, `t_hover` for the highlights when switching between mouse and controller. All with a window |
| Votes and map changes | `vote_test.sh 2 120`: a host and 2 guests vote after each match for 120 seconds, in turns for another map |
| Squads | `t_squads` for the rules. Over pretend routers: `move_test.sh` with `--squad=make:3` and `--squad=join:2`, see `move.gd` |
| Pictures of those menus | `shots_093 --out=folder`, with a window. `shots_094` for Custom Match, the minimap and marks. `shots_095` for the spawn screen, the big map, the spawn radar and the Character tab, with checks |
| Health packs in houses | `t_packs`, with `--map=creekside` |
| Ping grenades on roofs | `t_ping`, with `--map=creekside` |
| RC cars get shot | `t_rc`, with `--map=creekside`, and `--blast=1` for grenades next to them |
| Custom matches online | `move_test.sh` with `--open=1` for the host and `--do=browse` for a guest. `--mark=1` sets squad marks |
| How long the game stands still when a match begins | `t_first`, with a window |
| Many people | `t_sync75` and `t_bytes` with `--map=creekside --size=16`, `t_big` for the menus and the scoreboard |
| After a map change | `check`, `t_doors`, `t_windows`, `t_homes`, `t_keepout`, `t_ways`, `t_leftover`. `t_doors`, `t_windows`, `t_keepout`, `t_topple` and `t_cars` take `--map=creekside` |
| A whole map | `t_mapbots` with `map_report.py` for numbers and pictures, `t_clumsy` for places to get stuck, `map_shots` for pictures |
| What it sounds like when nobody shoots | `t_sounds`, with a window |
| Water | `t_swim`, and `t_clumsy` with `--creek=1` |
| Crossing the creek | `t_cross` walks straight over everything, `t_exposed` counts from where people can be seen on the way |
| Quick Match | `quick_test.sh`: two people behind pretend routers. `SA="--set=quick_off:city"` in front of it says which maps the first one doesn't want, `SB` the same for the second |
| Bots and grenades | `t_botnades`: kills per grenade. It needs 9,000 seconds of match or more, `--guess=0` is without their mistakes |
| Balance | `t_balance` with `bal81.py`, `t_compare` for two versions, `t_secondaries` |

- Balance runs need at least 1500 seconds of match time. Short ones say nothing.
- Bots don't slide or control recoil, and they barely work together, so they miss a lot of what people do.
- `t_outbots` and `t_rails` run into their time limit. They did in 0.9.0 too, so it isn't new.
- `t_server` was already outdated in 0.7.4: it looks for a map that no longer exists. Always use a time limit.
- Many `.sh` tests have fixed paths in them.

**Never tested during development:** a real Windows PC (only Wine), two real PCs over the internet, a real controller, frame rates on a real graphics card. For those, reports from players are all there is.

---

## 6. Putting out a version

1. Set the version in `project.godot`, and twice in `export_presets.cfg` with four numbers (`0.9.3.0`).
2. Add the version to the end of `whats_new.json`. That's both the page in the game and the text on GitHub. For a finished version after betas, their pages become one page.
3. Update `README.md`, `READ ME FIRST.txt` and `HOW TO PLAY.txt` if something in them changed.
4. Raise `PROTOCOL_VERSION` if needed.
5. **Update this file.**
6. Push to `main` and wait for the green check.
7. The owner opens Actions > "Release the game" > Run workflow.

`build.sh` stops if the version or name doesn't match everywhere. A red X with "already out" only means that the button was pressed twice.

**Betas** go on the branch `beta`, with a third number of 90 or more, and out through "Release a beta". The steps are in `READ ME FIRST.txt` under "PUTTING OUT A BETA".

**Never change these, or installed games stop updating or lose their saves:** the address and layout of `update.json`, the `--are-you=` check that answers with 42, the save folder "Project Downtown", and `project_settings_override`. Never create a new repository called `Class-Shooter`: the oldest versions rely on GitHub forwarding that name.

---

## 7. Known problems

- Two players with strict routers can't connect to each other.
- Stubby is last among the secondaries in bot matches: 0.67 kills per death, against 1.50 for the Klock (0.9.1).
- Somebody who joins late doesn't see grenades in the air or dropped first aid kits.
- With a high ping, a shot can hit glass that already looked broken. Windows aren't rewound.
- The programs aren't signed, so Windows warns about an unknown publisher.
- `game_server.gd` (3,784 lines) and `game_client.gd` (3,067) are very big.
- Creekside, in matches with only bots: 0.7 to 0.8 deaths per person and minute, half as many as in the city. They spend 14% of their time upstairs.
- 16 v 16 on Creekside: the host sends 235 kbit/s to every player (12 v 12: 180, city 8 v 8: 130), and its work per tick is 4 ms on average, 18 at worst, on the slow test machine. Nobody has tried it with more than a few real players.
- Nobody has measured the frame rate of Creekside on a real graphics card. It draws about as many triangles as the city but needs more draw calls: up to 420 per picture, against 144.
## 8. Tried and dropped

| Tried | Why it went | Now |
|---|---|---|
| Grappling hook, cover wall, sticky bombs | Not fun, or easy to abuse | Hellfire, dash, decoys |
| Infrared alone for James | Too weak | Hellfire |
| Turning limit on Bob's charge | Felt bad | He turns freely |
| Launcher as Carl's second weapon | Didn't suit him | It's his primary |
| Bushes that block | Annoying | They only slow RC cars |
| Gun smoke | Hid the sights | Gone |
| Vulkan for everybody | Black screen on old graphics cards | The game picks by itself |
| One matchmaking service | Down at the wrong moment | Several |
| Full damage between cars | Chain reactions | 45% |
| Footbridges with open rails | People on them were seen from everywhere | Boards on alternating sides, 1.92 m high |
| Drawing only what isn't hidden behind houses (occlusion culling) | Saved 0 to 9% on Creekside | Fewer triangles per house |

## 9. Versions

| Version | Protocol | In short |
|---|---|---|
| 0.10.1 | 27 | Grease Gun visible again, Tucker 15% slower, no message for whoever got pinged |
| 0.10.0 | 27 | Creekside, and everything from the betas below |
| 0.9.95 (beta) | 27 | Spawn screen with a map, spawn radar, the whole map on M, Character tab, no IP addresses |
| 0.9.94 (beta) | 26 | Custom Match with a list of open matches, minimap, squad marks |
| 0.9.93 (beta) | 25 | Squads, a vote on the next map without anybody leaving, maps and game mode next to Quick Match, planks and gaps on Creekside fixed |
| 0.9.92 (beta) | 24 | All of Creekside in full detail, with the battle that was fought there. Roofs, campers to hide in, pools, trampolines, its own sounds, Quick Match on both maps, menus with a controller, shotgun patterns |
| 0.9.91 (beta) | 23 | Creekside: one finished corner, everything breaks and burns, footbridges fall, up to 16 against 16. Tougher vehicles everywhere |
| 0.9.90 (beta) | 22 | Creekside, plain version: a second map, water and swimming, up to 12 against 12 |
| 0.9.2 | 21 | Betas by choice |
| 0.9.1 | 21 | Cars hurt everybody, wreckage, Stubby and Thumper tuning |
| 0.9.0 | 20 | Camos, skins, impact grenade, burning vehicles |
| 0.8.2 | 19 | Quick melee |
| 0.8.1 | 19 | Weapon names, melee slot, grenade in the hand, Stubby |
| 0.8.0 | 18 | Tokenz and unlocks |
| 0.7.5 | 17 | Over 500 things can break, bullets go through thin things |
| 0.7.4 | 16 | Bigger blasts, open bushes, longer slide window |
| 0.7.3 | 15 | New reloads |
| 0.7.2 | 14 | Weapons per character |
| 0.7.1 | 13 | Freeze after a match fixed |
| 0.7.0 | 13 | Carl, new guns and grenades |
| 0.6.1 | 12 | Sliding, sights, noise filter |
| 0.6.0 | 11 | The match goes on when the host leaves |
| 0.5.5 to 0.5.7 | 10 | First release on GitHub, automatic updates, new name |

---

## Keeping this file up to date

Do this for every version and beta, in the same push as the version itself:

1. Change the table at the top.
2. Rewrite section 1. It always shows only the current state: move finished things out, and keep just the last three versions under "Just finished".
3. Add a line to section 9.
4. Add new rules from the owner, new known problems, and anything that was tried and dropped. Take out problems that are fixed.
5. When work stops halfway, write down in section 1 what's done, what's left and which branch it's on.

Keep it short enough to read in one go. **This repository is public:** no real names, private details, passwords, keys, or plans the owner hasn't made public.
