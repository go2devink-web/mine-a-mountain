# Mine a Mountain

A complete, self-contained Roblox mining game: **meet in a lobby, roll the Mystery Case, pick a 30, 20 or 15-minute run, dig into a 160-stud-tall voxel mountain where stone gets tougher the higher or deeper you go, haul ore to a smoking Smelter, upgrade your pickaxe from Wooden to Diamond, then watch your results screen show the cash you earned and the percent of the mountain you destroyed.**

Zero external assets. Every block, tree, cloud, building, lobby crate, pickaxe, particle and pixel of HUD is built from Luau code at run time.

![status](https://img.shields.io/badge/status-playable%20v2-ffbe50)
![engine](https://img.shields.io/badge/engine-Roblox-6ee1ff)
![players](https://img.shields.io/badge/players-1%2B%20co--op-78eb96)

---

## Play it right now (no coding)

1. Download **[MineAMountain.rbxlx](MineAMountain.rbxlx)** from this repo.
2. Double-click it. Roblox Studio opens with the whole game inside.
3. Press **F5** (or click Play). When the **HOW TO PLAY** card appears, click **LET'S DIG**.

You start in the lobby. Walk into the glowing purple circle on the right to open the **Mystery Case**, or step up to one of the three colored difficulty pads straight ahead and press its prompt to start a run.

> A `.rbxlx` file is a Roblox **place** - the same kind of file Studio saves. The whole world, lobby, mountain, HUD, pickaxe and game logic live inside it. Nothing else needs installing or importing.

---

## The round loop

| Phase | What happens |
|---|---|
| **Lobby** | You spawn at `(0, 206)` on the lobby plaza. Step into the glowing circle around the Mystery Case crate to open its roll UI. Pick a difficulty pad when you are ready. |
| **Get ready** (5s) | Everyone is teleported to the arena camp at the foot of the mountain. The timer pill counts down the 5-second ready check. |
| **Run** | The timer counts down from **30:00 (Easy)**, **20:00 (Medium)** or **15:00 (Hard)**. Mine, auto-sell at the Smelter, upgrade at camp, climb the summit and hunt the Mountain Heart. |
| **Results** | When the timer hits zero - or the mountain is 100% cleared early - mining stops, your backpack is auto-sold, any clear bonus is paid, and a results card appears showing **cash earned this run** and **% of the mountain destroyed**, plus a breakdown. |
| **Back to lobby** | Click **COLLECT & RETURN TO LOBBY** (or wait 12 seconds). Everyone returns to the lobby, a fresh mountain grows with new ore veins and a new Mountain Heart, and the next run can start. |

The top-centre **timer pill** is always visible: in the lobby it says `LOBBY / READY`, during a run it shows the difficulty and `MM:SS`, and under 60 seconds it turns red with `HURRY!`.

### What carries over and what resets

- **Carries over:** coins, pickaxe/backpack/boots tiers, summit count, lifetime stats, and unused Lucky Charms / Time Boosts.
- **Resets each run:** the mountain (new ore layout and Heart), backpack contents, summit claim for that mountain, and the run's cash/percent counters.
- **Joining mid-run:** a player who joins while a run is starting or running is teleported straight to the arena camp and included in that run's results.

---

## Controls

| Action | Desktop | Phone / tablet | Gamepad |
|---|---|---|---|
| **Mine** | Hold left click on a mountain block | Aim with the center dot, then hold the **MINE** button | Hold **X** or **R2** while looking at a block |
| **Sell ore** | Walk within 15 studs of the **Ore Smelter** at camp - it sells automatically | Same | Same |
| **Use a camp station** | Press **E** at the on-screen prompt | Tap the on-screen prompt | Press **X** at the prompt |
| **Start a run / roll the case** | Press **E** at a difficulty pad prompt / step into the case circle | Tap the prompt / step into the circle | Press **X** at the pad prompt |
| **Equip pickaxe** | It is equipped automatically; press **1** or use the hotbar if you unequip it | Tap the pickaxe slot in the hotbar | Use the hotbar |

The bottom of the screen always tells you what to do next: targeting a block shows its name, value and HP bar; standing at a camp station shows the next upgrade and whether you can afford it; a full backpack points you to the Smelter; the lobby hint points you to the case circle and difficulty pads.

---

## Difficulty and rewards

| Difficulty pad | Timer | Cash multiplier | Notes |
|---|---|---|---|
| **EASY** (green pad) | 30:00 | 1.0x | Longest run, relaxed pace |
| **MEDIUM** (gold pad) | 20:00 | 1.25x | Less time, better ore payouts |
| **HARD** (red pad) | 15:00 | 1.6x | Shortest run, biggest payout per ore |

- The **cash multiplier** applies to ore sold at the Smelter and to ore auto-sold when a run ends, including the Mountain Heart.
- **Summit reward** is +$150 (flat) once per player per run.
- **Clear bonus** is +$500 (flat) to every miner if the mountain is 100% cleared before time runs out; clearing ends the run immediately and goes to Results.
- **Run cash** on the results screen is the gross cash earned during that run (ore sales + summit + auto-sold backpack + clear bonus). Buying upgrades during the run spends coins from your wallet but does not reduce run cash.
- All players on the server share the run and the timer. Whoever presses a difficulty pad becomes the **starter**; their Time Boosts are added to that run's timer.

---

## Lobby Mystery Case

The lobby has a glowing purple circle around a gold-lidded crate, off to the right of the path from the spawn pad to the difficulty pads. **Step into the circle** and the lid swings open and the **MYSTERY CASE** UI appears. Step out (or press **X**) to close it.

Each roll costs **$150** and gives exactly one reward:

| Roll result | Chance | What you get |
|---|---:|---|
| **Cash** | 40% | +$200 (net +$50 after the roll) |
| **More Cash** | 27% | +$500 (net +$350) |
| **A Lot of Cash** | 13% | +$1,500 (net +$1,350) |
| **Lucky Charm** | 12% | Next run: +25% ore cash per charm (charms stack) |
| **Time Boost** | 8% | Next run you start: +60 seconds on the timer per boost (boosts stack) |

- **Lucky Charm** is consumed automatically when you enter a run. Example: 2 charms = +50% ore cash for that run. The timer pill shows `Lucky +50%` and the results breakdown lists the bonus.
- **Time Boost** is consumed only when you are the player who starts the run. Example: 2 boosts = Hard run starts at 17:00 instead of 15:00. If someone else starts the run, your Time Boosts stay saved for the next run you start.
- Rolling costs coins from your wallet; the case never takes you below $0.
- The roll UI shows your cash, roll button, owned charms/boosts, the five possible rewards with odds, and a result banner after each roll. All four crate/case states are animated: closed lid, open lid, roll wiggle and a particle burst.

---

## Blocks, ores and height/depth hardness

Ore odds get richer the higher you go and the deeper inside the mountain a block sits, and ores have a small chance to spread into neighbouring stone to form little veins. Every mountain is **about 13,000 blocks** and has exactly one Mountain Heart.

### Hardness climbs the higher or deeper you go

Every non-dirt block's HP is:

```
HP = base HP + round(elevation x 12 + depth x 0.6)
```

- **elevation** is 0 on layer 0 (the bottom of the mountain) and 1 on layer 31 (the summit layer). Going higher adds up to **+12 HP**.
- **depth** is how many blocks below that column's top surface the block sits. Going deeper/lower into the mountain adds **+0.6 HP per block** (about +1 HP every 1.7 blocks; up to +19 HP at the bottom of the tallest columns).
- **Dirt** is the only exception: it stays at **1 HP** everywhere and never scales.
- The **Mountain Heart** uses the same formula: base 45 + 15 at its layer-17 core spot = **60 HP**.

| Example Stone block | HP | Wooden Pickaxe hits (1 damage each) |
|---|---:|---:|
| Regular Stone on the low foot surface | **4** | **4** |
| Stone halfway up the surface | 10 | 10 |
| Stone on the summit surface | 16 | 16 |
| Stone at the bottom of the tallest column (31 deep) | 23 | 23 |
| Mountain Heart (layer 17 centre, 14 deep) | 60 | 60 |

Generated Stone runs from **4 HP** on the low outer foot up to **23 HP** deep inside or high up (average about 12.6 HP in a test seed). The softest blocks are the low foot-surface Stone blocks, which is where a new Wooden Pickaxe should start. **Dirt stays 1 HP.**

### How base HP and pickaxe damage combine

| Block | Sells for | Base HP | Where it lives |
|---|---:|---:|---|
| Dirt | $1 | 1 (never scales) | Grass-topped blocks on the lower slopes, plus soil just beneath them |
| Stone | $2 | 4 | Everywhere - the bulk of the mountain |
| Coal | $5 | 5 | Common near the surface and everywhere at depth |
| Iron Ore | $10 | 6 | Fairly common, more likely deeper and higher |
| Gold Ore | $22 | 8 | Deeper, higher and nearer the centre of the mountain |
| Amethyst | $45 | 11 | Deep, high or central blocks; grows as neon crystal shards |
| Diamond | $90 | 15 | Rare - deepest, highest, most central rock; neon crystal shards |
| Mountain Heart | $1,500 | 45 (60 at its core spot) | One per mountain, at the exact centre on layer 17 |

A pickaxe's **Damage** is subtracted from a block's remaining HP on every accepted swing. The hits needed are `ceil(HP / Damage)`:

| Block HP | Wooden (1) | Stone (2) | Iron (4) | Gold (6) | Crystal (9) | Diamond (14) |
|---:|---:|---:|---:|---:|---:|---:|
| **4** (regular low Stone) | **4** | **2** | **1** | 1 | 1 | 1 |
| 10 (mid-height Stone) | 10 | 5 | 3 | 2 | 2 | 1 |
| 16 (summit Stone) | 16 | 8 | 4 | 3 | 2 | 2 |
| 23 (deepest Stone) | 23 | 12 | 6 | 4 | 3 | 2 |
| 60 (Mountain Heart) | 60 | 30 | 15 | 10 | 7 | 5 |

So regular low Stone goes **4 hits (Wooden) -> 2 hits (Stone) -> 1 hit (Iron)**; on the tough high/deep blocks every better pickaxe keeps cutting the hit count. Better pickaxes also swing faster (cooldown table below).

**Only pickaxes change block damage for now.** Difficulty only multiplies cash, Lucky Charms only multiply ore cash, and Time Boosts only add seconds - none of them change how many hits a block takes.

**Ore visuals:** base blocks use varied stone/dirt colours and materials. Each ore block gets 2 extra ore pieces (5 on the Mountain Heart) placed first on faces that are exposed to the outside of the mountain, so veins are visible from the trail before you start digging and revealed as you dig in.

### How big is the mountain now?

- **37 x 37 column footprint** clipped to a circle (radius 18 blocks = 185 studs wide).
- **32 blocks tall** = **160 studs** from the valley floor to the summit plateau.
- About **13,000 breakable blocks** plus about **8,500 ore nuggets/shards**: roughly **21,700 terrain parts**, about 3.3x the block count of v1's mountain.
- Centre is at `(0, -40)`, so its front face stays at `z = 52.5`, just past the camp trail.

In the offline test seed the generator produced 13,141 blocks: 1,847 coal, 1,444 iron, 665 gold, 205 amethyst, 111 diamond, 583 dirt, 8,285 stone, 1 Heart and 8,549 nuggets. Seeds vary per run.

---

## Upgrades

Camp stations only work during a run (they refuse politely in the lobby and on the Results screen). Upgrades you buy are permanent and saved.

### Pickaxe Forge - Wooden first, then Stone and beyond

| Pickaxe | Cost | Damage | Seconds between swings | Head look |
|---|---:|---:|---:|---|
| Wooden Pickaxe | Free (starting tool) | 1 | 0.42 | Wood material, warm wood colour |
| Stone Pickaxe | $100 | 2 | 0.40 | Slate material, stone grey |
| Iron Pickaxe | $300 | 4 | 0.36 | Metal, silver |
| Gold Pickaxe | $750 | 6 | 0.33 | Metal, gold |
| Crystal Pickaxe | $1,600 | 9 | 0.30 | Neon purple |
| Diamond Pickaxe | $3,500 | 14 | 0.27 | Neon cyan |

### Backpack Tent

| Backpack | Cost | Ore capacity |
|---|---:|---:|
| Canvas Backpack | Free (starting bag) | 30 |
| Leather Pack | $100 | 50 |
| Miner's Pack | $250 | 85 |
| Expedition Pack | $550 | 130 |
| Titan Pack | $1,200 | 220 |

### Boots Stand

| Boots | Cost | Walk speed | Jump power |
|---|---:|---:|---:|
| Hiking Boots | Free (starting boots) | 16 | 66 |
| Climber's Boots | $120 | 20 | 70 |
| Summit Boots | $300 | 24 | 74 |
| Skyrunner Boots | $650 | 29 | 79 |

Regular Roblox jump power is 50 (about a 6-stud jump). Hiking Boots start at 66 (about an 11-stud jump), which clears the mountain's 5-stud voxel steps and its 10-stud terraces comfortably.

---

## Smelter smoke

The Ore Smelter on the right side of the arena camp is now a proper furnace:

- At rest, the chimney gives off a thin wisp of smoke (`ParticleEmitter.Rate = 2`).
- Whenever ore is sold - by auto-sell at the Smelter or by the backpack auto-sell at the end of a run - the server boosts the chimney smoke to `Rate = 42`, flares the furnace mouth light (brightness 3 -> 6, range 20 -> 26) and broadcasts a `Smelt` effect.
- Clients spawn a burst of 20 rising grey smoke puffs at the chimney and play a low puff sound.
- After 2.5 seconds the smoke settles back to its idle wisp.

---

## World layout

```
                         far snowy mountain range (backdrop)
        -----------------------------------------------------------------
        |  ARENA (z -160 .. 118)                                        |
        |      voxel mountain: centre (0, -40), 185 wide, 160 tall      |
        |      peak & summit dais: (0, 160..163, -40)                   |
        |      Mountain Heart: (0, 87.5, -40)                           |
        |      trail slabs: z 56 .. 84                                  |
        |      ARENA CAMP (z 71 .. 101):                                |
        |        Pickaxe Forge (-14, 0, 80)   Ore Smelter (14, 0, 80)   |
        |        Backpack Tent (-24, 0, 92)   Boots Stand (24, 0, 92)   |
        |        Campfire (-10.5, 0, 71)      Spawn pad (0, 0.6, 93)    |
        -----------------------------------------------------------------
                (invisible arena boundary wall at z = 118)
                (40 studs of grass - not walkable between areas)
        -----------------------------------------------------------------
        |  LOBBY (z 158 .. 234, x -34 .. 34)                            |
        |      spawn pad (0, 1, 206)  -> SpawnLocation                  |
        |      Mystery Case circle (17, 1, 194), radius 6.5             |
        |      Easy pad (-14, 1, 176)                                   |
        |      Medium pad (0, 1, 172)                                   |
        |      Hard pad (14, 1, 176)                                    |
        |      live status board (0, 7.4, 164)                          |
        |      lanterns at (+-20, 170/210), corner trees                |
        -----------------------------------------------------------------
```

- The **case circle is intentionally off to the right** of the straight path from spawn to the difficulty pads, so walking up to a pad never pops the case UI open by accident.
- The old v1 camp layout check still applies: station slabs, lantern posts, campfire, trail slabs, crates and forge props do not overlap.

---

## Saving

Progress is saved with Roblox **DataStoreService** (`MineAMountain_v1`):

- coins
- pickaxe tier, backpack tier, boots tier
- number of summits claimed
- owned **Lucky Charms** and **Time Boosts**
- lifetime ore mined, blocks mined and trips sold
- the backpack, run cash and the current mountain are **not** saved

If DataStore is unavailable - for example, in Studio with **Enable Studio Access to API Services** turned off - every load and save is wrapped in `pcall` and the game quietly runs as session-only. In a published Roblox experience, progress persists between visits.

Leaderstats shown in the Roblox player list: **Coins**, **Ore** (current backpack count) and **Summits**.

---

## Files

```
MineAMountain.rbxlx                      <- open this in Roblox Studio (one-click place)
default.project.json                     <- Rojo project for live-sync editing
stylua.toml                              <- formatter settings
build/build_rbxlx.py                     <- packs the three scripts into MineAMountain.rbxlx
src/ReplicatedStorage/Shared.luau        <- balance tables: blocks, pickaxes, backpacks, boots, difficulties, case, locations
src/ServerScriptService/Main.server.luau <- world + lobby builder, mountain generator, run state machine, case, saving
src/StarterPlayer/StarterPlayerScripts/Client.client.luau <- HUD, timer pill, case + results UIs, input, FX, sounds
README.md                                <- this file
WORKLOG.md                               <- dated record of what changed and what is next
```

### Editing with Rojo (optional)

The repo is a normal Rojo 7 project:

```powershell
rojo serve
```

Then in Studio: **Plugins -> Rojo -> Connect**. Rebuild the place file any time with:

```powershell
python build/build_rbxlx.py
# or
rojo build -o MineAMountain.rbxlx
```

The build script validates the XML and checks that the scripts embedded in the `.rbxlx` match the files on disk byte-for-byte.

### Balancing

Almost everything you would want to tune lives in [`src/ReplicatedStorage/Shared.luau`](src/ReplicatedStorage/Shared.luau):

- `Config`: mountain size (`GridRadius`, `PeakHeight`, `CenterZ`), run countdown, results duration, summit reward, clear bonus, sell radius
- `Shared.Lobby`: lobby case circle position/radius and difficulty pad positions
- `Shared.Difficulties`: timer minutes and cash multiplier per difficulty
- `Shared.Case`: roll cost and the five reward weights/amounts
- `Shared.Blocks`, `Shared.Pickaxes`, `Shared.Backpacks`, `Shared.Boots`: values, hardness, damage, cooldown, cost, capacity, speed, jump

Mountain shape and ore odds live in `generateMountain` / `rollOre` in `Main.server.luau`.

---

## Verification

Roblox Studio was not opened while building this update, so verification used local tools plus an offline mock of Roblox that runs the real `Shared`, server and client scripts together:

- **Luau compiler:** all three scripts compile with `luau-compile` (exit 0).
- **Formatter:** `stylua --check` passes with the repo's `stylua.toml`.
- **Roblox API check:** every `Enum.*`, class name, property and method used in the scripts was checked against the Roblox API dump (8 MB, 978 classes, 682 enums).
- **Place file:** `python build/build_rbxlx.py` validates the XML and verifies all embedded scripts are byte-identical to source; `rojo build` also succeeds.
- **Offline mock playthrough:** **373 desktop checks** and **51 touch/small-screen checks** pass (424 total). Coverage includes:
  - giant mountain generation (13,141 blocks, 111 diamonds, 205 amethyst, 665 gold, 1,444 iron, 1,847 coal, 1 Heart, 8,549 nuggets), arena camp, lobby, 7 prompts, lobby board status and SpawnLocation in the lobby
  - Lobby guards (mining, Smelter, Forge all refused in the lobby), Wooden Pickaxe start, Hiking Boots
  - **Height/depth hardness:** low surface Stone 4 HP, summit Stone 16 HP, deepest Stone 23 HP, Dirt always 1 HP, every one of the ~13,100 generated blocks matched the formula, Heart 60 HP; pickaxe damages 1/2/4/6/9/14 and hit counts for 4, 23 and 60 HP blocks
  - timer pill states (LOBBY/READY, GET READY 0:05, EASY RUN 30:00, countdown ticks, RUN OVER 0:00, HURRY threshold logic), 5s Starting countdown, Easy 1.0x, Hard 1.6x
  - Lobby case circle: step-in opens UI and lid, step-out closes both, affordability check, insufficient-cash rejection, all five reward kinds applied correctly, roll banner, case lid animation, `CaseBurst` FX
  - **Regular low Stone takes exactly 4 Wooden swings** (HP 4 -> 3 -> 2 -> 1 -> broken, HP panel updates), Iron Ore takes its full HP in Wooden swings, target highlight, full-bag hint + server rejection, big bag sale, **Smelter smoke crank-up to 42 + fire flare + client smoke burst + settle back after 2.5s**
  - upgrades: Wooden -> Stone ($100) -> Iron -> Gold; Leather -> Miner's -> Expedition packs; Climber's -> Summit boots; rejected unaffordable upgrade; station hint panels
  - summit claim + no double claim; Mountain Heart find, $1,500 payout, HUD/banner
  - natural timer expiry -> Results overlay with run cash ($4,362 in the test run), percent destroyed, breakdown, auto-sold Heart, `TIME'S UP!`; mining/Forge/Smelter disabled during Results; return to lobby -> fresh mountain generation -> Generation 2
  - Hard run with rolled Lucky Charms + Time Boosts: starter's Time Boosts add +60s each, charms consumed per player, charm + 1.6x payout math, cleared-run hook -> clear bonus +$500 and `MOUNTAIN CLEARED!` results; multi-player return flow
  - persistence of coins, tiers, summits, charms and boosts across rejoin; lobby death/respawn; late join mid-run; DataStore-off fallback
  - mobile MINE button, center-dot aim, **holding MINE for 4 hit-ticks to break 4-HP Stone**, case overlay on touch, responsive 844x390 and 568x320 layouts (timer pill drops below top panels on narrow screens, overlays fit small viewports)
- **Real bugs caught and fixed by this verification:**
  - `upright(0, 0, 0)` returned three values, breaking `cylinder(...)` during world build (v1 fix kept).
  - `ProximityPrompt.MaxDistance` -> `MaxActivationDistance`, `Highlight.OutlineSize` -> `LineThickness`.
  - A missing `local resultsStroke` made the results handler crash when a run ended.
  - Time Boost rewards stored `reward.Amount` (60) as the boost count, which would have added an hour of extra timer per roll; now one Time Boost = one +60s boost.
  - The Starting countdown could begin before all players were prepped/teleported if saves yielded; the countdown now starts after the prep loop.
  - Difficulty prompt text used upper-case names (`EASY Run...`); now `Easy Run (30:00)` etc.
  - Lobby case circle was originally in the straight line from spawn to the Medium pad, popping the UI open while walking to a pad; moved the case circle to the right side.
  - Lobby lantern posts at radius 32.6 were outside the 30-stud plaza (floating 1 stud); moved onto the plaza at radius 28.3.

**Not yet done:** a visual playtest inside real Roblox Studio. Physics, camera feel, pickaxe grip angle, the 22k-part mountain's load time/frame rate on real devices, lighting and UI rendering should get one F5 check before publishing to Roblox.

---

## Status & next steps

**Status:** playable v2 + height/depth hardness update (2026-12-24). Round-based lobby/case/timer/results loop, bigger mountain, Wooden -> Diamond pickaxe line, height/depth block hardness, 4-hit regular Stone and smelting smoke are complete; not yet published to Roblox or visually playtested in Studio.

**Suggested next steps:**
1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5, and test: 4-hit low Stone with the Wooden Pickaxe, harder high/deep stone, lobby case rolls, Easy/Medium/Hard pads, a full run ending on the timer, and the results return flow.
2. Watch performance on the first spawn and when a new mountain grows after Results (about 22,000 parts). If it feels heavy on a phone, lower `GridRadius` from 18 to 16 or `PeakHeight` from 32 to 28 in `Shared.Config`.
3. Publish the place to Roblox and add the live link here.
4. Future ideas: daily case deals, case-opening animation sequence, more non-cash rewards (cosmetic pickaxe skins, trails), cave biome inside the mountain.
