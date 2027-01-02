# Worklog

## 2026-12-24 - First playable build: Mine a Mountain

**Asked:** "how about a 'mine a mountain' roblox game?"

**Decided:** a voxel mining sandbox where the whole mountain is real, breakable geometry. The existing Roblox repos already cover an RPG (`fruit-fight-rpg`), two arena shooters (`prism-rush`, `smash-karts-roblox`), a kart party game (`smashy-karts`), floor-is-lava (`last-tile`), a medieval boss rush (`rust-to-godly`) and a zombie looter (`zombie-wave-defense`). None of them is a mining / gathering sandbox, so this fills a real gap and only needs one strong core mechanic: dig anywhere, get paid, dig deeper.

**Built (v1):**

- One-click Studio place (`MineAMountain.rbxlx`) plus Rojo project and a reproducible `build/build_rbxlx.py`.
- Runtime-built world: grass valley, boundary walls, camp, trail, low-poly pine trees, bushes, rocks, distant snow-capped range and clouds. Nothing is imported.
- Voxel mountain: 25 x 25 column footprint clipped to a circle (441 columns), 22 blocks tall (110 studs), about 4,000 anchored 5-stud blocks. Flat 3 x 3 summit plateau with a dais, flag, glowing beacon, lanterns and a `SUMMIT` billboard.
- Ore generation: depth-, elevation- and centre-weighted weighted rolls for Coal, Iron, Gold, Amethyst and Diamond, plus neighbour-spreading veins (18% chance for stone touching ore to become the same ore), Dirt/Grass topsoil on lower slopes, and one Mountain Heart hidden at the exact centre on layer 11. Every ore block gets ore nuggets/crystal shards placed first on faces that are exposed to air, and a rough test seed produced 4,011 blocks: 528 coal, 398 iron, 166 gold, 70 amethyst, 30 diamond, 2,818 dirt/stone combined (284 dirt, 2,534 stone), 1 Heart, 3,581 nuggets.
- Mining: server-authoritative `MineBlock` remote validates target, tool, character health, reach, cooldown, and backpack space. Pickaxe swing animation via RightGrip C0 tween. Client raycasts from camera through the cursor (desktop) or viewport centre (touch/gamepad), climbs from nuggets to their parent block, checks reach, shows a Highlight outline and a target info panel (name, value, HP bar), and supports hold-to-mine.
- Five pickaxe tiers (Rusty/Iron/Gold/Crystal/Diamond) with custom 5-part pickaxe models (wood handle, grip band, cylinder head + two angled tips) using Motor6D joints.
- Five backpack tiers (30 -> 220 capacity) and four boot tiers (speed 16 -> 29, jump power 66 -> 79).
- Economy loop: blocks fill the backpack; bag full stops mining and shows a hint; walking within 15 studs of the Ore Smelter auto-sells the bag for coins; three camp stations (Pickaxe Forge, Backpack Tent, Boots Stand) sell upgrades through ProximityPrompts. Station hint panel shows next upgrade, price, and whether you can afford it.
- Goals: summit flag pays +$150 once per player per mountain; Mountain Heart pays $1,500 and broadcasts a server banner; clearing the mountain pays +$500 to everyone, respawns players at camp, removes the old mountain, and generates a fresh seeded mountain 6 seconds later with a new Heart and reset summit claims.
- Persistence: DataStore `MineAMountain_v1` saves coins, tiers, summits and lifetime stats, with `pcall` fallback to session-only when DataStore is unavailable. Backpack is intentionally not saved.
- HUD: top-left wallet panel (coins, ore capacity bar, pickaxe, boots), top-right mountain progress panel (percent, blocks left, Heart hidden/found) with a `?` help button, auto-showing How To Play card, toast queue, big centre event banners, target panel, camp station panel, hint pill, mobile centre reticle and circular MINE button, floating world text, debris chips, particle bursts and local sounds.
- Responsive layout: panels resize and bottom panels shift left on touch devices to clear the MINE button; help card turns into a scrollable body on short screens.
- Full docs: README with controls, tables and verification; this worklog.

**Verified:**

- `luau-compile` exit 0 on Shared, server and client.
- `stylua` clean using repo's `stylua.toml`.
- Static check against the Roblox API dump: all `Enum.*`, class names, properties and methods used exist.
- `python build/build_rbxlx.py` reports 133.0 KB and verifies embedded scripts byte-identical; `rojo build` succeeds.
- Offline mock of Roblox ran the real three scripts together: **189 desktop checks** and **28 touch/small-screen checks**, all passing (generation, target highlight, 1/3/25-hit blocks, bag full, auto-sell, upgrades including all tiers affordable after one rich test bag, summit, Heart, clear/rebuild, persistence/rejoin, death/respawn, DataStore-off fallback, 844x390 and 568x320 layouts).

**Bugs caught and fixed during verification:**

- `upright(0, 0, 0)` returned three values, so `cylinder(..., upright(0, 0, 0))` expanded its trailing argument into `extra = 0` and broke `pairs(extra)` during world building. Replaced with a single `UPRIGHT` CFrame constant.
- `ProximityPrompt.MaxDistance` does not exist; corrected to `MaxActivationDistance` (API dump check).
- `Highlight.OutlineSize` does not exist; corrected to `LineThickness` (API dump check).
- First-swing cooldown assumed `os.clock()` was already larger than the cooldown window; now only applies the check if the player has swung before.
- Camp layout overlaps found on review: front spawn lantern posts sat on the Smelter and Forge base slabs; smelter/forge slabs clipped the spawn pad; crates, ore lumps, forge firebox and quench barrel overhung their base slabs; campfire bench touched a trail lantern post. Moved the spawn pad to `(0, 93)`, stations to `(±14, 80)`, tent/boots to `(±24, 92)`, campfire to `(-10.5, 71)`, and tucked props inside their slabs. Auto-sell radius raised to 15 so returning along the centre trail still sells.
- Helpful UX fix found while designing tests: client stops trying to mine and shows an explicit "Backpack full!" hint when the bag reaches capacity, instead of repeatedly dry-swinging.
- Responsive HUD labels were resized to avoid overlapping at narrow widths (238 px wallet / 240 px progress panel).

**Published:**

- https://github.com/go2devink-web/mine-a-mountain (public)
- Place file: `MineAMountain.rbxlx` at the repo root.

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5, and do a visual pass: pickaxe grip/swing angle, mountain lighting/materials, camp composition, HUD sizing at real device resolutions.
2. Playtest the physical climb to the summit and the auto-sell radius; tune jump values or reach if needed.
3. Publish the place to Roblox and record the live URL here.
4. Optional polish: moving clouds, campfire crackle/music, daily challenges, cosmetic trails, extra biome.

## 2026-12-24 (later) - Round-based update v2: Wooden pickaxe, giant mountain, timer, results, Mystery Case lobby

**Asked:** start with a wooden pickaxe then stone; smelting should smoke; make the mountain "really really really really big"; add a timer counting down from 30, 20 or 15 minutes depending on difficulty; when time runs out end the run with a UI showing cash earned and % of the mountain destroyed; add a lobby circle with a crate/case that opens a UI when you step in and lets you roll with cash for Cash, More Cash, A Lot of Cash and two non-cash rewards.

**Decided:**

- Difficulty mapping: **Easy 30:00 (1.0x)**, **Medium 20:00 (1.25x)**, **Hard 15:00 (1.6x)** - less time means harder and pays more per ore. Run timer is shared by everyone on the server; the player who presses the pad is the starter.
- Pickaxe line extended to **Wooden (free) -> Stone ($100) -> Iron ($300) -> Gold ($750) -> Crystal ($1,600) -> Diamond ($3,500)**. Wooden uses Wood material; Stone uses Slate; Iron/Gold Metal; Crystal/Diamond Neon. Damage 1/2/3/4/6/9, cooldown 0.42/0.40/0.36/0.33/0.30/0.27.
- Mountain grown from radius 12 / 22 blocks tall (~4,000 blocks) to **radius 18 / 32 blocks tall**: 37 x 37 footprint clipped to a circle, 185 studs wide, 160 studs tall, about **13,000 blocks** and ~21,700 parts including nuggets. Center moved to `(0, -40)` so the front face stays at `z = 52.5` beside the camp trail. Nuggets per ore block reduced 3 -> 2 (Heart stays 5) to keep the part count reasonable. Heart layer moved from 11 to **17**.
- Lobby built as a separate round plaza at `(0, 190)`, z 158..234, connected only by teleport. Spawn is at `(0, 206)`. Mystery Case circle is at `(17, 194)` with radius 6.5, **off to the right** so walking from spawn to the difficulty pads never opens the case UI by accident. Pads at `(-14, 176)`, `(0, 172)`, `(14, 176)`. Big live status board at `(0, 164)`.
- Mystery Case: roll cost **$150**; outcomes Cash +$200 (40%), More Cash +$500 (27%), A Lot of Cash +$1,500 (13%), **Lucky Charm** (+25% ore cash next run, stacks, consumed on entering a run, 12%), **Time Boost** (+60s on the next run you start, stacks, consumed only when you are the starter, 8%). Stepping into the circle opens the case UI and tweens the gold lid open; stepping out closes both. The UI shows cash, roll button, owned charms/boosts, five reward odds and a result banner; rolling wiggles the UI crate and fires a particle burst.
- Run state machine on the server: `Lobby -> Starting (5s) -> Running -> Results (12s or all returned) -> Lobby`. Fresh mountain generated at server start and after each Results phase. Joining mid-Starting/Running teleports the player into the arena camp and includes them in results; joining in Lobby/Results puts them in the lobby.
- Results: timer hits zero or mountain hits 100% cleared -> mining/upgrades/smelter disabled, remaining backpack auto-sold at difficulty x charm multiplier (including the Heart), clear bonus +$500 if cleared, `RunResults` payload per participant, results overlay showing cash earned, % of mountain destroyed with a bar, and breakdown (blocks mined, auto-sold bag, Lucky Charm bonus, Time Boost added, clear bonus, outcome). Button returns to lobby; 12s auto-return; phase stays Results until every participant returns.
- Smelter smoke: idle smoke rate 2; selling ore (auto-sell or end-of-run auto-sell) boosts chimney smoke to 42, flares the furnace light (brightness 3 -> 6, range 20 -> 26), broadcasts `Smelt`, clients spawn 20 rising smoke puffs, then the smoke settles back after 2.5s.
- Timer pill top-centre: `LOBBY / READY`, `GET READY / 0:05`, `EASY RUN / 30:00` (with bonus chips), `HURRY!` + red under 60 seconds, `RUN OVER / 0:00`. On viewports under 760 px wide it drops below the top panels and toasts move down.

**Built/changed:**

- `Shared.luau`: new Config values (GridRadius 18, PeakHeight 32, CenterZ -40, HeartLayer 17, StartCountdown 5, ResultsDuration 12); `Shared.Lobby`; `Shared.Difficulties` + `DifficultyOrder`; `Shared.Case` rewards; 6 pickaxes starting Wooden/Stone; nuggets 2; Summit location `(0, 163, -40)`.
- `Main.server.luau`: new remotes `CaseRoll`, `CaseOpen`, `CaseClose`, `CaseResult`, `RunResults`, `ResultsClose`, `ReturnToLobby`; run-state variables and helpers (`formatTime`, `updatePhaseAttributes`, teleport helpers, case lid helpers, `triggerSmelt`, `updateLobbyBoard`, `orePayout`, `pickCaseReward`, `preparePlayerForRun`, `clearRunFields`); `startRun`/`beginRunning`/`endRun`/`finishResults` replacing the old auto-rebuild; `CaseRollEvent` + `ReturnToLobbyEvent` handlers; `buildLobby` (plaza, gold rim, purple case circle, gold-lidded case with trims/lock/glow, three difficulty pads + prompts + billboards, live board, spawn pad + only SpawnLocation, lanterns, corner trees, invisible walls); smelter `smelterFx` smoke boost; widened arena boundary walls (x ±102, z -160..118) for the bigger mountain; removed arena SpawnLocation; lobby teleport logic in `onCharacterAdded`/`onPlayerAdded`; new 0.2s heartbeat driving phases, timer, smoke reset, auto-sell, summit, case-circle detection and board updates; save schema adds `charms` and `timeBoosts`.
- `Client.client.luau`: new remotes; `BANNER_STYLES` for start/timeup/cleared; `formatTime`/`colorToHex`; timer pill; `Smelt` smoke burst + `CaseBurst` FX; Results overlay (title, subtitle, cash card, percent card with bar, breakdown, collect button); Mystery Case overlay (UI crate, roll button, result banner, charm/boost counts, reward odds list, close button); event handlers for case open/close/result, results, results close; live timer/case refresh; phase-aware main loop (mining only while Running, lobby/starting/results hints); updated help card and footnote; responsive layout for timer pill, toasts, results card and case card; overlays auto-close help modal.
- `README.md` rewritten for v2; `build/build_rbxlx.py` unchanged (repacked place).

**Verified:**

- `luau-compile` exit 0 for Shared, server, client; `stylua --check` clean; API dump check clean (enums/classes/properties/methods valid).
- `python build/build_rbxlx.py` verifies embedded scripts byte-identical; `rojo build` succeeds.
- Offline mock playthrough (real three scripts): **352 desktop checks** and **46 mobile/small-screen checks** passing (398 total). Covered giant mountain stats, lobby guards, Wooden Pickaxe, case circle/lid open-close, affordability + all five case rewards, Easy 30:00 run, target/mining, timer countdown, smelter smoke boost + reset, full bag + big sale, Wooden -> Stone -> Iron -> Gold upgrades, backpack/boots upgrades, summit, Heart, natural timer expiry -> results UI -> return -> fresh mountain, Hard run with rolled charms/time boosts + payout math + HURRY state + cleared hook + clear bonus + multi-player return, persistence/rejoin, death/respawn, mid-run join, DataStore-off fallback, mobile MINE/touch mining/case overlay, and 844x390 + 568x320 layouts.

**Bugs caught and fixed during this update:**

- Missing `local resultsStroke` in the Results overlay made the client crash as soon as a run ended (caught by the mock on natural timer expiry).
- Time Boost rewards added `reward.Amount` (60) to `TimeBoosts` instead of 1; would have added 60x60s = an hour of extra timer per boost. Fixed to +1 per Time Boost.
- Starting countdown could begin before all players finished saving/teleporting if DataStore yielded; `startEndsAt` is now set after the prep loop and the timer loop waits for it.
- Difficulty prompt text used `EASY Run (30:00)`; now `Easy Run (30:00)`.
- Lobby case circle originally sat directly between spawn and the Medium pad, popping the case UI open while walking to a pad; moved to `(17, 194)` off the path.
- Lobby lantern posts at `(±24, 168/212)` were outside the 30-stud plaza (floating); moved to `(±20, 170/210)` on the plaza.

**Published:**

- https://github.com/go2devink-web/mine-a-mountain (public) - v2 pushed to `main`.

**Next:**

1. Open `MineAMountain.rbxlx` in Studio, F5: test lobby case, all three pads, a timer run, Results return, and the 22k-part mountain load/frame rate on desktop + phone.
2. Tune balance: first Stone Pickaxe ($100) + bag ($100) + boots ($120) vs early sale income; case odds; difficulty multipliers.
3. Publish the place to Roblox and record the live URL here.
4. Optional: case-opening multi-roll sequence, cosmetic pickaxe skins, more non-cash rewards, cave biome.

