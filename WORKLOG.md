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