## 2026-12-24 (later still) - Height/depth hardness + 4-hit Wooden Stone + retuned pickaxe damage

**Asked:** make stone harder the higher or lower you go; regular Stone should take 4 hits from a Wooden Pickaxe and fewer and fewer hits from better pickaxes; for now it's only pickaxes.

**Decided:**

- Unified hardness formula in `Shared.blockHardness(blockKey, elevation, depth)`:
  `HP = base HP + floor(elevation * HeightHardnessBonus + depth * DepthHardnessBonus + 0.5)`, with `HeightHardnessBonus = 12` and `DepthHardnessBonus = 0.6` in `Shared.Config`.
  - `elevation = layer / (PeakHeight - 1)`: 0 at layer 0, 1 at layer 31 (summit) -> up to +12 HP for going higher.
  - `depth = column height - 1 - layer`: blocks below that column's surface -> up to +19 HP at the bottom of the 32-block columns for going deeper/lower.
  - Dirt has `Scales = false` and stays 1 HP everywhere.
- Base HP: Dirt 1, Stone 4, Coal 5, Iron 6, Gold 8, Amethyst 11, Diamond 15, Heart 45 (+15 at layer 17 / depth 14 = 60 HP). Regular low-surface Stone = 4 HP = 4 Wooden hits exactly. Generated Stone ranges 4..23 HP (avg ~12.6).
- Pickaxe damage retuned so better pickaxes visibly cut hits: Wooden 1, Stone 2, Iron 4, Gold 6, Crystal 9, Diamond 14 (cooldowns unchanged 0.42/0.40/0.36/0.33/0.30/0.27). Hit counts:
  - 4-HP low Stone: 4 / 2 / 1 / 1 / 1 / 1.
  - 10-HP mid Stone: 10 / 5 / 3 / 2 / 2 / 1.
  - 16-HP summit Stone: 16 / 8 / 4 / 3 / 2 / 2.
  - 23-HP deepest Stone: 23 / 12 / 6 / 4 / 3 / 2.
  - 60-HP Heart: 60 / 30 / 15 / 10 / 7 / 5.
- Pickaxe Damage is the only block-breaking modifier for now; difficulty multiplies cash only, Lucky Charm multiplies ore cash only, Time Boost adds seconds only.

**Built/changed:**

- `Shared.luau`: new Config fields `HeightHardnessBonus = 12`, `DepthHardnessBonus = 0.6`; block `Hardness` values updated (Dirt 1 non-scaling, Stone 4, Coal 5, Iron 6, Gold 8, Amethyst 11, Diamond 15, Heart 45); new `Shared.hardnessBonus(elevation, depth)` and `Shared.blockHardness(blockKey, elevation, depth)`; Pickaxes Damage 1/2/4/6/9/14.
- `Main.server.luau`: `generateMountain` sets each block's `Hp`/`MaxHp`/`blockInfo` via `Shared.blockHardness(ore, k / (Peak - 1), h - 1 - k)` instead of a flat `def.Hardness`.
- `Client.client.luau`: help card UPGRADE row now says Wooden 4 hits on low Stone, better pickaxes hit harder, higher/deeper stone is tougher.
- `README.md`: new hardness formula section, examples table, base HP table and pickaxe hit-count matrix; pickaxe table updated; verification counts/bullets updated.
- `MineAMountain.rbxlx` rebuilt.

**Verified:**

- `luau-compile` exit 0 for all three scripts; `stylua --check` clean; Roblox API dump check clean; `python build/build_rbxlx.py` verified embedded sources; `rojo build` succeeds.
- Offline mock: **373 desktop checks** + **51 mobile checks** = **424 total**, all passing. New coverage: formula unit checks; every generated block's HP matched the formula over the whole ~13k-block mountain; softest Stone 4 HP, hardest Stone 23 HP, Dirt 1 HP, Heart 60 HP; pickaxe damage sequence and hit counts for 4/23/60 HP; client hold-to-mine takes exactly 4 Wooden swings (HP panel updates 4 -> 3 -> 2 -> 1 -> broken); Iron Ore takes exactly its HP in Wooden swings; mobile hold MINE takes 4 touch ticks for 4-HP Stone. Existing lobby/case/run/results/upgrade/persistence checks still pass.

**Published:**

- https://github.com/go2devink-web/mine-a-mountain (public) - hardness + damage update pushed to `main`.

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, F5, and feel the pacing: 4-hit low Stone, 10-hit mid Stone and 23-hit deep Stone with the Wooden Pickaxe; check that upgrading to Stone (2 hits on low Stone) and Iron (1 hit) feels rewarding.
2. Watch the first few minutes: Wooden Pickaxe on mid/deep Stone averages ~12 HP, so players should mine the soft low foot surface first and upgrade before chasing high/deep ore. Tune `HeightHardnessBonus` / `DepthHardnessBonus` or pickaxe damage if it feels too slow or too fast.
3. Publish the place to Roblox and add the live link.

## 2026-12-24 (v3) - Lobby Cash vs mountain Coins + permanent Pickaxe Workshop grades + temporary Forge tiers

**Asked:** "money doesn't really have a purpose so could you add a menu where you can upgrade each level of pickaxe where you can choose which level of the pickaxe to upgrade... first it's a regular like wooden, stone, etc... then after the first upgrade for a certain pickaxe like if you pick stone you get a stone reinforced pickaxe, and wooden reinforced pickaxe for wooden pickaxe, and the final upgrade is military grade pickaxes." Then clarified: "also for cash in the lobby not coins in the mountain" and "for the reinforcement is in the lobby the pickaxe temporary upgrades should be in the mountain."

**Decided (final design after clarification):**

- **Two currencies:**
  - **Cash** = persistent lobby money (`leaderstats.Cash`, saved as `cash`). Used for Mystery Case rolls and the permanent Pickaxe Workshop grades. Top-left HUD shows `CASH`.
  - **Coins** = per-run mountain money (`leaderstats.Coins`, saved as `RunCoins` only in memory). Earned by selling ore at the Smelter, the end-of-run backpack auto-sell, and the summit (+150 Coins). Spent at the mountain Forge (temporary pickaxe tiers), Backpack Tent and Boots Stand. Top-left HUD shows `COINS` while Running.
  - At Results, unspent Coins are banked 1:1 as Cash; the +$500 clear bonus is flat Cash; leftover bag is auto-sold into Coins first. Leaving mid-run also banks unspent Coins. Results headline shows banked Coins + clear bonus, and the breakdown lists Coins earned, Coins spent on mountain upgrades, auto-sold bag, Coins banked as Cash, clear bonus, charm/time bonuses.
- **Pickaxe Workshop (lobby, Cash, permanent):** menu opened by the new top-right **PICKAXES** HUD button or the new lobby Workshop anvil prompt at `(-17, 1, 194)` (mirrored left of the case circle). Lists all six tiers (Wooden, Stone, Iron, Gold, Crystal, Diamond) with their own permanent grade: Regular -> Reinforced -> Military Grade. You choose which tier to upgrade; costs are paid in Cash; allowed only when physically in the lobby (phase Lobby, or Results once returned). No unlocking/equipping here - every run still starts on the Wooden tier, and your permanent grade for each tier applies automatically whenever you reach that tier in a run. Wooden's grade always applies from spawn, which gives every tier's grade a purpose.
  - Grade multipliers: Reinforced = damage x1.5 (rounded), cooldown x0.9; Military Grade = damage x2.5 (rounded), cooldown x0.78.
  - Stats: Wooden 1/0.42 -> R 2/0.38 ($60) -> M 3/0.33 ($180); Stone 2/0.40 -> R 3/0.36 ($150) -> M 5/0.31 ($400); Iron 4/0.36 -> R 6/0.32 ($450) -> M 10/0.28 ($1,100); Gold 6/0.33 -> R 9/0.30 ($1,100) -> M 15/0.26 ($2,500); Crystal 9/0.30 -> R 14/0.27 ($2,400) -> M 23/0.23 ($5,500); Diamond 14/0.27 -> R 21/0.24 ($5,000) -> M 35/0.21 ($11,000). Full table = $29,840 Cash.
  - Names: regular names unchanged (`Wooden Pickaxe`); first upgrade `Wooden Reinforced Pickaxe` / `Stone Reinforced Pickaxe` / etc.; final `Military Grade Wooden Pickaxe` / `Military Grade Stone Pickaxe` / etc.
  - Models: Reinforced brightens the head and adds a steel `ReinforceCollar`; Military Grade uses a Metal handle, tinted Metal head, olive `MilitaryBrace`, top-mounted `MilitarySight` + Neon lens, and a gold `RankStripe`.
  - Workshop UI shows each tier's current name/grade, damage, swing speed, hits needed on a 4-HP Stone, next-grade preview, and a Reinforce / Military Grade action button (gold when affordable, muted when not, disabled when maxed). HUD `PickaxesButton` refuses to open outside the lobby with a toast; the lobby workshop prompt fires `OpenPickaxeMenu`.
- **Pickaxe Forge (mountain, Coins, temporary):** restored as an active camp station at `(-14, 0, 80)` with prompt `Upgrade Tier (Coins)`. Upgrades regular tiers in order with Coins: Stone 100 -> Iron 300 -> Gold 750 -> Crystal 1,600 -> Diamond 3,500. Resets to Wooden at the end of every run (finishResults swaps the tool back to Wooden with its permanent grade and sets PickTier = 1). The temporary tier automatically uses that tier's permanent grade (e.g. buying Stone in a run when Stone grade is Military gives the Military Grade Stone Pickaxe: 5 damage, 0.31s).
- **Backpack Tent and Boots Stand:** still permanent camp upgrades, now paid in mountain Coins; messages/toasts/station hints say Coins. Costs unchanged (Leather 100, Miner's 250, Expedition 550, Titan 1,200; Climber's 120, Summit 300, Skyrunner 650).
- **Mystery Case:** all rolls and Cash rewards use lobby Cash; text now says `$150 Cash`; charm text says +25% Coins from ore next run; Cash result text says Cash added to lobby wallet.
- **Other wording:** Difficulty multipliers now described as Coins multipliers (1.0x/1.25x/1.6x Coins from ore); pile billboards show "1.0x/1.25x/1.6x Coins from ore"; Smelter sale toast/floating text says Coins; Results says "x Coins" and "CASH EARNED THIS RUN" is banked Cash; leaderboard now has Cash and Coins IntValues.
- **Schema migration:** old v2 saves' `coins` field is loaded as lobby `cash`; permanent grades default Regular when missing; old single `pickTier` is ignored (regular tiers are temporary now). New saves store `cash` and `pickGrades` (6 values); `RunCoins`, `PickTier`, bags are runtime only.

**Built/changed:**

- `Shared.luau`: Pickaxes entries now carry `ReinforceCost`/`MilitaryCost` (Cash) plus base stats; `Pickaxes.Cost` is the Forge temporary tier cost in Coins. New `Shared.PickaxeGrades` (3 grades with multipliers), `Shared.pickaxeStats`, `Shared.pickaxeName`, `Shared.pickaxeUpgradeCost`, `Shared.pickaxeVisual`. `Shared.Lobby.Workshop = (-17, 1, 194)`. Difficulty Blurbs and Charm blurb updated to Coins wording.
- `Main.server.luau`: new remotes `PickaxeAction` and `OpenPickaxeMenu`. Profile now has `Cash`, `RunCoins`, `PickTier` (temporary), `PickGrades` (6 permanent grades); removed PickMaxTier/old Coins wallet. `updateStats` updates leaderstats Cash + Coins + attributes PickTier/PickGrade/TierNGrade/RunCoins. `makePickaxe(tier, grade)` builds graded models + extra grade parts. `givePickaxe` passes grade. `onMine` uses `Shared.pickaxeStats(tier, grade)`. New `handlePickaxeAction` (Workshop, Cash only, playerInLobby check); restored/rewritten `tryUpgradePickaxe` (Forge temporary tiers with RunCoins); `sellOre` pays RunCoins + tracks gross RunCash; `tryUpgradeBackpack/Boots` spend RunCoins; `claimSummit` pays 150 Coins; `endRun` auto-sells, banks unspent Coins as Cash, adds flat clear bonus Cash, sends CoinsEarned/CoinsSpent/CoinsBanked/Cash in RunResults; `finishResults` resets temp tier/tool and gives Wooden graded tool; `preparePlayerForRun` resets PickTier=1 + RunCoins=0; `clearRunFields` resets both; `onPlayerRemoving` banks unspent RunCoins; `onPlayerAdded` creates Cash + Coins leaderstats. `buildLobby` now builds Pickaxe Workshop (gold ring, anvil foot/waist/top/horn, warm light, rack with two pickaxes, sign "PICKAXE WORKSHOP - Permanent grades with Cash - Reinforced, then Military Grade", prompt "Pickaxe Workshop / Open Pickaxe Menu"). Arena Forge prompt restored with sign "Temporary tiers with Coins - resets after each run" and "Upgrade Tier (Coins)". Workshop prompt handler fires OpenPickaxeMenu to lobby players; PickaxeAction handler calls handlePickaxeAction.
- `Client.client.luau`: new remotes; wallet now has `WalletKind` label (CASH/COINS, gold/green) + value; `getWallet` reads leaderstats Cash, Coins, Ore; `refreshTopHud` switches display by phase, uses graded pickaxe names. New `PICKAXES` HUD button and full Pickaxe Workshop overlay (`PickaxeOverlay`, title, Cash, 6 rows with Name/Badge/Stats/Preview/Action, list, footer; scroll + responsive sizing; `refreshPickaxeMenu` with cache + affordability colors + disabled maxed buttons). Workshop opens from HUD button or server OpenPickaxeMenu; blocked outside lobby with toast. Help card/footnote rewritten for Cash/Coins/Workshop/Forge. Case UI/logic switched to Cash wording/math; CaseOpen hides Workshop and vice versa. `describeStation` rewritten for Coins: Forge temporary tier/grade display + next tier cost/shortfall, Backpacks/Boots costs in Coins, Smelter "+X Coins". Station cost label widened + TextScaled. Sell FX floating text shows "+X Coins". Results handler uses banked Cash + covers CoinsEarned/Spent/Banked/ClearBonus; hides Workshop overlay; results subtitle "x Coins". Main loop refreshes workshop while open, auto-closes it outside Lobby/Results, uses graded cooldown via `Shared.pickaxeStats`; lobby hint mentions Mystery Case & Pickaxe Workshop.
- README rewritten for v3; place rebuilt.

**Verified:**

- `luau-compile` exit 0 for Shared, server and client; `stylua --check` clean; API dump check clean; `python build/build_rbxlx.py` verifies embedded sources; `rojo build` succeeds.
- Offline mock: **413 desktop checks** + **61 mobile checks** = **474 total**, all passing. New coverage: 18 tier/grade stat+name combos and grade cost table; lobby Cash/Coins labels; PICKAXES button/Workshop rows/affordability/maxed states; Wooden Reinforced ($60) -> Military ($180) with model part checks; Stone Reinforced ($150) -> Military ($400); Iron Reinforced ($450); Gold unaffordable rejection; workshop locked during run/Results; temporary Forge Stone ($100 Coins) -> Iron ($300) -> Gold ($750) stopping at Crystal; Backpack/Boots bought with Coins and rejections; 30-block bag sale into Coins; auto-sell + smelting smoke; timer expiry banking Coins as Cash with exact results breakdown; Hard run with rolled charms/time boost where Military Grade Wooden & Stone apply to temporary tiers; HURRY; clear bonus Cash; Results/return; persistence of Cash + all grades (no old wallet saved); late-join run; DataStore fallback; Smith buying all 12 grade upgrades for $29,840 Cash leaving $10,160; mobile Workshop overlay, COINS wallet and 4-tick touch Stone mining; 844x390 + 568x320 layouts.

**Published:**

- https://github.com/go2devink-web/mine-a-mountain (public) - v3 push to `main`.

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, F5: test the full loop Wooden -> sell for Coins -> Forge temporary Stone -> Results banking -> lobby Workshop Wooden/Stone Reinforced & Military -> next run shows the grades.
2. Feel the economy: $60/$180 Wooden and $150/$400 Stone grades should be reachable after a couple of runs; later tiers ($5,000/$11,000 Diamond) are long-term goals. Tune `ReinforceCost`, `MilitaryCost`, camp costs, or case odds in `Shared.luau`.
3. Check the workshop overlay rows, extra pickaxe parts and the Cash/Coins wallet labels in real UI; watch the 22k-part mountain load/frame rate.
4. Publish the place to Roblox and record the live link.

## 2026-12-24 (v4) - Endgame Excavator + Drill power tools (lobby Cash, hotbar)

**Asked:** "add a escavauers and drills to buy and use and they should be better than the best pickaxe"

**Decided:**

- Added two permanent endgame **Power Tools** bought with lobby **Cash** in the existing Pickaxe Workshop (same menu, new cards below the six pickaxe rows). They sit in the hotbar next to the Pickaxe and are saved forever once bought.
- The best pickaxe is Military Grade Diamond (35 damage, 0.21s swing). Both power tools beat it on damage and speed:
  - **Excavator** - **$20,000 Cash**, **55 damage**, **0.18s swing**. Breaks a **3x3 patch on the target's height layer** in one swing (up to 9 blocks; skips a block that would overflow the backpack).
  - **Drill** - **$25,000 Cash**, **90 damage**, **0.10s swing**. Single-target; one-shots any normal block and the 60-HP Mountain Heart.
- Power Tools are independent of pickaxe tiers/grades: the Forge still only upgrades the Pickaxe's temporary tier, and resetting the pickaxe to Wooden at Results leaves Excavator/Drill untouched. `$45,000 Cash` buys both.
- Workshop cards show name, `ENDGAME`/`OWNED` badge, stats, a "Beats Military Grade Diamond (35 dmg, 0.21s)" preview, and `BUY - $20,000 CASH` / `BUY - $25,000 CASH` (gold when affordable, muted when short, disabled as `OWNED - IN YOUR HOTBAR` once owned). Unaffordable clicks tell the player how much Cash they are short and take nothing.
- Buying a Power Tool deducts Cash, saves, adds the Tool to the hotbar and equips it immediately (Pickaxe moves to the Backpack). The Pickaxe is always in the Roblox hotbar; owned Excavator and Drill appear alongside it and are switched from the hotbar. Only one tool is held at a time; the HUD tool label follows whichever tool is equipped.
- Models (all built in code, no assets):
  - Excavator - dark metal handle, yellow grip, amber metal motor, dark cab + neon cyan glass, forward steel arm, wide orange metal bucket with grey hazard lip, neon yellow stripe.
  - Drill - dark metal handle with cyan band, yellow metal motor, dark back cap, metal chuck, long neon cyan bit + bright tip, cyan side stripes, top headlight part with a cyan PointLight.
- Both use the existing pickaxe swing animation (first equipped tool with a `ToolKind` attribute), with swing duration taken from the tool's cooldown.

**Built/changed:**

- `Shared.luau`: added `Shared.PowerTools` (`Excavator`, `Drill`: Key, Name, Cost, Damage, Cooldown, AreaRadius, Color, Accent, StatsLine, Blurb) and `Shared.PowerToolOrder = { "Excavator", "Drill" }`.
- `Main.server.luau`:
  - Profile now has persistent `OwnsExcavator` / `OwnsDrill`; loaded from `ownsExcavator` / `ownsDrill`, saved back, and exposed as player attributes `OwnsExcavator` / `OwnsDrill` via `updateStats`.
  - `makePickaxe` now tags tools with attributes `ToolKind="Pickaxe"`, `DisplayName`, `SwingCooldown`, `ToolDamage`, `ToolTier`, `ToolGrade`.
  - New `makePowerTool(key)` builder, `firstEquippedTool(character)`, `destroyAllTools`, `giveAllTools` (pickaxe equipped + owned power tools in Backpack), and `addPowerTool` (adds + equips a newly bought tool).
  - `swingPickaxe` now finds the currently held tool via `firstEquippedTool` (works for Pickaxe/Excavator/Drill) instead of requiring a child named `Pickaxe`.
  - `handlePickaxeAction` gained the `buy_tool` action (lobby-only, Cash-only, checks unknown keys / already owned / insufficient Cash, deducts Cash, sets flag, saves, adds + equips the tool, sends an upgrade toast + Workshop FX). Existing tier grade upgrade action unchanged.
  - World state: `blockInfo` now also stores `Ix`, `Iz`, `K`; new `blockGrid["ix:iz:k"] = BasePart` is filled during mountain generation and cleared in `breakBlock` / regeneration, enabling 3x3 neighbour lookup.
  - `onMine` validates the equipped tool kind: Pickaxe uses graded stats, Excavator/Drill check ownership and use `Shared.PowerTools`. Excavator applies its damage to the centre + 8 same-layer neighbours (9 total) in one swing, skipping any block whose break would exceed backpack capacity; Drill stays single-target. Shared swing cooldown and range validation unchanged.
  - Character spawn uses `giveAllTools` so rejoin/respawn restores the equipped Pickaxe plus all owned power tools in the Backpack. Workshop sign now says "Permanent grades + Excavator & Drill with Cash".
- `Client.client.luau`:
  - Added Power Tool cards inside the Workshop scroller (`PowerToolRowExcavator`, `PowerToolRowDrill`) with Name/Badge/Stats/Preview/Action children, click handlers firing `PickaxeActionEvent:FireServer("buy_tool", key)`, and `refreshPickaxeMenu` styling for affordable, unaffordable and owned states. Workshop subtitle/footer mention Power Tools.
  - `getEquippedTool(character)` helper; `refreshTopHud` now shows the equipped tool's `DisplayName` (falling back to graded pickaxe name) so the HUD flips between Wooden Pickaxe, Excavator, Drill, etc.
  - Main loop uses the generic equipped tool (`hasTool`) for targeting/hold-to-mine and reads its `SwingCooldown` attribute, so the Excavator fires at 0.18s and Drill at 0.10s.
  - Help card `UPGRADE` row + footnote mention Power Tools (Excavator 3x3, Drill one-shots Heart, switch from hotbar); equip hint mentions "Pickaxe or a power tool".
- Tests (in `%TEMP%\opencode\mam-test`, not in repo): mocked Roblox `Humanoid:EquipTool` now moves any previously held Tool back to the Backpack like Roblox does; `build_test.py` adds a test-only `MAM_TEST_ADD_CASH` hook alongside `MAM_TEST_END`; desktop harness gained a full Power Tools section (UI cards, unaffordable click, buying both through the UI, models, hotbar/HUD, Drill Heart one-shot + 0.10s swing timing, Excavator 3x3 9-block swing, Workshop lock in mountain, Results banking, pickaxe reset leaving tools intact, saved flags, rejoin/respawn hotbar restore, late joiner gets none, Smith insufficient-Cash rejection + ignored bad key); mobile harness checks the help card mention and Excavator/Drill cards + prices. README + WORKLOG updated.

**Verified:**

- `luau-compile` exit 0 for Shared, server and client; `stylua --check` clean; API dump check clean; `python build/build_rbxlx.py` verifies embedded scripts byte-identical; `rojo build` succeeds.
- Offline mock: **496 desktop checks** + **65 mobile checks** = **561 total**, all passing. Both suites green after final formatting.

**Published:**

- https://github.com/go2devink-web/mine-a-mountain (public) - v4 push to `main`.

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5. Give yourself Cash over a few runs (or temporarily lower `PowerTools.Excavator.Cost` / `PowerTools.Drill.Cost` in `Shared.luau`), buy the Excavator and Drill in the lobby Workshop, and check hotbar switching, the tool models/grips, the HUD label, Excavator 3x3 digging on a mountain wall, and the Drill one-shotting the Heart.
2. Feel the prices ($20,000 / $25,000 Cash) against real run income and tune `PowerTools` in `Shared.luau` if needed.
3. Check the Workshop overlay spacing/scroll with the two extra cards on desktop and phone, and the 22,000-part mountain load/frame rate.
4. Publish the place to Roblox and record the live link.

## 2026-12-24 (v5) - Visual pass: lighting, valley, detailed camp/lobby, tool models, FX and HUD polish

- `Main.server.luau` world:
  - Lighting/atmosphere rebuilt: warm low sun, soft shadow settings, atmosphere haze, richer sky gradient, stars, drifting glowing clouds, far mountain silhouettes.
  - Scenery: valley floor, stream, boulders, grass tufts, pine/blossom trees, rock clusters, surrounding hills (outside the arena/lobby walkable space so walls stay invisible).
  - Mountain: snow caps on upper layers, rock banding by altitude, darker damp dirt at the surface, cosmetic-only variation with a separate RNG (`visRng = Random.new(seed + 9173)`) so ore odds are untouched.
  - Camp/forge/smelter/backpack tent/boots stand/campfire/lantern trail/lobby rebuilt with extra detail; new `beamBetween` helper for beams/ropes/poles.
- Tools: pickaxe and power tool models detailed (pommel, grip wraps, socket, cap, rounded tips, swing trails; Excavator hazard stripes/exhaust/teeth/bucket trail; Drill side handle/battery/vents/bit trail).
- `Client.client.luau`:
  - HUD polish helpers: `addPanelGradient`, `addPressFeedback`, `tweenBar`, `pulseScale`; gradient backgrounds and accents on panels/cards, animated bars, coin pop, toast/banner intro scale, vignette bands.
  - FX upgrades: `flash`, `shockwave`, `dustPuff`; extra bursts/flash/shockwave on rare ore, Heart, summit, upgrades and sales; pop-in floating text; pulsing target highlight.
  - HUD layout fixes: help rows auto-size (`AutomaticSize` + `UIPadding`), bigger Help card (620x560), Results body leaves room for the button, Workshop footer wraps above a rule (640x600), touch reticle is a ring with center dot.
- Offline preview tooling (test workspace, not committed): `dump_hud.luau` + `render_hud.py` render 10 HUD states (help, lobby, workshop, case, results, mining, phone variants) from the real scripts through the mock harness.
- Docs: README v5 visual section, regenerated `MineAMountain.rbxlx` (284 KB) and verified with `rojo build`.

**Verified:** `stylua --check` clean, `luau-compile` exit 0 for all scripts, API dump check clean, place rebuild verified; offline mock **496 desktop + 65 mobile = 561 checks** passing. Real Roblox Studio look/feel still unverified (not opened).

**Published:** https://github.com/go2devink-web/mine-a-mountain (v5 push to `main`).

**Next:** retention update (tuned for roughly 30-60 minutes of progression, not hours): Miner Pass track, daily streak rewards, daily contracts and a little more visual celebration.

## 2026-12-24 (v6) - Retention update: Miner Pass, daily streak, daily contracts + celebration polish

**Asked:** finish the retention update (Miner Pass, daily rewards, daily contracts, extra polish) tuned so the main progression lasts 30-60 minutes and maxing everything spans a couple of days, then ship it in the one-click place.

**Built (v6):**

- `Shared.luau`: new tables and helpers:
  - `Pass` (24 tiers, per-tier XP `30 + 6*(t-1)`, cumulative gates up to 2,376 XP), `passTierXp`, `passXpForTier`, `passTierForXp`; `PassRewards` (24 rows: `$98` Tier 1, `$265 + 1 Boost` Tier 3, `$650 + 1 Charm + 1 Boost` Tier 6, `$2,500 + 3 Charms + 3 Boosts` Tier 24; track total `$11,236 + 6 Charms + 10 Boosts`); `passRewardText`.
  - `Daily` 7-day cycle (Day 1 `$250 + 20 XP` ... Day 4 `$900 + 1 Charm + 35 XP` ... Day 7 `$3,000 + 3 Charms + 3 Boosts + 70 XP`; 7-day total `$8,200 + 6 Charms + 6 Boosts + 270 XP`), `utcDay`, `dailyCycleDay`, `dailyReward`.
  - `Contracts` pool of 8 (mine 80 blocks, 12 Gold, 3 Diamond, earn 800 Coins, reach summit, break Heart, finish 2 runs, 3 Smelter sales) with `dailyContracts(day)` deterministically picking 3 per UTC day.
- `Main.server.luau`:
  - Saved profile fields `passXp`, `passClaimed[1..24]`, `dailyClaimedDay`, `dailyStreak`, `questDay`, `questProgress`, `questClaimed` with sanitising/clamping; old saves load cleanly, fresh profiles still start at `$0`.
  - Remotes `ProgressionAction` (client -> server: `sync`, `claim_daily`, `claim_pass`, `claim_pass_all`, `claim_quest`) and `Progression` (server -> client snapshot with `Today, PassXp, PassTier, PassClaimed, PassClaimable, Contracts, QuestClaimable, DailyReady, DailyClaimedToday, DailyStreak, DailyPreviewStreak, DailyPreviewDay, JustClaimedDaily, Cash, Charms, TimeBoosts`); player attributes `PassXp, PassTier, PassClaimable, PassXpNext, DailyReady, DailyStreak, QuestClaimable`.
  - Hooks: +2 Pass XP per block (+60 Heart bonus), +40 per finished run, +35 summit; block/heart/gold/diamond digs, finished runs, earned Coins and Smelter sales (including Results auto-sell) advance contracts; every claim saves; daily reset at UTC rollover; unknown actions/ids ignored; claim notifications and `Celebrate` FX (`DAILY DAY N!`, `TIER N CLAIMED!`, `1 REWARD CLAIMED!` / `N REWARDS CLAIMED!`, `CONTRACT DONE!`).
- `Client.client.luau`:
  - Top-right `MINER PASS` button + `Pass Mini` bar under the wallet (tier, XP progress, animated fill, badge priority daily -> claims -> contracts -> keep digging).
  - Scrollable Miner Pass overlay (header tier + XP-to-next, 7 daily tiles with TODAY/CLAIMED/day markers and bonus labels, streak + claim button, 3 contract rows with progress/reward/CLAIM, 24 pass rows with XP gates, reward text, LOCKED/CLAIM/CLAIMED buttons and accent colours, fixed CLAIM ALL footer, X close).
  - Tier-up celebration: confetti, banner (`MINER PASS` / `Tier N unlocked - open your Miner Pass to claim the reward!`) or toast, card pulse; `Celebrate` FX; overlay mutually exclusive with Help/Case/Workshop/Results.
  - Responsive layout: top buttons in a row, mini bar width tracks the wallet on wide screens and shrinks on narrow ones so it clears the timer pill; overlay card clamps to viewport.
- Tests (temp workspace only, not committed): desktop harness 496 -> **735 checks** (retention tables, server claims/rollover/save-rejoin, desktop overlay UI and coordination), mobile harness 65 -> **79 checks** (overlay at 844x390 and 568x320, mini bar sizing/non-overlap).
- Docs + place: README v6 section, regenerated `MineAMountain.rbxlx` (340 KB) and verified with `rojo build`.

**Verified:** `stylua --check` clean, `luau-compile` exit 0 for all three scripts, API dump check clean, `build_rbxlx.py` verified embedded scripts, `rojo build` exit 0; offline mock **735 desktop + 79 mobile = 814 checks** passing. Real Roblox Studio look/feel still unverified (not opened).

**Published:** https://github.com/go2devink-web/mine-a-mountain (v6 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5: claim the Day 1 reward in the Miner Pass overlay, dig until 30 XP for the Tier 1 banner + confetti, claim Tier 1, then CLAIM ALL once two rewards are ready.
2. Check the overlay on desktop and a phone-sized viewport: scrolling 24 tier rows, CLAIM ALL footer staying put, text sizing, and how the Pass Mini bar reads over the new lighting.
3. Time a real play session to confirm the 30-60 minute main progression and a couple-of-days max-out; tune `PassRewards`, `Daily`, `Contracts` or the XP grants in `Shared.luau` / `Main.server.luau` if needed.
4. Publish the place to Roblox and record the live link.


## 2026-12-25 (v7) - Drivable camp Excavator: sit in, drive, and dig tunnels with the bucket

**Asked:** "also make sure you can drive the exavator" - so the Excavator is now something you can actually sit in and drive, not only a hotbar tool.

**Built (v7):**

- `Shared.luau`: new `Shared.Excavator` table - parking bay `(40, 0, 88)`, yaw 0 (faces the mountain), forward 17 studs/s, reverse 11 studs/s, turn 70 deg/s, dig cooldown 0.18s, damage 55, up to 9 blocks per bite, bucket bite box, body footprint, exit offsets, arena limits (`x` -94..94, `z` -150..110).
- `Main.server.luau`:
  - `buildExcavator(camp)` builds the EXCAVATOR BAY (slate slab, gold guide lines, signpost with billboard) and the tracked rig Model `ExcavatorRig`: twin tracks with fenders/wheels/sprockets, chassis, turntable, yellow engine house, counterweight, vents, hazard stripe, exhaust stack, open-sided cab with glass/roof/lamps/beacon, a `VehicleSeat` named `DriveSeat` with a "Drive Excavator" ProximityPrompt, boom + stick + hydraulic cylinders, orange bucket with steel lip and four teeth. Everything is anchored and moved by `Model:PivotTo`, so the rig cannot tip or be flung.
  - `updateExcavator(dt)` on `RunService.Heartbeat`: reads `seat.Occupant` and the seat's `ThrottleFloat` / `SteerFloat` (default controls: WASD, phone vehicle thumbstick, gamepad left stick). W/S moves along the tracks with deadzone + arena clamping; A/D tank-turns in place. Movement and turning are refused when the footprint would overlap unbroken mountain blocks (layers 0-1) or a camp station (Smelter, Forge, Backpack Tent, Boots Stand, campfire).
  - `excavatorBite`: pushing forward into blocks bites every 0.18s up to 9 blocks overlapping the bite box in front of the bucket (block cubes overlap-tested, nearest first), 55 damage each; breaks go through `breakBlock` so the driver gets ore, Pass XP and contract progress; Heart (60 HP) survives the first bite with a Hit FX. Bag full -> no break, rig stops at the wall, throttled warning. Auto-sell near the Smelter still works while seated.
  - Enter/exit: prompt `Triggered` -> `tryEnterExcavator` (Run/Starting only, one driver, teleports into the cab then `seat:Sit(humanoid)`); prompt text flips Drive/Exit; `ejectExcavator` stands the driver up, teleports them beside the rig and clears the `DrivingExcavator` player attribute; `resetExcavator` parks the rig back in its bay. Hooked into `startRun`, `endRun` and `finishResults`. New `ExcavatorAction` remote ("exit").
  - Scenery: moved the tree at (37, 87), bush at (45, 81) and rock at (39, 93) out of the bay to (59, 86), (48, 106) and (30, 100).
- `Client.client.luau`:
  - New `ExcavatorActionEvent` remote and a gold **EXIT EXCAVATOR** button that shows only while `DrivingExcavator` is true, fires `"exit"`; gamepad B also hops out.
  - Main loop: while driving, the hint pill shows the driving controls (desktop / touch / gamepad wording), target highlight and hold-to-mine pause so only the bucket digs.
  - Help card gains a 7th **DRIVE** row (and a 7th dot colour).
- Tests (temp workspace, not committed): the real `excavatorBlocked` / `excavatorBite` / `updateExcavator` code is extracted verbatim from the server script and run with a small `Vector3`/`CFrame` stand-in + stub block grid: **31 checks passing** (speeds, left/right tank turns, deadzone, arena clamps, digging a 3-wide x 2-tall lane through a 4-column wall, side columns and layer-2 roof untouched, Heart two-bite, bag-full stop + warning, station stop, Starting throttle lock, attribute/prompt Drive-Exit flips, kick-out outside Running, re-seating). API checker re-created against a fresh API-Dump.json (enums, classes, services, new VehicleSeat/PivotTo/Heartbeat/ButtonB symbols all valid).
- Docs + place: README v7 section (controls row, Drivable Excavator section, balancing, verification, status), regenerated `MineAMountain.rbxlx` (365 KB) verified with the build script and `rojo build`.

**Verified:** `stylua --check` clean, `luau-compile` exit 0 for Shared/server/client, API dump check clean, `build_rbxlx.py` verified, `rojo build` exit 0, 31/31 extracted excavator logic checks. The v6 offline mock suites (814 checks) were not re-run - their temp workspace was gone; v7 does not edit the Miner Pass / daily / contract / case / Forge / RunResults code. Real Roblox Studio still not opened: driving feel, seat carry and multi-device input are unverified in-engine.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v7 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5, start a run, go right from the spawn pad to the EXCAVATOR BAY, press E at the cab and drive: W forward, S reverse, A/D turn; push into the mountain and check the tunnel opens and ore fills the backpack; test E / EXIT EXCAVATOR / B to hop out and that the phone thumbstick works.
2. Check that the seated character rides along with the pivoted seat and that the camera behaves inside a tunnel; adjust `Shared.Excavator` speeds / TurnSpeed / bite zone if it feels off.
3. Check the bay doesn't collide with the Boots Stand path on phones and that the rig's scale reads well next to the camp.
4. Publish the place to Roblox and record the live link.

## 2026-12-25 (v8) - Giant Drill truck: drive at the rock while HOLDING left click and bore a huge chunk

**Asked:** "can you add a drill where if you just drive towards the stone / ore / mountain a large chunk of the stone / ore gets broken in the direction your driving and if you close enough and basicly its a giant drill attached to a car... it should be half manual so you need to hold down left click to make it actually drill"

**Built (v8):**

- `Shared.luau`: new `Shared.DrillRig` table - bay `(60, 0, 88)` next to the Excavator, forward 16 studs/s, reverse 10, turn 80 deg/s, drill cooldown 0.22s, 90 damage (one bite pops the 60-HP Heart), up to 18 blocks per bite, `Layers = 3` so the bore is 3 columns wide x 3 layers tall (a 15 x 15-stud tunnel), plus bite box / footprint / exit / arena numbers. `Shared.Excavator` gained `Layers = 2`.
- `Main.server.luau`:
  - Refactored the drivable-rig runtime into shared helpers so both machines use one code path: `rigSetDriverAttr`, `rigBlocked(testCF, def)`, `rigBite(player, profile, testCF, def)`, `updateRig(deltaTime, rig, def, biteMode)` with `biteMode` "auto" (Excavator bites while pushing) or "held" (Giant Drill only bores while its trigger is held, with a 1.5s freshness window), `ejectRig`, `resetRig`, `tryEnterRig`; thin wrappers `updateExcavator` / `updateDrillRig`, `ejectExcavator` / `ejectDrillRig`, `resetExcavator` / `resetDrillRig`, `tryEnterExcavator` / `tryEnterDrillRig` keep the existing hooks in `startRun` / `endRun` / `finishResults` unchanged.
  - `buildDrillRig(camp)`: GIANT DRILL bay (slab, gold lines, signpost billboard "GIANT DRILL / HOLD left click (MINE) to drill") and the truck Model `DrillRig` - yellow chassis + side rails, four dark wheels with steel hubs, bumper, open-sided cab (VehicleSeat `DriveSeat`, glass, roof, posts, beacon), rear engine box with exhaust + hazard stripe, and the drill itself: mounting collar, long tapering steel bit, spiral yellow blades and a glowing amber tip ring. Prompt "Drive Giant Drill"; attribute `DrivingDrill`.
  - New remote `DrillRigAction`: "exit" hops the driver out; "drill" (bool) sets `rig.drillHeld` / `drillHeldAt` only when the sender is the current occupant and the run is Running - the half-manual trigger.
  - Scenery: tree moved from (59, 86) to (77, 82) and bush from (62, 91) to (74, 96) so the second bay is clear.
- `Client.client.luau`:
  - New `DrillRigActionEvent`; the exit button is now shared (`ExitRigButton`) and reads **EXIT EXCAVATOR** / **EXIT DRILL** depending on which rig you are in; gamepad **B** exits either.
  - While `DrivingDrill` is true the client relays the mining input as the drill trigger: it fires `DrillRigAction("drill", held)` on change and re-sends `true` every 0.5s while held (the server expires stale triggers after 1.5s, so the drill can never keep running on its own). Hand-mining targeting and hold-to-mine pause while in either rig.
  - New drill hint pill text per platform ("HOLD LEFT CLICK to drill" / "HOLD the MINE button" / "HOLD X"); help card DRIVE row now covers both machines.
- Tests (temp workspace, not committed): the real `rigBlocked` / `rigBite` / `updateRig` / `updateExcavator` / `updateDrillRig` are extracted verbatim from the server script and run against minimal `Vector3` / `CFrame` stand-ins + a stub block grid: **51 checks passing** (31 Excavator regression checks unchanged, plus 20 Giant Drill checks - including: driving into the rock with NO trigger breaks nothing, holding the trigger bores the 3-wide x 3-tall lane through a 4-column wall with side columns and the layer-3 roof untouched, a bite is capped at exactly 18 blocks, 90 damage one-bites the Heart, a stale trigger expires while a fresh hold resumes, `DrivingDrill` attribute and prompt flips, kick-out outside Running, and the full-backpack stop + warning).
- Docs + place: README v8 (controls row, Giant Drill section, balancing, verification, status), regenerated `MineAMountain.rbxlx` (380 KB) verified with the build script and `rojo build`.

**Verified:** `stylua --check` clean, `luau-compile` exit 0 for Shared/server/client, API dump check clean, `build_rbxlx.py` verified, `rojo build` exit 0, **51/51 extracted rig logic checks**. The v6 offline mock suites (814 checks) were still not re-run (temp workspace gone); v7/v8 do not touch the Miner Pass / daily / contract / case / Forge / RunResults code. Real Roblox Studio still not opened: in-engine driving feel, seat carry, the hold-to-drill trigger and multi-device input remain unverified.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v8 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5, start a run and try the Giant Drill: drive at the mountain WITHOUT holding anything (nothing should break), then HOLD left click and watch the 3-wide x 3-tall bore open; check MINE-button hold on phones and X hold on gamepad, plus E / EXIT DRILL / B to hop out.
2. Check both bays side by side at camp (40 and 60, z 88) for spacing with the Boots Stand path and the new tree/bush spots.
3. Feel the numbers in-engine and tune `Shared.DrillRig` (damage, cooldown, chunk cap, layers) if the bore feels too strong or too weak.
4. Publish the place to Roblox and record the live link.

## 2026-12-25 (v9) - Crystals + Crystal Skill Tree: rare wallet currency buys 10 permanent upgrades in the lobby

**Asked:** a "very very big update": a skill tree in the lobby with permanent upgrades bought with crystals found in the mountain (not in the backpack - a wallet top-left with a blue sharp-crystal icon), skills with roman I-V levels like Swift Boots I..V, a drill upgrade that makes the drill forever drill without holding the button, pickaxe swing speed, lots more upgrades, a cancel/upgrade confirm bar (red CANCEL, vibrant green UPGRADE) at the bottom middle, skill-tree visuals inspired by popular games (searched Skyrim / Path of Exile / Arkham Knight skill tree designs) without copying them, a "more crystals" upgrade with a fancy name, crystals rare but not grindy (about 1-2 upgrades per run), all upgrade costs different, Cash + Coins wallets on top of the crystals wallet with a vibrant money icon and two stacked gold coins, crystals flying from the find spot to the wallet, and no Coins wallet in the lobby.

**Built (v9):**

- `Shared.luau`:
  - `Blocks.Crystal`: a blue glowing crystal block (Hardness 13, neon shards, PointLight). Value 0 - it never enters the backpack or the sell economy.
  - `Shared.Skills`: 10 skills x 5 levels with per-skill per-level costs (all different: 3..50 crystals; the full tree is 809). Skills: Swift Boots (+2 walk speed), Mountain Legs (+6 jump), Miner's Rhythm (-8% pickaxe swing cooldown), Strong Arm (+12% pickaxe damage), Deep Pockets (+5 bag slots), Smelter's Favor (+8% sale value), Rig Mechanic (+6% rig drive speed), Time Keeper (+30s runs you start), Prospector's Eye (the fancy "more crystals" upgrade, +1 crystal per crystal), Titan Drill (I = auto-bore with no trigger, then +12% drill damage). Helpers `skill`, `skillCost`, `roman` (I..V).
- `Main.server.luau`:
  - Crystal ore: `rollOre` rolls Crystal only below the surface, richer with depth/height (tuned to ~3-5 crystals per normal un-upgraded run); crystals spread into veins via `ORE_SPREAD`.
  - `breakBlock` special-cases Crystal: adds 1 (+Prospector's Eye) to `profile.Crystals`, fires a `CrystalBurst` FX, and skips the bag entirely (Pass XP and contracts still count).
  - Profile saves `crystals` + `skills` (clamped per skill); leaderstats gains a Crystals stat; attributes: `Crystals`, `BagCapacity` and `Skill<Key>` per skill.
  - Skill effects wired through the game: `bagCapacity` (+5/level), `orePayout` (+8%/level), `applyBoots` (speed + jump), `applySkillToPickaxe` (swing/damage tool attributes refreshed on give/upgrade), `onMine` (same multipliers server-side), `updateRig` (Rig Mechanic speed scale; Titan Drill auto-bores when its level is 1+ and scales drill damage), `startRun` (Time Keeper seconds folded into the run timer).
  - New remotes `SkillAction` (sync / upgrade with validation: lobby only, known key, not maxed, enough crystals) and `OpenSkillMenu`; the upgrade celebrates with the skill's icon colour, saves, and applies boots + pickaxe immediately.
  - `buildSkillShrine(lobby)`: a stone pedestal with a glowing blue crystal cluster (wedges + PointLight) at (-6, 1, 197) off the lobby path, a "CRYSTAL SKILL TREE" billboard and an "Open Skill Tree" prompt.
- `Client.client.luau`:
  - Wallets: the top wallet gains icons - a vibrant green banknote "$" for lobby Cash, two gold coins stacked for mountain Coins (only the matching one shows; there is still no Coins wallet in the lobby). A new CRYSTALS wallet sits right below (blue sharp-crystal diamond icon + count), pulsing on change; the Pass Mini bar moves down to make room.
  - CrystalBurst FX: a blue burst + shockwave at the find spot, a "+N Crystal" float, and 4-8 small blue gem frames that tween from the spot's screen position into the crystals wallet and vanish (WorldToScreenPoint -> tween -> destroy).
  - SKILLS button in the top-right row (row re-balanced so four buttons fit and clear the narrow timer pill); the Crystal Skill Tree overlay: golden spine with 10 diamond nodes alternating sides with connector arms, each node showing icon / "Swift Boots II" / LEVEL n / 5 / cost (gold = affordable, red = short, green = MAXED); pressing a node fills the bottom-middle description bar with the current -> next effect, a red CANCEL and a vibrant green UPGRADE (which shows "NEED N MORE" when short). Overlay coordinates with Help/Pass/Case/Workshop/Results; target panel says "Worth 1 Crystal - flies straight to your wallet" for crystal blocks; help card gains a CRYSTALS & SKILLS row.
- Tests (temp workspace, not committed): the extracted-rig harness now also loads the real `Shared.Skills` + `skillLevel` - **60 checks passing** (51 rig regression + 9 new: roman numerals, distinct costs, Rig Mechanic V = 30% faster rigs, Titan Drill I auto-bore with no trigger, Titan Drill II damage 90 -> 100.8 one-biting a 95-HP block, crystal block def).
- Docs + place: README v9 (controls row, Crystals & Skill Tree section, base HP table, saving, balancing, verification, status), regenerated `MineAMountain.rbxlx` (416 KB) verified with the build script and `rojo build`.

**Verified:** `stylua --check` clean, `luau-compile` exit 0 for Shared/server/client, API dump check clean (incl. Camera.WorldToScreenPoint, Part.Shape, UIGradient), `build_rbxlx.py` verified, `rojo build` exit 0, **60/60 extracted logic checks**. The v6 offline mock suites (814 checks) were still not re-run (temp workspace gone); v7-v9 do not touch the Miner Pass / daily / contract / case / Forge / RunResults code. Real Roblox Studio still not opened: wallet icon looks, the fly-to-wallet animation path, the skill tree node layout, and the in-engine skill effects remain unverified.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v9 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5: find a crystal below the surface (blue glow), watch it fly to the wallet, then open the Crystal Skill Tree at the shrine (-6, 1, 197) or the SKILLS button and buy Swift Boots I - check the red CANCEL / green UPGRADE bar and the speed change.
2. Check the wallets on desktop and phone: green $ icon in the lobby, two stacked gold coins during a run, no Coins wallet in the lobby, and the crystals wallet below them.
3. Buy Titan Drill I and confirm the Giant Drill bores while driving with no trigger held; compare drill damage at II+.
4. Time crystal income per run (target ~3-5) against `Shared.Skills` costs and adjust `rollOre`'s pCrystal if it feels too rare or too common.
5. Publish the place to Roblox and record the live link.

## 2026-12-25 (v10) - Vibrant pass: black text outlines, black-outlined wallet icons, brighter whole game

**Asked:** "make everything in the game more vibrant and all the icons of the wallets should have black outlines and almost all text should have black outlines and just make the whole game more vibrant cuz vibrant = more attention and also thats how most games are" (and asked whether that is a good update - it is: bright colours + black outlines is the classic cartoon style that pulls the eye).

**Built (v10):**

- `Client.client.luau`:
  - The `new()` UI helper now stamps **almost every piece of text with a soft black outline** (`TextStrokeColor3` = near-black, `TextStrokeTransparency` = 0.42) on TextLabels, TextButtons and TextBoxes, unless a caller passes its own stroke settings. That covers the whole HUD, wallets, toasts, banners, timer, target panel, workshop/case/results/pass/skills overlays and buttons.
  - **Wallet icons get black outlines** (UIStroke near-black, 2.2px): the green Cash banknote "$", both stacked gold Coins, and the blue crystal gem.
  - Brighter `COLORS` palette: gold (255,202,62), green (96,250,136), cyan (98,242,255), red (255,92,110), purple (212,138,255), pink (255,106,168), richer panel/row tones; crystal blue bumped to (106,176,255) across the crystals wallet, its icon and the CrystalBurst FX.
- `Main.server.luau`:
  - `addBillboard` title + subtitle now carry the same black text outline, so every world sign/billboard pops too.
  - `buildLighting`: stronger colour grading (Saturation 0.2 -> 0.34, Contrast 0.14 -> 0.16, Brightness 0.03 -> 0.05) and slightly stronger bloom (Intensity 0.55 -> 0.62, Threshold 0.9 -> 0.85).
  - World colours: greener valley grass and arena grass, bluer stream water.
- `Shared.luau`: brighter ore accents - Iron (242,162,96), Gold (255,216,64), Amethyst (206,112,255), Diamond (126,246,255), Crystal (106,176,255), Heart (255,96,124) - so mined blocks, nuggets and the target panel icon glow harder.
- No gameplay numbers changed; purely visual.

**Verified:** `stylua --check` clean, `luau-compile` exit 0 for Shared/server/client, API dump check clean (now also covering TextLabel.TextStrokeColor3 / TextStrokeTransparency, ColorCorrectionEffect and BloomEffect properties), `build_rbxlx.py` verified, `rojo build` exit 0, and the 60-check extracted rig+skill harness re-ran green after the pass. Real Roblox Studio still not opened, so how the outlines and new grading actually read in-engine remains unverified.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v10 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5: check the wallet icons (black outlines on the green $, stacked coins and blue gem), that the text outlines read well at small sizes (9-11px labels) without looking muddy, and that the stronger colour grading is not oversaturated on the mountain.
2. If any label looks too busy, that label can opt out by passing TextStrokeTransparency = 1 in its props; tweak the global strength in the `new()` helper.
3. Publish the place to Roblox and record the live link.

## 2026-12-25 (v11) - More Mountains & Progression Expansion: four mountains, new ores, Relics, Quake Hammer, Frost Laser, Ember Core

**Asked:** continue the update - add more mountains that are each bigger, taller, harder, visually different and full of new ores/resources/discoveries with real rewards, unlocked progressively, without breaking saves, currencies, inventories, permanent upgrades, the Crystal Skill Tree or multiplayer.

**Built (v11):**

- `Shared.luau`:
  - `Shared.Mountains` + `MountainOrder` + `mountain(key)` + `isMountainUnlocked(profile, key)`: **Verdant Peak** (always open, identical numbers to v10), **Crimson Mesa** (R20, Peak 35, center z -50, Heart layer 18, hardness x1.2, payout x1.5, summit 250, clear 800, Heart 2,250, unlocks after Verdant, awards Quake Hammer), **Frostspire** (R21, Peak 38, z -55, Heart 20, x1.45, payout x2.0, summit 400, clear 1,200, Heart 3,000, unlocks after Crimson, awards Frost Laser), **Emberforge** (R22, Peak 41, z -60, Heart 22, x1.75, payout x2.75, summit 600, clear 1,800, Heart 4,125, unlocks after Frostspire, awards Ember Core).
  - Each mountain carries its own look: Accent/Flag/Pennant colours, Stone/RockMaterial/CapColour+CapElevation/CapMaterial, Dirt/DirtTop colours+materials, LavaVeins, a full `Lighting` table (ClockTime, Latitude, Brightness, Ambient, OutdoorAmbient, Diffuse, Specular, Shadow, Exposure, Atmosphere density/offset/colour/decay/glare/haze, Bloom, colour grade, SunRays) and an `Environment` table (floor, arena, camp, stream colour/material/transparency, bank, reeds, stones, hills). Verdant keeps the v10 values; Crimson is a sunset sandstone mesa, Frostspire an icy pale glacier, Emberforge a basalt volcano with lava veins and red ash sky.
  - New ore rules per mountain: Copper (Value 16, HP 7), Silver (34, HP 10), Obsidian (75, HP 16). Verdant's ore coefficients were verified equal to the old hardcoded `rollOre`.
  - New Relic blocks (Value 0, never sold; pay Coins + Crystals straight to the wallet): Sunstone Relic (HP 26, +450 Coins +12 Crystals), Aurora Shard (HP 34, +750 Coins +18 Crystals), Ember Sigil (HP 44, +1,200 Coins +26 Crystals), each hidden once per mountain per player.
  - New earned PowerTools: **Quake Hammer** (120 dmg, 0.30s, AreaRadius 2 = 5x5 quake, Cost 0) and **Frost Laser** (160 dmg, 0.07s, single target, Cost 0), collected in `PowerToolOrder` with Excavator and Drill. New `Equipment.EmberCore` passive (+12% Coins, `EquipmentOrder`).
  - `blockHardness(blockKey, elevation, depth, hardnessMult)` gained the optional mountain multiplier (1 or omitted = old numbers).
- `Main.server.luau`:
  - Active mountain state + `applyMountainLayout`, `summitPoint`, `rebuildWorldFor(key)` (resets prompts/pedestals, rebuilds the world, regenerates the mountain, re-binds prompts) and `bindWorldEvents()`; the drivable rig bounds (`Shared.Excavator` / `Shared.DrillRig` MinX/MaxX/MinZ/MaxZ) now follow the active mountain so both rigs still drive and dig on every mountain.
  - Profile/save round-trip adds `OwnsQuakeHammer`, `OwnsFrostLaser`, `OwnsEmberCore`, `Mountains` records (Summit/Heart/Cleared/Best/Relics per mountain) and `SelectedMountain`, copying old saves cleanly; player attributes expose `OwnsQuakeHammer/FrostLaser/EmberCore` and per-mountain `Mountain_<key>_Summit/Heart/Relic`; ReplicatedStorage exposes `ActiveMountain` / `SelectedMountain`.
  - `generateMountain` / `rollOre` / `orePayout` / `blockHardness` now read the active mountain: own ore table, own rock/cap/dirt materials and colours, lava veins for Emberforge, own hardness and payout multipliers, buried Relic block with glow/light, Heart at that mountain's layer. Summit/heart/clear announcements, billboards, flag/pennant colours and the lobby board all use the active mountain's name and numbers.
  - `grantHeartRewards` + `breakBlock`: Relics pay Coins and Crystals straight to the wallet with a `RelicBurst` and record the find; Mountain Heart pays `HeartValue`, fires `HeartBurst`, marks the Heart found, awards the mountain's `UnlockTool` (hotbar tool added + announced) or `UnlockEquipment` (Ember Core + announced) and announces which next mountain unlocked.
  - `onMine` handles any power tool generically (`ownsTool`), and AreaRadius patch digging is now general (Excavator 3x3, Quake Hammer 5x5); Drill/Frost Laser are single-target. `endRun` adds the mountain's ClearBonus and the Ember Core +12% Coins bonus (`CoreBonus` in the results payload, banked into Cash). `startRun` validates the selected mountain is unlocked for the starter, falls back to Verdant with a note, rebuilds the world if needed, and announces the mountain name/difficulty/time boost/tagline.
  - `buildLighting` and `buildEnvironment` rebuild sky, atmosphere, bloom, grading, rays, ground, arena pad, camp, stream (including lava streams), reeds, stones and hills from the active mountain; the arena boundary walls widen with the mountain's footprint. `buildSummit` uses the mountain's accent, flag and pennant colours.
  - `buildLobby` adds four **Mountain Stones** (slab, neon ring, plinth, rock marker, glowing orb + light, billboard + "Select Mountain" prompt) and `refreshMountainPedestals` repaints them; `setSelectedMountain` validates lobby + unlock, saves `SelectedMountain`, rebuilds the valley in the lobby, updates the board and announces the pick. `onPlayerAdded` syncs the joiner's `SelectedMountain` with the server's pick (or Verdant + a gentle note if still locked).
  - `makePowerTool` builds Quake Hammer and Frost Laser models; `giveAllTools` loops `PowerToolOrder`; Workshop `buy_tool` rejects Cost 0 tools with a "break the Mountain Heart" hint and uses `ownsTool`.
  - Luau's 200-local limit was hit on the growing main script; 13 new v11 top-level state/helper names are intentionally script globals (commented) so the chunk compiles.
- `Client.client.luau`:
  - Top-right progress panel title now names the active mountain in its accent colour ("CRIMSON MESA EXCAVATED"); top-right button row respaced (SKILLS, MINER PASS, PICKAXES, ? with clear gaps); `hudCache.mountain` tracks `ActiveMountain`.
  - Help card updated: UPGRADE row mentions Quake Hammer and Frost Laser, SUMMIT & HEART row lists the 150..600 summit and 1,500..4,125 Heart ranges, and two new rows **MOUNTAINS** (how unlocking and Mountain Stones work) and **RELICS & REWARDS** (Copper/Silver/Obsidian, Sunstone/Aurora Shard/Ember Sigil, the three rewards), plus two new help dot colours.
  - Workshop overlay: power tool cards now show **MOUNTAIN REWARD** with a disabled `EARN ON <MOUNTAIN>` button (never fires `buy_tool`) when Cost <= 0, and owned state reads the `Owns<tool>` attribute; new **Equipment** cards (Ember Core) show LOCKED/EARNED and ACTIVE - +12% COINS ON EVERY RUN; pick menu cache key includes equipment ownership.
  - FX: new `RelicBurst` handler (amber/gold burst, shockwave, flash, "RELIC! <name>" float, upgrade sound); `TOAST_STYLES` and `BANNER_STYLES` gained `relic` and `tool` themes.
  - Results overlay: subtitle now starts with the mountain name, breakdown gains a `Mountain: ...` line and an `Ember Core bonus: +$X Cash (+12% Coins forever)` line when CoreBonus > 0.
  - Crystal Skill Tree: UPGRADE button is now inactive/red and reads `NEED N MORE` when crystals are short instead of a clickable green button.
- Docs + place: README v11 section (mountains table, new ores/Relics, earned tools/equipment, saving, balancing, verification, status, next steps), regenerated `MineAMountain.rbxlx` (466.6 KB) verified by the build script.

**Verified:** `stylua` clean and `luau-compile` exit 0 on Shared, server and client after formatting; API dump check OK; `python build/build_rbxlx.py` verified embedded scripts byte-identical (466.6 KB, 10 services/scripts); offline **v11 Shared smoke test 415 checks, 0 failures** (four mountain defs strictly growing in size/height/toughness/payout/rewards, unique Relics matching block rewards, all ore rules referencing real blocks, unlock chain summit+Heart, `blockHardness` unchanged at x1 and scaled otherwise, tool/equipment links, 10-skill tree total cost 809). The v6 offline mock suites (814 checks) and the v7-v10 extracted rig harness (60 checks) were not re-run because their temporary workspaces are gone; v11 server/client runtime paths (world rebuild, Mountain Stones, relic drops, rewards) have not been run through a mock or Roblox Studio yet.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v11 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5, and check the lobby Mountain Stones: placements around the shrine/pads, billboards, prompts, and that choosing Crimson Mesa rebuilds the lobby valley with the sandstone/sunset look for everyone in the lobby.
2. Run Crimson Mesa: check Copper Ore, the buried Sunstone Relic, summit +250, Heart 2,250, then confirm the Quake Hammer is awarded into the hotbar, shown as OWNED in the Workshop, and digs a 5x5 patch. Confirm Frostspire unlocks on its stone.
3. Repeat on Frostspire (Silver, Aurora Shard, Frost Laser) and Emberforge (Obsidian, Ember Sigil, Ember Core bonus line on Results, lava veins and volcano lighting), plus one old save rejoin to confirm nothing was reset.
4. Tune `HardnessMultiplier`, `PayoutMultiplier`, ore weights and Summit/Heart/Clear rewards in `Shared.Mountains` once the later mountains have been played for real.
5. Publish the place to Roblox and record the live link.

## 2026-12-28 (v12) - More mining tools & vehicles: Rock Blaster weapon + drivable Mole Tank

**Asked:** "can you add more vehicles / weapons to use to mine the mountain"

**Built (v12):**

- `Shared.luau`:
  - `PowerTools.RockBlaster`: a buyable weapon (Cost $35,000 Cash, no mountain gate) - Damage 200 (one-shots any block, Mountain Hearts included), Cooldown 1.5s, AreaRadius 2 (5x5 blast, up to 25 blocks per shot). Added to `PowerToolOrder` so the Workshop, hotbar and ownership all pick it up automatically.
  - `Shared.MoleTank`: the third drivable rig - bay at (80, 0, 88) right of the Giant Drill, forward 15 studs/s, reverse 9, turn 75 deg/s, trench bite 45 damage every 0.25s, up to 6 blocks across 2 layers (a 10-stud-tall corridor), bite box, footprint, exit offsets and arena limits. Like the other rigs it is free to drive during a run - the Workshop purchases remain the hotbar tools.
- `Main.server.luau`:
  - `buildMoleTank(folder)`: MOLE TANK bay (slab, gold guide lines, signpost billboard "push the plough into the mountain to plough a trench") and the rig Model `MoleTank` - yellow tracked chassis with road wheels, orange front plough with a glowing neon edge, open cab (glass, roof, posts, beacon + PointLight) and a real VehicleSeat `DriveSeat` with a `makePrompt` "Drive Mole Tank" prompt. Parked with `Model:PivotTo`.
  - The Mole Tank plugs into the existing generic rig runtime unchanged: `updateRig` with biteMode "auto" (bites whenever it pushes forward, no trigger to hold), `rigBlocked` / `rigBite` (ore, Pass XP, contracts and bag-full stop all go through `breakBlock`), `tryEnterRig` / `ejectRig` / `resetRig`, the `DrivingMoleTank` player attribute via `rigSetDriverAttr`, and arena bounds on every mountain (`applyMountainLayout` now also resizes `Shared.MoleTank`).
  - New remote `MoleTankAction` ("exit"); `bindWorldEvents` connects the Mole Tank prompt; `startRun` / `endRun` / `finishResults` park it back in its bay; the heartbeat runs `updateMoleTank`.
  - `makePowerTool` gains the RockBlaster branch: shoulder tank, wide blast barrel, glowing fuse, hazard stripes and a fuse trail.
  - Rock Blaster ownership round-trips the save (`ownsRockBlaster` in `profileFromSave` / `savePayload`, `OwnsRockBlaster` in `defaultProfile` / `updateStats`), so buying it is permanent.
- `Client.client.luau`:
  - Waits for the new `MoleTankAction` remote; the shared exit button now also reads **EXIT MOLE TANK** and fires "exit"; gamepad B hops out of the Mole Tank cab; the driving flag includes `DrivingMoleTank` so target highlight and hold-to-mine stay off while driving.
- Docs + place: README v12 section (tools & vehicles table, rig rules, Workshop card behaviour), updated status/next steps; regenerated `MineAMountain.rbxlx` (478.6 KB) verified by the build script.

**Verified:** `stylua` clean and `luau-compile` exit 0 for Shared, server and client; API dump check OK; `python build/build_rbxlx.py` verified embedded scripts byte-identical; offline Shared smoke test extended to **429 checks, 0 failures** (all v11 checks plus the Rock Blaster definition - buyable, 200 damage, 5x5 radius, 1.5s cooldown, not mountain-gated - and the Mole Tank definition - bay placement, trench bite, speeds, arena limits). The v6 offline mock suites (814 checks) and the v7-v10 extracted rig harness (60 checks) were not re-run (temp workspace gone); the Mole Tank reuses the same already-tested generic rig functions, but the new rig has never been driven in Roblox Studio.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v12 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5, and check the three bays side by side at camp (40/60/80, z 88): drive the Mole Tank into the mountain and watch it plough its own trench, then hop out with E / EXIT MOLE TANK / gamepad B.
2. Buy the Rock Blaster in the Workshop after a few runs: check its model, the 5x5 one-shot blast (Mountain Heart included), hotbar handoff and that ownership survives a rejoin.
3. Do the v11 mountain pass (Crimson Mesa / Frostspire / Emberforge relics, tools and the Ember Core Results line) plus one old-save rejoin.
4. Tune `RockBlaster` and `MoleTank` numbers in `Shared.luau` once they have been driven for real.
5. Publish the place to Roblox and record the live link.

## 2026-12-28 (v13) - Random run events: Gold Rush, 2x ores and three more, with a small countdown pill under the run timer

**Asked:** add events such as a gold rush and 2x ores (plus 2-3 more), and a timer near the mountain timer showing how long until the next random event - small, with text a bit smaller than the mountain timer's text.

**Built (v13):**

- `Shared.luau`:
  - `Shared.RandomEvents`: five events with name, colour, duration and blurb - **Gold Rush** (35% chance of a bonus Gold Ore per block broken, 30s, gold), **Ore Frenzy** (2x ores: every broken block drops 2 instead of 1, 30s, green), **Swift Swing** (swing cooldown halved, 25s, cyan), **Deep Charge** (all mining damage doubled, 25s, red-orange), **Crystal Shower** (8% chance of a bonus Crystal per block broken, 30s, blue).
  - `Shared.RandomEventOrder` (fair random pick each time) and `Shared.EventIntervalMin` / `EventIntervalMax` (60-120 seconds between events).
- `Main.server.luau`:
  - Event state as script globals (`activeEventKey`, `activeEventEndsAt`, `nextEventAt`) plus `updateEventAttributes` (feeds `EventName` / `EventColor` / `EventLeft` / `NextEventIn` ReplicatedStorage attributes), `startRandomEvent`, `endRandomEvent`, `clearRandomEvent`.
  - `beginRunning` schedules the first event 60-120 seconds into the run; the 0.2s heartbeat fires/ends events during Running and refreshes the attributes; `endRun` clears any live event.
  - Effects at the two break-time choke points so every tool and rig benefits: `breakBlock` (Ore Frenzy doubles the bag add, Gold Rush can pop a bonus Gold Ore with an `EventDrop` FX, Crystal Shower can add a wallet Crystal with a CrystalBurst), `onMine` (Deep Charge doubles hand-tool damage, Swift Swing halves the cooldown) and `updateRig` (same two effects for the Excavator, Giant Drill and Mole Tank).
  - Event start/end announce through the existing banner system (new `event` theme; ends use `info`).
- `Client.client.luau`:
  - A small **event pill** directly under the top-center run timer (150x24, text 13px max vs the timer's 24px - deliberately smaller). Between events it reads `NEXT EVENT IN 1:12` in a muted colour; during an event it shows the event's name and remaining time in the server-provided colour. It follows the timer pill's responsive position (drops below the top panels under 760px), shows only in Starting/Running and updates every frame from the attributes.
  - `refreshEventPill` joins the RenderStepped refresh loop; `BANNER_STYLES` gains the `event` theme; `handleFX` gains an `EventDrop` branch (a small burst + "BONUS Gold Ore" float + coin sound).
  - The client chunk hit Luau's 200-local limit with the new UI locals; the pill's elements and `refreshEventPill` are script globals with a comment, matching the server's existing workaround.
- Docs + place: README v13 section (event table, interval, pill behaviour, tuning pointers), updated status/next steps; regenerated `MineAMountain.rbxlx` (487.5 KB) verified by the build script.

**Verified:** `stylua` clean and `luau-compile` exit 0 for Shared, server and client; API dump check OK; `python build/build_rbxlx.py` verified embedded scripts byte-identical; offline Shared smoke test extended to **462 checks, 0 failures** (all v11/v12 checks plus the five event defs - names, colours, sane durations, blurbs, unique keys - and the 60-120s interval range). The event scheduling, attribute feed and break-time effects have not been run through a mock or Roblox Studio yet; the pill's exact look and the event banner cadence in-engine remain unverified.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v13 push to `main`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5 and start a run: watch the small pill under the timer count down to the first event, then check each event's banner, pill colour and effect (Gold Rush bonus floats, 2x bag fills, faster swings, double damage, bonus crystals).
2. Check the pill on desktop and a narrow phone viewport, and that it hides in the lobby and at Results.
3. Tune `Shared.RandomEvents` durations/odds and the 60-120s interval once you have seen a few events in a real run.
4. Do the v12 (Mole Tank, Rock Blaster) and v11 (mountains, relics) playtests, then publish the place to Roblox and record the live link.

## 2026-12-28 (v13.1) - First real Studio playtest: HUD tidy-up from user feedback

**Asked (from the first real Studio session):** the world took a while to appear, and the HUD read too big - make the Miner Pass a single button (delete the big Pass Mini bar under the wallet), show a red "!" on it when there is something to claim, shrink the lobby Cash number, and make the "MOUNTAIN EXCAVATED" panel smaller.

**Built (v13.1):**

- `Client.client.luau`:
  - Deleted the **Pass Mini bar** (the wide tier/XP card under the wallet). The Miner Pass is now just the top-right button, labelled **MINERS PASS**, which still opens the full overlay on click. `refreshPassMini` now only drives a new **red "!" badge** on the button's corner: visible whenever the daily reward, a pass tier or a finished contract is ready to claim.
  - Lobby **Cash number smaller** (30px -> 24px max) in the wallet.
  - **Progress panel smaller** (356x72 -> 300x60) with smaller title, percent, bar and blocks/heart labels, and matching responsive width clamp (240-356 -> 210-300).
- The "world not loading" report was investigated in the Roblox Studio logs: no script errors - the mountain (13,000+ blocks plus nuggets) is generated synchronously by the server when the place first runs, so the HUD appears over an empty scene for roughly 20-60s on first F5. Behaviour unchanged from earlier versions; worth a proper "Building the mountain..." loading state in a later pass.
- Docs + place: regenerated `MineAMountain.rbxlx` (483.8 KB) verified by the build script.

**Verified:** `stylua` clean, `luau-compile` exit 0 for Shared/server/client, `python build/build_rbxlx.py` verified embedded scripts byte-identical.

**Published:** https://github.com/go2devink-web/mine-a-mountain (v13.1 push to `main`).

**Next:**

1. Reload the place in Studio: confirm the world appears after the first-load wait, the Pass Mini bar is gone, the red "!" shows on MINERS PASS when something is claimable, and the smaller Cash + progress panel read well.
2. If the first-load wait feels too long, add a server-driven "BUILDING THE MOUNTAIN..." phase banner so it never looks broken.
3. Continue the v13 events + v12 vehicles playtest pass, then publish the place to Roblox and record the live link.

## 2026-12-28 (v13.2) - Fixed the first-load crash: world build was dying on a plugin-only lighting property

**Asked:** "can you continue the last chat in here?" (the Mine a Mountain Roblox game, after the loading investigation was paused with the temporary 4-block test pile on).

**Root cause (found in the Roblox Studio log from the last test run, `0.751.0.7511605_20261228T073108Z_Studio_CFBC2_last.log`):**

```
[Mine a Mountain] Server script loaded
[Mine a Mountain] Building the world and the first mountain...
Warning: [Mine a Mountain] WORLD BUILD FAILED: The current thread cannot write 'PrioritizeLightingQuality' (lacking capability PluginOrOpenCloud)
```

`buildLighting()` wrote `Lighting.PrioritizeLightingQuality = false`, a property that only plugins / open-cloud tools are allowed to set. The server's startup `pcall` caught the error, so the whole world build stopped on its first stage and the `MineAMountainWorld` folder was never created. The client's BUILDING label then waited forever (it keyed off that folder), which is why it always looked stuck on "BUILDING THE MOUNTAIN..." no matter how long you waited. Not the laptop, not the mountain size, not the 4-block test.

**Built (v13.2):**

- `Main.server.luau`: removed `Lighting.PrioritizeLightingQuality = false` from `buildLighting()`.
- `Shared.luau`: `SkipMountain` back to `false` - the full ~13,000-block mountain is restored (the tiny 4-block pile stays only as an optional debug toggle).
- Build-stage feedback now actually reaches the client:
  - `Main.server.luau`: `rebuildWorldFor` sets `WorldBuilding = true`, `BuildProgress = -1` and yields one frame so the label can show "GETTING READY..."; `buildWorld` yields after the valley, camp and lobby/rig stages; `WorldBuilding = false` is set once the mountain is finished.
  - `Client.client.luau`: the BUILDING label now stays visible while `WorldBuilding` is true (or the world folder is missing) instead of hiding as soon as the folder appears, and shows each named stage then `BUILDING THE MOUNTAIN... N%` up to 100%.
- Place file rebuilt: `MineAMountain.rbxlx` (489.3 KB, embedded scripts verified byte-identical).

**Verified:** `luau-compile` exit 0 on Shared/server/client; `stylua` exit 0; `build/build_rbxlx.py` verified the rebuilt place; scanned every property write and method call in the three scripts against the Roblox API dump `Capabilities` - no other property write or method call needs `PluginOrOpenCloud` or is `NotScriptable`, so nothing else in the scripts is blocked the same way. Not verified in Roblox Studio in this pass (Studio was not run after the fix - the user asked not to open it).

**Published:** https://github.com/go2devink-web/mine-a-mountain (v13.2 push to `main`, commit `55bbdb9`).

**Next:**

1. Open `MineAMountain.rbxlx` in Roblox Studio and press F5. The label should now count through GETTING READY -> BUILDING THE VALLEY -> BUILDING THE CAMP -> BUILDING THE LOBBY AND VEHICLES -> BUILDING THE MOUNTAIN... N%, then the lobby/camp should appear. In View -> Output the last `[Mine a Mountain]` line should read `World ready in X seconds` (if anything still fails it will print `WORLD BUILD FAILED: <exact reason>` instead).
2. If a new WORLD BUILD FAILED line appears after the lighting fix, send that line - the pcall will name the exact next blocker.
3. Once it loads: check how many seconds the full mountain takes on the laptop, then do the v13 events / v12 vehicle / v11 mountains playtest passes.

## 2026-12-28 (v13.2b) - First real Studio run after the fix: world builds in 6.0 seconds, second hidden crash found and fixed in the HUD script

**Tested for real this time** (Studio opened with the rebuilt place, F5 pressed):

```
[Mine a Mountain] Server script loaded
[Mine a Mountain] Building the world and the first mountain...
[Mine a Mountain] Valley, lighting and spawn built
[Mine a Mountain] Camp and scenery built
[Mine a Mountain] Lobby, summit and rigs built
[Mine a Mountain] Mountain 12% built... (24, 34, 46, 58, 70, 82, 94%)
[Mine a Mountain] World ready in 6.0 seconds
```

The server crash is gone and the full 13,000-block mountain now builds in **6.0 seconds** on the laptop.

**Second crash uncovered by that run:** the client/HUD script died on line 4566:

```
Error: The current thread cannot write 'LineThickness' (lacking capability RobloxScript)
Script 'Players.<player>.PlayerScripts.Client', Line 4566
```

`highlight.LineThickness = 2` on the `Highlight` instance is a RobloxScript-only (hidden, RobloxScriptSecurity) property - the earlier existence check passed, but normal game scripts cannot write it. Because the client script stopped there, its main loop never ran, so the BUILDING label never hid and the HUD never finished setting up - that is why it still looked stuck even once the world existed.

**Fixed:**

- `Client.client.luau`: removed `highlight.LineThickness = 2` (the highlight keeps its default thickness; `Enabled`, `DepthMode`, `FillTransparency`, `OutlineTransparency` are all normal scriptable properties and stay).
- Re-ran a stricter capability scan of every property read/write and method call in all three scripts against the API dump (security fields + Helps): `Highlight.LineThickness` was the only remaining restricted write; all other hits are name collisions with unrelated classes.
- `luau-compile` exit 0, `stylua` exit 0, place rebuilt and verified (489.3 KB).

**Published:** https://github.com/go2devink-web/mine-a-mountain - commit `2a1ed71` (fix), on top of `55bbdb9` (server fix) and `b3a760e` (docs).

**Next:** Studio is open with the fixed file - press F5. Expect the build stages, then the world + HOW TO PLAY card + full HUD. Any new red line in View -> Output should name its script and line; send that line.

## 2026-12-28 (v13.3) - Sign/UI/shop batch: hover cards removed, Boots Stand + vehicle labels, vehicle Buy/Drive menus, lobby-only Mountains side menu, HOW TO PLAY button

**Asked (from the playtest screenshots/notes):**

- How-to-play button should read "How to play".
- Remove the hovering text that seems to get bigger the farther you stand from the sign (for now) - it was huge and annoying.
- Boots Stand: only a glowing green title "Boots Stand" on top, no description.
- Excavator and all vehicles: only the name on top; pressing E opens a menu with price and description and lets you buy them.
- Mountains (Crimson Mesa and all): remove the expanding hover text forever; use a side menu visible only in the lobby (M key or clickable).
- Also answered: a mining run starts by standing on an Easy/Medium/Hard difficulty pad in the lobby and pressing E (tap on phone, X on gamepad).

**Crash also fixed:** Studio's log showed `Client:3445: attempt to index nil with 'Visible'` in `togglePassMenu` - `skillsOverlay` was declared with `local` after the pass-menu functions that use it. Changed it to a global-style assignment (`skillsOverlay = ...`) with a comment; compile clean.

**Built:**

- `Shared.luau`: `Key`, `Name`, `Price`, `Accent`, `Description` added to `Excavator` ($12,000), `DrillRig` / "Giant Drill" ($20,000) and `MoleTank` / "Mole Tank" ($30,000); new `Shared.Vehicles` map and `Shared.VehicleOrder`.
- `Main.server.luau`:
  - `addBillboard` info cards deleted and replaced by `addTitleBillboard` (name-only label, optional glow) and `addSurfaceText` (text painted on a part face). All station/pad/trail/Case/Workshop/Shrine/Summit cards removed. Boots Stand shows only a green glowing "Boots Stand"; the three vehicle bays show only the vehicle name. The wooden trail sign uses a SurfaceGui on its board. The lobby board's title + live status now live on a SurfaceGui on the board's front face (status label still feeds `lobbyBoardSubtitle`).
  - Mountain stones no longer create any billboard/title/subtitle, only the orb glow and prompt; `refreshMountainPedestals` only touches orb/light.
  - Profile gains saved `Vehicles` table (`vehicles` in the save payload) and `OwnsVehicle_<key>` attributes in `updateStats`.
  - Rig prompts now say "Open Menu" and call global `openVehicleMenuFor(player, key)`; new remotes `OpenVehicleMenu`, `VehicleAction`, `MountainAction`; globals `rigsByKey`, `openVehicleMenuFor`, `handleVehicleAction`. Menu opens any time you are at a rig; buying (distance + Cash checked, saved, FX, menu re-sent) or driving (run-only via `tryEnterRig`, which now also requires ownership). `MountainAction("select", key)` calls `setSelectedMountain`.
- `Client.client.luau`:
  - Help button widened to 96 px reading "HOW TO PLAY"; PASS / PICKAXES / SKILLS buttons shifted left to fit.
  - Help card and lobby hint updated for the Mountains menu and vehicle menus.
  - Lobby-only Mountains tab (`MOUNTAINS [M]`) + side panel with four mountain rows (accent bar, name, badge, tagline/rewards, SELECT button); toggles with click or **M**; refreshes from `SelectedMountain` and `Mountain_<key>_Summit/_Heart` attributes; hidden outside the Lobby phase and closed on every overlay/run transition. `updateLayout` sizes it responsively.
  - Vehicle shop overlay: shows name, description, price, status and BUY / DRIVE; watches the Cash wallet and `OwnsVehicle_<key>`; BUY fires `VehicleAction("buy", key)`, DRIVE fires `VehicleAction("drive", key)` and closes; server re-sends `OpenVehicleMenu` after purchase so the card flips to OWNED.
  - Both new menus are built inside `buildMountainsMenu()` / `buildVehicleMenu()` functions because the client main chunk was already near Luau's 200-register limit (compile initially failed with "Out of local registers ... exceeded limit 200" until wrapped).
  - Per-frame loop refreshes the vehicle/mountains UI, closes the vehicle menu outside Running/Starting, closes the mountains panel outside Lobby, and shows the tab only in Lobby when no overlay is covering it.
- Verified: `luau-compile --binary` exit 0 on all three scripts, `stylua` exit 0, `python build/build_rbxlx.py` rebuilt `MineAMountain.rbxlx` (515.9 KB, scripts verified byte-for-byte). Not yet tested in Studio in this pass.

**Notable decisions:**

- Vehicle menu can be opened and bought whenever you are physically at the rig bay; DRIVE still only works during Starting/Running runs (unchanged rule).
- Prices are a first pass ($12k / $20k / $30k Cash) and all live in `Shared.luau` for easy tuning.
- Mountains tab visible only while `Phase == "Lobby"` (not Results), matching "visible only in the lobby".

**Next:** Reload `MineAMountain.rbxlx` in Roblox Studio, press F5 and check the lobby (HOW TO PLAY button, MOUNTAINS tab + M key, no hover cards), run E at a difficulty pad, then check the vehicle menus/prices and title-only labels during a run. Any red line in View -> Output should name its script and line - send that line.

## 2026-12-28 (v13.4) - "How to play" kiosk + E shortcut for the help card

**Asked:** "also the help button when presses 'e' should tell you how to play".

**Built:**

- `Main.server.luau`:
  - New global remote `OpenHelpEvent` (`OpenHelp`).
  - New global `buildHowToPlayKiosk(folder, kx, kz, gold)` called from `buildLobby` right beside the lobby board at `(cx + 11.2, 164.5)`: wooden post, slate foot, dark board with gold neon trims facing the spawn pad, `SurfaceGui` painted **"How to play"** title + small **"Press E"** hint (no hovering card), neon gold round push-button, and a `ProximityPrompt` stored in global `lobbyHelpPrompt` ("How to play" / "Show Help", range 12).
  - `lobbyHelpPrompt` reset in `rebuildWorldFor`, and `bindWorldEvents` wires `Triggered` -> `OpenHelpEvent:FireClient(player)` so it survives mountain rebuilds like the other lobby prompts.
- `Client.client.luau`:
  - `OpenHelpEvent = remotes:WaitForChild("OpenHelp")` (global on purpose - main chunk is at Luau's 200-local limit).
  - Top-right button text and help card title changed from "HOW TO PLAY" to **"How to play"**.
  - Shared helpers `openHelpCard()` / `toggleHelpCard()` (defined after the menu builders): open the card and close Pass, Skills, vehicle and Mountains overlays. The top-right button now just calls `toggleHelpCard()`.
  - `bindHelpShortcuts()`: counts visible prompts via `ProximityPromptService.PromptShown/PromptHidden`; opens the card when `OpenHelpEvent` arrives (kiosk E), and when **E** is pressed in the Lobby with no prompt on screen and no menu open. When any prompt is visible (pad, kiosk, workshop, stone...) E still belongs to that prompt; outside the Lobby E does nothing new.
- Verified: `luau-compile --binary` exit 0 on Shared / Server / Client, `stylua` exit 0, `python build/build_rbxlx.py` rebuilt `MineAMountain.rbxlx` (521.4 KB, scripts verified byte-for-byte). Not yet playtested in Studio in this pass.

**Decisions:**

- Interpreted "help button when presses E" as wanting E to open the how-to-play card. Covered both ways: a physical "How to play" kiosk beside the board with an E prompt, and an E shortcut in the open lobby when no prompt is in reach (so it never steals E from difficulty pads/rigs/stones).
- Kiosk sign shows only painted text + a small "Press E" hint; no hovering billboard, consistent with the v13.3 no-hover-cards rule.

**Next:** Reload `MineAMountain.rbxlx` in Studio, press F5, walk up to the "How to play" board right of the big lobby board and press E (or press E in the open lobby / click the top-right "How to play" button). If anything errors, send the red Output line.

### Later same day - ForgeGUI project folder filled with the real game

The user pointed at `C:\Users\USER\Documents\ForgeGUI Projects\dig a mountain\build\dig-a-mountain.rbxlx`; Studio logs showed they had opened that file and pressed Play. It turned out ForgeGUI had created that folder on 12/24 as an empty Rojo starter (Hello-world scripts + Baseplate, 2.8 KB place). Fix:

- Copied the latest built `MineAMountain.rbxlx` (521 KB) over `build/dig-a-mountain.rbxlx`, so opening it in Studio runs the real game.
- Replaced the three Hello-world scripts in that folder with the real sources: `src/shared/init.luau` (= Shared.luau), `src/server/init.server.luau` (= Main.server.luau), `src/client/init.client.luau` (= Client.client.luau); deleted `Hello.luau`.
- Replaced `default.project.json` with a scripts-only Rojo map (no Baseplate / Lighting / SoundService starter blocks, which would have added a gray floor and Voxel lighting).
- Rewrote that folder's `README.md` with play/update notes. Rojo is not installed on this machine, so the place file there is the copied build from `build/build_rbxlx.py`.
- No game-code changes in the public repo; the ForgeGUI folder is a local convenience copy of the files in this repo.

## 2027-01-02 - v14: Smooth terrain mountain + pickaxe area mining

**Asked:** "ok this might be a little hard but can you make the mountain smooth instead of blocky its gonna be hard but can you do it?" plus: make the pickaxe mine an area - a very small area for the first pickaxe, bigger for every better pickaxe, and the higher you go the smaller the area mined even with the best pickaxe.

**Built (v14):**

- `Shared.luau`:
  - `Config.BlockSize` 5 -> 4 so one logical block is exactly one 4x4x4 terrain voxel; `CenterX = 2` so block centres land on voxel cell centres; `Locations.Summit = (2, 131, -22)`; mountain `CenterZ` moved to -22 / -30 / -34 / -38 (Verdant / Crimson / Frostspire / Emberforge) so every front face stays at z = 52. `GridRadius`, `PeakHeight` and `HeartLayer` are unchanged.
  - Every pickaxe gets an `AreaRadius`: Wooden 1, Stone 1.5, Iron 2, Gold 2.5, Crystal 3, Diamond 3.5 (base disc of 5 / 9 / 13 / 21 / 29 / 37 blocks).
  - New helpers `Shared.pickaxeAreaRadius(tierIndex, elevation)` = `1 + (AreaRadius - 1) * (1 - elevation)`, `discBlockCount`, `discAreaOffsets` and `squareAreaOffsets` (integer offsets sorted nearest first). Power tools keep their existing fixed `AreaRadius`.
- `Main.server.luau` (new state is script-global because the file is at Luau's 200-local limit):
  - Smooth heightfield: `hf = Peak * shape * ridge` clamped 0.3..Peak (flat summit plateau for d < 0.12), logical column height `h = ceil(hf)`, top voxel occupancy `topOcc = hf - (h - 1)` (clamped 0.02..1).
  - `buildMountainPalette(mdef)` maps the mountain's own fields into custom terrain slots 23+: 8 stone slots (4 bands x shallow/deep), cap, 3 dirt slots (shallow/deep/top), lava veins (Emberforge), and one tinted slot per possible ore (Heart + ore table + Relic; max 23 slots used of 41). Base materials are checked against the 21 terrain-valid materials; Glass or non-terrain bases fall back to the mountain rock.
  - `generateMountain` clears terrain, applies slots (`SetMaterialSlot`), fills `matArr`/`occArr` and writes the whole region with one `Terrain:WriteVoxelChannels(region, 4, { SolidMaterialIndex = ..., SolidOccupancy = ... })`. Blocks become invisible, non-colliding, queryable hitbox Parts with the same attributes, nuggets and glow lights. If slots are unavailable it falls back to `SolidMaterial` with the built-in materials; if the write fails, blocks turn visible and colliding again (old cube look).
  - `carveMountainVoxel(ix, k, iz)` removes the block's voxel with `Terrain:FillBlock(..., Enum.Material.Air)` from `breakBlock`, so pickaxes, power tools and all three rigs carve the smooth rock.
  - `addNuggets` now takes the top-block flag and surface height so top-block ore nuggets sit on the real smooth surface rather than the top of the invisible box.
  - `onMine` patch loop: pickaxes use a disc from `Shared.discAreaOffsets(Shared.pickaxeAreaRadius(profile.PickTier, info.K / (Peak - 1)))`; power tools use `Shared.squareAreaOffsets(toolDef.AreaRadius)` exactly as before (damage and backpacks unchanged).
- `Client.client.luau`:
  - The old `Highlight` target indicator was replaced by a local target marker (translucent box Part + `SelectionBox` outline, `CanQuery = false`) because `Highlight` needs a visible mesh; the beat pulse now animates the outline and fill transparency.
  - Pickaxe Workshop rows show `Damage | Swing | Area N blocks at base, M at summit` and the next-grade preview repeats the area.
  - Help card MINE row mentions area mining and the height shrink.
- `MineAMountain.rbxlx` rebuilt (536.6 KB); ForgeGUI project copy re-synced.

**Decisions:**

- Kept the logical block grid (invisible Parts + same attributes) instead of rewriting mining around terrain voxels, so targeting, rewards, ore rolls, contracts, the Heart, relics, power tools and the rigs stay exactly as they were.
- Shrinking is linear in elevation with a floor radius of 1 (a 5-block plus), so the Wooden Pickaxe is always a 5-block plus and every better tier ends up there at the summit.
- Block size 4 (not 5) because Roblox terrain voxels are 4 studs; footprints and heights stay the same in block counts.

**Verified:** `luau-compile --null` exit 0 on all three scripts; stylua check clean; build script verified the embedded scripts byte-for-byte; Terrain API signatures checked against the API dump and docs; Python heightfield simulation verified region alignment, block counts, occupancies, disc counts and shrink tables (details in README Verification). Not playtested in Studio in this pass.

**Next:** open `MineAMountain.rbxlx` in Studio, press F5, check Output for `Mountain built: N blocks, smooth terrain=true`, confirm the smooth mountain look, the box target marker, the carved holes and the pickaxe disc growing per tier and shrinking with height.

## 2027-01-02 - v15: QoL + performance pass (pure-data mountain, batched carving, power-tool rebalance)

**Asked:** resume the unfinished v15 pass: 5 QoL items (swing-area preview, height/summit meter + waypoint arrow, Return to camp button, underground headlamp, 80% backpack warning + Forge area preview), 4 performance items (no per-block Parts/nuggets/lights, batched terrain carving, pooled/capped FX, throttled targeting + near-only glow lights) and a power-tool rebalance so the $20,000 Excavator out-digs the best pickaxe.

**Built (v15):**

- `Shared.luau`:
  - `PowerTools.Excavator` rebalanced: `AreaRadius = 2` (5x5, up to 25 blocks at every height), `Cooldown = 0.12` (was 0.18, 3x3); `Damage` stays 55. `StatsLine` / `Blurb` updated to "5x5 dig (up to 25 blocks)". A Military Grade Diamond Pickaxe (35 dmg, 0.21s) digs 37 blocks at the base and 5 at the summit = 1,762 blocks/s at base; the Excavator digs 25 / 0.12s = 2,083 blocks/s everywhere. Drill, Quake Hammer, Frost Laser, Rock Blaster, pickaxes and the drivable rigs (`Shared.Excavator` etc.) are unchanged.
- `Main.server.luau`:
  - Mountain blocks are now pure data: `blockGrid[cellKey(ix, iz, k)] = { Ore, Hp, MaxHp, Ix, Iz, K }` with `cellKey(ix, iz, k) = (ix + R) + GRID_W * ((iz + R) + GRID_W * k)`. No per-block Parts, ore nugget Parts or glow lights exist (the old v14 hitbox Parts and nuggets are gone; on the normal terrain path only zero per-block instances are created).
  - `buildMountainPayload()` packs the grid into three byte strings (`Ore` = 0/empty or index into `Ores`, `Hp`, `MaxHp`) plus `W, R, Peak, CX, CZ, B, Ores, Version`. New remotes: `MountainData` (RemoteEvent broadcast by `publishMountainData()`), `GetMountainData` (RemoteFunction returning the live payload for joiners) and `ReturnToCamp`.
  - Batched carving: `breakBlock` queues broken cells in `carveQueue`; `flushCarveQueue()` (called once per pickaxe/power-tool swing in `onMine` and once per `rigBite`) groups them per layer and runs one `ReadVoxels` + `WriteVoxelChannels(region, 4, { SolidOccupancy = ... })` per layer so surviving voxels keep their material slots. Falls back to per-block `FillBlock` if the batch call errors. `carveMountainVoxel` is now only that fallback.
  - `MineEvent.OnServerEvent` now takes `(player, ix, iz, k, hitPos)`; `onMine` validates the cell against `blockGrid` + reach (`Config.Reach + 5.0`) and still enforces cooldowns, tool ownership, area offsets (pickaxe disc from `Shared`, power-tool square) and backpack limits. `rigBite` reads the grid with `gridAt` instead of looping Part lists. `breakBlock` / Hit FX carry `Ix, Iz, K, V = mountainVersion` for the client grid sync.
  - `ReturnToCamp` handler: running players only, 25-second per-player cooldown (`returnCampAt`), ejects any rig, teleports to `Shared.Locations.Spawn + (0, 4, -7)` facing the mountain, sends a toast.
  - `generateMountain` keeps the v14 smooth-terrain `WriteVoxelChannels` build; if the write fails it rebuilds the old solid cube fallback from `blockGrid` (`buildFallbackBlocks`, cubes carry `MineBlock = true`).
- `Client.client.luau`:
  - Client grid copy: `M15.applyMountainPayload` loads `Ore/Hp/MaxHp` buffers via `buffer.fromstring` (ignores older `Version`s), `M15.mCellIdx` / `M15.mOreAt` look cells up; `GetMountainData` is invoked on startup and `MountainData` updates are applied live. `handleFX` writes Hit HP and Break removal (bumping `mGridRev`) into the buffers when `data.V == mVersion`.
  - Targeting: `findTarget` raycasts `workspace.Terrain` (or a fallback cube with the `MineBlock` attribute), `M15.hitToCell` nudges the hit point 0.35 studs back along the ray and looks the cell up (with neighbour retries), reach check matches the server. The main loop probes at ~25 Hz (`targetState.nextAt = now + 0.04`) and caches the cell; hold-to-mine sends `(ix, iz, k, hitPos)`.
  - Area preview: pool of ≤48 invisible `CanQuery=false` Parts each with a `SelectionBox` outline (cyan, aimed block white; hidden by setting outline `Transparency = 1`). `M15.swingOffsetsFor(tool, k)` mirrors the server (pickaxe disc with elevation shrink, power-tool square, single target otherwise); `updateTargetPanel` re-outlines only when the aimed cell, tool or `mGridRev` changes, counts live cells via `mOreAt` and shows `$value · Area: N blocks` (or `1 Crystal · Area: N blocks`).
  - Altitude HUD: bottom row of the top-right mountain panel — `Layer X / Y  ·  Zm to summit` (20 studs = 5.6 m, 1 stud = 0.28 m, rounded) + a small rotating arrow driven by `WorldToViewportPoint` toward the summit, or toward the Smelter (amber text `... to Smelter`) when the backpack is full. Hidden outside runs.
  - Headlamp: `M15.updateHeadlamp` keeps one `PointLight` (`MinerHeadlamp`, Range 24, Brightness 1.9, no shadows) on the character's `HumanoidRootPart`, enabled only while running/alive/not driving and some live block exists above the player's column.
  - Return to camp: `RETURN TO CAMP` button bottom-right during runs, mirrors the 25-second cooldown as `CAMP IN Ns`; fires `ReturnToCampEvent`.
  - Bag warning: `oreLabel` now `TextScaled` with a size constraint; `ORE x / y` cyan below 80%, amber flashing `BACKPACK P% FULL  x / y` from 80% plus a one-time toast ("Backpack 80% full - head to the Ore Smelter soon!"), red `BACKPACK FULL` at 100%.
  - Forge preview: `describeStation` Forge branch adds `Next tier: N blocks at base  ·  M at summit` (or `Top tier: ...` at max) using `Shared.discBlockCount` + `Shared.pickaxeAreaRadius`; `stationArea` label shows it (`stationPanel` height 80).
  - FX pooling/budgets: `makeFxHolder` holders in `FXFolder`, 4 round-robin burst rigs, 8 pooled flash lights, 8 pooled shockwave rings, chip pool capped at 40 reused Parts, one dust rig and one smoke rig. Break FX budget ~8 full shows per second (first 8 breaks of a 37-block swing get full FX, the rest a tiny sparkle); Hit bursts capped at one per 30 ms; floating text and break sounds throttled. All other FX kinds (Sell, Upgrade, Crystal/Relic/Heart/Event/Celebrate/Banner) preserved.
  - Help card UPGRADE row updated to mention the Forge swing-area preview and `Excavator 5x5 dig`.
  - Because the chunk sits at Luau's 200-local limit, new state and helpers are globals / fields of the global `M15` table (table functions are still closures over `player`, `Config`, `Shared`, `COLORS`, `layoutCamera`, so they see the chunk locals). `resolveMineable` was removed.

**Decisions / bugs caught in this pass:**

- Chose pure-data `blockGrid` + packed byte payload over keeping v14's invisible hitbox Parts: zero per-block instances, client targeting/HP/preview read one buffer copy, terrain itself is the mountain.
- Batched carve writes only `SolidOccupancy` per layer, never `SolidMaterialIndex`, so surviving voxels keep their custom tinted slots.
- Rebalance keeps the Excavator's 55 damage and cuts its cooldown to 0.12s while widening it to 5x5 (208 blocks/s everywhere), so it beats the best pickaxe (176 blocks/s at the base, shrinking to ~24 blocks/s at the summit) even on soft rock. The drivable Excavator rig deliberately keeps its 9-block / 0.18s bite (an earlier draft changed it and was reverted).
- Global functions at file scope cannot see the chunk's locals: converting the v15 helpers to `M15.*` fields fixed `player`/`Config`/`COLORS`/`layoutCamera` being nil at runtime; `makeFxHolder` got a global `FXFolder` alias for the same reason.
- `Part` has no `Visible` property (and `SelectionBox` has no `Visible`): area-preview slots are hidden by setting the outline's `Transparency` to 1.
- `Terrain:WriteVoxelChannels` channel names (`SolidOccupancy`, `SolidMaterial`, `SolidMaterialIndex`) re-checked against the Roblox creator docs.

**Verified:** `luau-compile --null` exit 0 on all three scripts; `stylua --check` exit 0 on LF copies; `python build/build_rbxlx.py` rebuilt `MineAMountain.rbxlx` and verified the embedded scripts byte-for-byte. Not playtested in Roblox Studio in this pass.

**Next:** F5 playtest in Studio: terrain build still prints `smooth terrain=true`, swinging outlines the whole patch and carves it in a single hitch, the Return to camp button teleports with a 25s countdown, headlamp in tunnels, 80% bag warning + Smelter arrow, Forge preview line, Excavator power tool 5x5 at 0.12s.

## 2027-01-02 - v15.1: Bigger mountains (about 50% more blocks)

**Asked:** "ok now because its less laggy and can handle more can you make it abit bigger" - enlarge the mountains now that v15 removed per-block Parts and batches carving.

**Built (v15.1):**

- `Shared.luau` (the only script that needed changing - v15 already derives everything else from the mountain definition):
  - `Config` defaults now match Verdant: `GridRadius` 18 -> 21, `PeakHeight` 32 -> 37, `CenterZ` -22 -> -34, `HeartLayer` 17 -> 20; `Locations.Summit` `(2, 131, -22)` -> `(2, 151, -34)`; depth-hardness comment (36 deep = +22 HP = 26 HP Stone).
  - `Shared.Mountains`: Verdant R 18 -> 21, Peak 32 -> 37, CZ -22 -> -34, Heart 17 -> 20; Crimson 20 -> 23, 35 -> 40, -30 -> -42, 18 -> 21; Frostspire 21 -> 24, 38 -> 44, -34 -> -46, 20 -> 23; Emberforge 22 -> 25, 41 -> 47, -38 -> -50, 22 -> 25.
  - Every `CenterZ` keeps `CenterZ + GridRadius * BlockSize + BlockSize / 2 = 52`, so the front face still meets the trail at `z = 52` and `CenterZ - 2` stays a multiple of 4 for terrain alignment.
- Text-only follow-ups in `Shared.luau`: the Drill power tool's Workshop line no longer claims "One-hits the 60-HP Heart" (now "One-hits normal blocks" / "one-shots any normal block (and early Hearts)") because Hearts are now 61 / 74 / 91 / 112 HP; `Main.server.luau`'s header comment now says roughly 21,000 blocks on Verdant Peak (about 38,000 on Emberforge).
- No logic edits were needed in `Main.server.luau` or `Client.client.luau`: the terrain region, packed payload and client grid, raycast targeting, swing-area preview, altitude HUD, summit dais, arena walls, valley hills and rig world bounds already read `R`, `Peak` and `CZ`. The rig bite/obstacle scan windows are fixed at ±18 studs around the rig and clamp to the live `R`. The rig arena limits example in the README was refreshed to the live values (Verdant x -88..88 / z -138..110, Emberforge x -104..104 / z -170..110).
- `README.md`: updated block-count range, size section (`How big is the mountain now? (v15.1)`), hardness/Heart examples, hits table, 37-layer pickaxe area table, mountain table, new v15.1 section, status and next steps. Marked the older v14 notes as historical where v15/v15.1 changed them.
- `MineAMountain.rbxlx` rebuilt (560.2 KB); local ForgeGUI project copy re-synced.

**Size results:**

| Mountain | R | Footprint | Height | Heart layer | Terrain cells | Simulated blocks | Packed string |
|---|---:|---|---:|---:|---:|---:|---:|
| Verdant Peak | 21 | 43 x 43 | 37 (148 studs) | 20 | 68,413 | ~21,350 | ~67 KB |
| Crimson Mesa | 23 | 47 x 47 | 40 (160 studs) | 21 | 88,360 | ~27,600 | ~86 KB |
| Frostspire | 24 | 49 x 49 | 44 (176 studs) | 23 | 105,644 | ~33,000 | ~103 KB |
| Emberforge | 25 | 51 x 51 | 47 (188 studs) | 25 | 122,247 | ~38,200 | ~119 KB |

- Heart HP is now 61 / 74 / 91 / 112 (was 60 on Verdant).
- Terrain regions (4-stud aligned): Verdant x -84..88, z -120..52, y 0..148; Emberforge x -100..104, z -152..52, y 0..188. All four still end at z = 52 in front.
- The largest packed payload is 122,247 bytes per string (about 358 KB for all three on Emberforge), still below the ~200 KB single-string limit people report for remotes.

**Decisions:** Grew all four mountains by +3 radius blocks and +5-6 height layers so the whole progression stays consistent and each mountain keeps its identity. Fixed the front face at `z = 52` so the extra size grows sideways and backwards without moving camp, trail, smelter or lobby. Heart layers moved up to stay near 55% of the taller peak. Hardness/payout did not need retuning because elevation is normalised 0..1; deeper columns simply add a few HP (deepest Verdant Stone 26 HP).

**Verified:** `luau-compile --null` exit 0 on all three scripts; `stylua --check` exit 0 on LF copies; `python build/build_rbxlx.py` rebuilt `MineAMountain.rbxlx` (560.2 KB) and verified the embedded scripts byte-for-byte; Python heightfield simulation confirmed all four terrain regions stay 4-stud aligned, all end at z = 52, block counts and cell/payload sizes match the README table, top-block occupancies stay in 0.02..1, and each Heart column has `h = Peak` with `HeartLayer < Peak`. Not playtested in Roblox Studio in this pass.

**Next:** F5 in Studio with the bigger mountains: check the terrain build time and frame rate, Output `Mountain built: ~21,300 blocks, smooth terrain=true` on Verdant, the payload arriving on join, the taller summit dais/flag, Heart at layer 20 on Verdant, and the HUD showing `Layer X / 37` and the wider swing patches.
