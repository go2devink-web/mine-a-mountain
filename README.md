# Mine a Mountain

A complete, self-contained Roblox mining game: **meet in the lobby, roll the Mystery Case with Cash, pick a 30, 20 or 15-minute run, dig into a giant voxel mountain for Coins where stone gets tougher the higher or deeper you go, spend Coins at the camp Forge and stations, then bank your leftover Coins as Cash and spend it in the lobby Pickaxe Workshop to turn any pickaxe tier Reinforced, then Military Grade - or save up for the endgame Excavator and Drill power tools that beat every pickaxe.**

On top of every run you earn **Pass XP** for a 24-tier **Miner Pass**, claim a **daily login reward** that builds a 7-day streak, and complete **three daily contracts** for bonus Cash and Pass XP - tuned so the main progression takes about 30-60 minutes and maxing everything spans a couple of days.

Since v7 you can hop into the **drivable Excavator** parked in its bay beside camp and push its bucket into the mountain; since v8 a **Giant Drill truck** is parked right next to it - drive it at the rock while **holding left click** and a huge chunk of stone breaks in the direction you're driving; since v9 rare blue **Crystals** hide inside the mountain, fly to your wallet when found, and buy permanent upgrades on the **Crystal Skill Tree** in the lobby; and since v11 there are **four progressively bigger, taller, tougher and richer mountains** - each with its own look, new ores and a hidden **Relic**, with new tools and gear earned from their Mountain Hearts. Since v12 the workshop also sells a **Rock Blaster** (a slow, heavy 5x5 blast launcher that one-shots anything) and a drivable **Mole Tank** that ploughs its own trench through the mountain; and since v13 **random events** fire every 1-2 minutes during a run (Gold Rush, Ore Frenzy, Swift Swing, Deep Charge, Crystal Shower), each with a countdown shown in a small pill right under the run timer. Since v13.3 the giant hovering sign cards are gone (the **Boots Stand** and the three camp vehicles show just their names on top), pressing **E** at a vehicle opens a shop menu with its price and description, the lobby has a **Mountains** side menu (tab or **M** key), and the top-right help button reads **How to play**. Since v13.4 there is also a **How to play** kiosk right beside the lobby board: walk up and press **E** (or just press **E** in the open lobby when no prompt is in reach) to open the how-to-play card. Since v14 the mountain is **smooth Roblox Terrain** instead of stacked cubes, and every pickaxe **mines an area**: a small patch for the Wooden Pickaxe that grows with every better tier - and shrinks the higher up the mountain you dig, so even a Diamond Pickaxe is back down to a tight plus at the summit. Since v15 the mountain is **pure data** (no per-block Parts, nuggets or lights) and a swing carves the terrain in **one batched write**, with a **swing-area preview** outlining every block a swing hits, a **height / summit meter with a waypoint arrow**, a **Return to camp** button, an **underground headlamp**, **80%-full backpack warnings**, a **Forge swing-area preview**, and a rebalanced **Excavator** power tool (5x5, 0.12s swing). Since v15.1 the four mountains are about 50% bigger in every direction (Verdant Peak 43 x 43 x 37 blocks, Emberforge 51 x 51 x 47) with deeper Heart layers, made possible by the v15 performance work.

Zero external assets. Every ore nugget, tree, cloud, building, lobby crate, pickaxe, particle and pixel of HUD is built from Luau code at run time - and the smooth mountain itself is painted voxel-by-voxel into Roblox Terrain when the world loads.

![status](https://img.shields.io/badge/status-playable%20v15.1-ffbe50)
![engine](https://img.shields.io/badge/engine-Roblox-6ee1ff)
![players](https://img.shields.io/badge/players-1%2B%20co--op-78eb96)

---

## Play it right now (no coding)

1. Download **[MineAMountain.rbxlx](MineAMountain.rbxlx)** from this repo.
2. Double-click it. Roblox Studio opens with the whole game inside.
3. Press **F5** (or click Play). The middle of the screen names each build stage while the world is created (**GETTING READY** → **BUILDING THE VALLEY** → **BUILDING THE CAMP** → **BUILDING THE LOBBY AND VEHICLES** → **BUILDING THE MOUNTAIN... N%**), then the **How to play** card appears - click **LET'S DIG**.

> Fixed in v13.2: the world used to stop building on the first stage because the lighting setup wrote a plugin-only property (`PrioritizeLightingQuality`). That line is gone, so the full mountain now builds normally.

You start in the lobby with **Cash**. Two stations flank the path from the spawn pad to the difficulty pads:

- **Right:** the glowing purple **Mystery Case** circle - step in to roll with Cash.
- **Left:** the **Pickaxe Workshop** anvil - use its prompt (or the **PICKAXES** HUD button) to spend Cash on permanent pickaxe grades and the endgame **Excavator**, **Drill** and **Rock Blaster**. The earned **Quake Hammer**, **Frost Laser** and **Ember Core** also show up there once unlocked.
- **Straight ahead:** the three colored difficulty pads that start a run.
- **Mountains side menu (lobby only):** click the **MOUNTAINS [M]** tab on the left edge of the screen or press **M** to open it. It lists all four mountains with their tagline, LOCKED / UNLOCKED / SELECTED state and a Select button for the ones you have unlocked. Pick a new mountain from the four **Mountain Stones** around the spawn pad and shrine too - the chosen stone's orb glows brighter, and the stones themselves never show floating text. The selected mountain is shared by the whole server for the next run.

> A `.rbxlx` file is a Roblox **place** - the same kind of file Studio saves. The whole world, lobby, mountain, HUD, pickaxe, and game logic live inside it. Nothing else needs installing or importing.

---

## Two currencies: lobby Cash vs mountain Coins

This is the core of the economy:

| | **Cash** (lobby) | **Coins** (mountain / run) |
|---|---|---|
| **Where it lives** | Permanent lobby wallet (`leaderstats.Cash`) | Per-run wallet (`leaderstats.Coins`) |
| **How you get it** | Unspent Coins are banked 1:1 as Cash when a run ends at Results, plus the flat clear bonus and Mystery Case Cash rewards | Selling ore at the Smelter, the end-of-run backpack auto-sell, and the summit (+150 Coins) |
| **What it buys** | **Mystery Case** rolls ($150 Cash), **Pickaxe Workshop** permanent grades (Reinforced / Military Grade) | **Mountain Forge** temporary pickaxe tiers, **Backpack Tent**, **Boots Stand** |
| **When it resets** | Never (saved) | Every run starts at 0 Coins; anything unspent is banked as Cash at Results |

- The top-left wallet shows **CASH** (Gold label) in the lobby/Results and **COINS** (green label) while a run is **Running**.
- In the mountain you can spend Coins to get stronger *right now*, but every Coin spent is a Coin that will not be banked as Cash at Results.
- When the run ends, your backpack is auto-sold into Coins, leftover Coins become Cash 1:1, and a cleared mountain adds a flat **+$500 Cash** bonus.
- The Results screen shows the full story: Coins earned, Coins spent on mountain upgrades, backpack auto-sell, Coins banked as Cash, clear bonus, and the **Cash earned this run** headline.
- Leaving mid-run also banks your unspent Coins before saving (no lost progress from a disconnect).

Leaderstats shown in the Roblox player list: **Cash**, **Coins**, **Ore** (current backpack count) and **Summits**.

---

## The round loop

| Phase | What happens |
|---|---|
| **Lobby** | You spawn at `(0, 206)` with Cash. Roll the Mystery Case on the right, upgrade permanent pickaxe grades at the Workshop on the left, then press a difficulty pad prompt. |
| **Get ready** (5s) | Everyone is teleported to the arena camp. The timer pill counts down `GET READY 0:05`. Every run starts with **0 Coins** and the **Wooden** pickaxe tier (using whatever permanent grade you have for Wooden). |
| **Run** | Timer counts down from **30:00 (Easy)**, **20:00 (Medium)** or **15:00 (Hard)**. Sell ore for Coins, spend them at the Forge/Backpack Tent/Boots Stand, climb the summit, hunt the Mountain Heart. |
| **Results** | When the timer hits zero - or the mountain is 100% cleared early - mining stops, your backpack auto-sells into Coins, spent Coins stay spent, unspent Coins are banked as Cash, any clear bonus Cash is paid, and the results card appears. |
| **Back to lobby** | Click **COLLECT & RETURN TO LOBBY** (or wait 12 seconds). Everyone returns to the lobby, temporary Forge tiers reset to Wooden, a fresh mountain grows, and the next run can start. |

**Carries over:** Cash, permanent grades for each pickaxe tier, owned Power Tools (Excavator and Drill), Backpack and Boots tiers, summit count, lifetime stats, unused Lucky Charms and Time Boosts.

**Resets every run:** mountain layout and Heart, backpack contents, Coins (banked as Cash), temporary pickaxe tier (back to Wooden with its permanent grade), summit claim for that mountain, run counters.

Players joining during Starting or Running are teleported straight to the arena camp, start at tier 1 Wooden with 0 Coins and are included in that run's Results.

---

## Controls

| Action | Desktop | Phone / tablet | Gamepad |
|---|---|---|---|
| **Mine** | Hold left click on a mountain block | Aim with the center dot, then hold the **MINE** button | Hold **X** or **R2** while looking at a block |
| **Sell ore** | Walk within 15 studs of the **Ore Smelter** at camp - sells automatically for Coins | Same | Same |
| **Use a mountain station** | Press **E** at the station prompt | Tap the on-screen prompt | Press **X** at the prompt |
| **Open Pickaxe Workshop** | **PICKAXES** button (top-right) or the Workshop prompt in the lobby | Tap **PICKAXES** or the Workshop prompt | Workshop prompt in the lobby |
| **Open Miner Pass** | **MINER PASS** button (top-right) or the **Pass Mini** bar under the wallet | Tap **MINER PASS** or the Pass Mini bar | Mini bar / MINER PASS button |
| **Open Skill Tree** | **SKILLS** button (top-right) or the **Crystal Shrine** prompt at `(-6, 1, 197)` in the lobby | Tap **SKILLS** or the Shrine prompt | Shrine prompt |
| **How to play** | **How to play** button (top-right), or press **E** at the **How to play** kiosk beside the lobby board. Pressing **E** in the open lobby (no prompt in reach) also opens it | Tap **How to play** or the kiosk prompt | Tap **How to play** or press **X** at the kiosk prompt |
| **Choose a mountain** | **MOUNTAINS [M]** tab on the left edge in the lobby, or press **M** | Tap the **MOUNTAINS** tab | Tap the **MOUNTAINS** tab |
| **Open a vehicle menu** | Walk to the Excavator, Giant Drill or Mole Tank bay and press **E** at it - the card shows its name, price and description, with **BUY** (lobby Cash) or **DRIVE** once owned | Tap the prompt at the rig to open the same menu, then tap **BUY** / **DRIVE** | Press **X** at the rig prompt |
| **Drive the Excavator** | In a run, press **E** at the Excavator bay and choose **DRIVE** in its menu. **W/S** drive forward/reverse, **A/D** steer. Push the bucket into the mountain to dig. **E** or **EXIT EXCAVATOR** hops out | Open the menu at the cab, tap **DRIVE**, use the on-screen vehicle thumbstick to drive, tap **EXIT EXCAVATOR** to hop out | Open the menu, left stick drives, **B** or **EXIT EXCAVATOR** hops out |
| **Drive the Giant Drill** | In a run, press **E** at the Giant Drill bay and choose **DRIVE**. **W/S** drive, **A/D** steer, and **HOLD LEFT CLICK** while facing/driving into the rock to make the drill bore a huge chunk. **E** or **EXIT DRILL** hops out | Open the menu, tap **DRIVE**, use the vehicle thumbstick, **HOLD the MINE button** to drill, tap **EXIT DRILL** to hop out | Open the menu, left stick drives, **HOLD X / R2** to drill, **B** hops out |
| **Drive the Mole Tank** | In a run, press **E** at the Mole Tank bay and choose **DRIVE**. **W/S** drive, **A/D** steer; the plough digs whenever you push forward. **E** or **EXIT MOLE TANK** hops out | Open the menu, tap **DRIVE**, use the vehicle thumbstick, tap **EXIT MOLE TANK** to hop out | Open the menu, left stick drives, **B** hops out |
| **Roll Mystery Case** | Step into the glowing circle on the right side of the lobby | Same | Same |
| **Start a run** | Press **E** at a difficulty pad prompt | Tap the prompt | Press **X** at the pad prompt |
| **Switch tools** | Click a tool in the Roblox hotbar or press its number key | Tap the tool in the hotbar | Use the hotbar |

**Your hotbar:** the Pickaxe is always in the hotbar (auto-equipped); once bought, the **Excavator** and **Drill** sit next to it in the hotbar and can be switched to at any time. Only one tool is held at once. The HUD tool label always names the tool you are holding.

The PICKAXES button and Workshop only work while you are physically in the lobby (Lobby phase, or Results once you have returned to the lobby). Trying to open upgrades in the mountain tells you the Workshop is in the lobby; at the mountain you use the Forge and camp stations with Coins instead. Power Tools themselves can be used during any run once bought.

---

## Difficulty and rewards

| Difficulty pad | Timer | Coins multiplier | Notes |
|---|---|---|---|
| **EASY** (green pad) | 30:00 | 1.0x | Longest run, relaxed pace |
| **MEDIUM** (gold pad) | 20:00 | 1.25x | Shorter run, 1.25x Coins from ore |
| **HARD** (red pad) | 15:00 | 1.6x | Fast run, 1.6x Coins from ore |

- The **Coins multiplier** applies to ore sold at the Smelter and to ore auto-sold when a run ends, including the Mountain Heart.
- **Summit reward:** +150 Coins (flat, once per player per run) - banked as Cash at Results along with everything else.
- **Clear bonus:** +$500 **Cash** (flat) to every participant if the mountain is 100% cleared before time runs out; clearing ends the run immediately and goes to Results.
- **Results headline "Cash earned this run"** = unspent Coins banked + any clear bonus Cash.
- Whoever presses the difficulty pad is the **starter**; only that player's Time Boosts are consumed and added to the run timer. All players on the server share that run and timer.

---

## Lobby Mystery Case

Step into the glowing purple circle at `(17, 1, 194)` (right side of the lobby) and the gold-lidded crate opens the **MYSTERY CASE** UI. Step out or press **X** to close it. Each roll costs **$150 Cash** and gives one reward:

| Roll result | Chance | What you get |
|---|---:|---|
| **Cash** | 40% | +$200 lobby Cash (net +$50) |
| **More Cash** | 27% | +$500 lobby Cash (net +$350) |
| **A Lot of Cash** | 13% | +$1,500 lobby Cash (net +$1,350) |
| **Lucky Charm** | 12% | Next run: +25% Coins from ore per charm (charms stack) |
| **Time Boost** | 8% | Next run you start: +60 seconds on the timer per boost (boosts stack) |

- **Lucky Charm** is consumed automatically when you enter a run (every participant's charms). 2 charms = +50% Coins from ore that run. The timer pill shows `Lucky +50%` and the Results breakdown lists the bonus.
- **Time Boost** is consumed only when you are the player who starts the run. 2 boosts = a Hard run starts at 17:00 instead of 15:00. If someone else starts, your Time Boosts stay saved for the next run you start.
- Rolling spends lobby Cash only; the case never takes you below $0.
- The UI shows your Cash, roll button, owned charms/boosts, all five rewards with odds, and an animated result banner (the case crate wiggles, particles burst, crate lid opens/closes).

---

## Upgrades

There are two separate pickaxe systems - one for Cash in the lobby, one for Coins in the mountain - plus permanent endgame Power Tools bought with lobby Cash in the same Workshop.

### 1. Lobby Pickaxe Workshop - permanent grades, bought with Cash

Open it with the **PICKAXES** HUD button or the Workshop prompt at `(-17, 1, 194)` (left side of the lobby).

- The menu lists **all six pickaxe tiers** (Wooden, Stone, Iron, Gold, Crystal, Diamond) with their current permanent grade: **Regular -> Reinforced -> Military Grade**.
- You choose whichever tier you want to upgrade. Costs are paid in **Cash**, only in the lobby.
- **Every run starts on the Wooden tier**, so your permanent Wooden grade helps immediately every run. Your permanent Stone grade applies whenever you buy the temporary Stone tier at the mountain Forge during a run, and so on through Diamond.
- There is no unlocking or equipping in the Workshop - each tier simply carries its own permanent grade into every run where you reach it.
- Grades affect **Damage** and **swing cooldown** (they never change how big an area the pickaxe digs - that comes from the tier itself):

| Pickaxe tier | Regular (base) | Reinforced: cost -> damage / swing | Military Grade: cost -> damage / swing | Area per swing (v14) |
|---|---|---|---:|---|
| Wooden | 1 dmg / 0.42s | **$60** -> 2 dmg / 0.38s | **$180** -> 3 dmg / 0.33s | 5-block plus at the base, 5 at the summit |
| Stone | 2 dmg / 0.40s | **$150** -> 3 dmg / 0.36s | **$400** -> 5 dmg / 0.31s | 9-block disc at the base, 5 at the summit |
| Iron | 4 dmg / 0.36s | **$450** -> 6 dmg / 0.32s | **$1,100** -> 10 dmg / 0.28s | 13-block disc at the base, 5 at the summit |
| Gold | 6 dmg / 0.33s | **$1,100** -> 9 dmg / 0.30s | **$2,500** -> 15 dmg / 0.26s | 21-block disc at the base, 5 at the summit |
| Crystal | 9 dmg / 0.30s | **$2,400** -> 14 dmg / 0.27s | **$5,500** -> 23 dmg / 0.23s | 29-block disc at the base, 5 at the summit |
| Diamond | 14 dmg / 0.27s | **$5,000** -> 21 dmg / 0.24s | **$11,000** -> 35 dmg / 0.21s | 37-block disc at the base, 5 at the summit |

- **Area mining (v14):** one swing breaks (or damages) every block of a patch on the layer you are aiming at - a disc centred on the target block, nearest first. Better tiers dig wider; every tier shrinks smoothly as you climb and is down to a 5-block plus on the summit layer (see the v14 section below for the exact height curve).

- Full grade table: **$9,160 Cash** for all six Reinforced grades + **$20,680 Cash** for all six Military Grade upgrades = **$29,840 Cash** total.
- **Names:** Regular keeps the plain name (`Wooden Pickaxe`); first upgrade is `<Tier> Reinforced Pickaxe` (`Stone Reinforced Pickaxe`, `Wooden Reinforced Pickaxe`); final is `Military Grade <Tier> Pickaxe` (`Military Grade Stone Pickaxe`, etc.).
- **Looks:** Reinforced brightens the head and adds a steel reinforcement collar. Military Grade switches the handle to dark tactical metal, tints the head and adds an olive brace, a top-mounted sight with a glowing lens, and a gold rank stripe on the grip. The Grip band takes the tier colour.

### 2. Mountain Pickaxe Forge - temporary tiers, bought with Coins

At camp (`-14, 0, 80`) during a run. Press its prompt to buy the next regular tier in order with mountain **Coins**:

| Temporary tier | Forge cost (Coins) | Notes |
|---|---:|---|
| Wooden | Free - every run starts here | Uses your permanent Wooden grade |
| Stone | 100 | Uses your permanent Stone grade |
| Iron | 300 | Uses your permanent Iron grade |
| Gold | 750 | Uses your permanent Gold grade |
| Crystal | 1,600 | Uses your permanent Crystal grade |
| Diamond | 3,500 | Uses your permanent Diamond grade |

- These tiers are **temporary**: every tier resets to Wooden (with its permanent grade) when the run ends and you return to the lobby.
- Forge upgrades use **Coins only**; the Workshop is locked while you are in the mountain.
- If your permanent Stone grade is Military Grade, the moment you buy the temporary Stone tier for 100 Coins in a run you receive the **Military Grade Stone Pickaxe** (5 damage, 0.31s swing). If Stone is still Regular, you get the Regular Stone Pickaxe.
- This is why every grade in the Workshop matters: upgrading Wooden helps from second zero of every run; upgrading Diamond matters when you can afford the 3,500-Coin Diamond tier late in a run.

### 3. Endgame Power Tools - permanent, bought with lobby Cash

Below the six pickaxe rows, the same **Pickaxe Workshop** menu has two Power Tool cards. They cost lobby **Cash**, are bought once, and then live in your hotbar next to your Pickaxe on every run.

| Power Tool | Price (Cash) | Damage | Swing | How it digs |
|---|---:|---:|---:|---|
| **Excavator** | $20,000 | 55 | 0.12s | Breaks a **5x5 patch** on the target's height layer in one swing - up to 25 blocks, at every height (it never shrinks as you climb). A block that would overflow your backpack is skipped. |
| **Drill** | $25,000 | 90 | 0.10s | Rapid single-target - one hit breaks any normal block and **one-shots the Verdant Peak (61 HP) and Crimson Mesa (74 HP) Mountain Hearts** (Frostspire 91 HP and Emberforge 112 HP take two hits). |

Why they beat the best pickaxe (Military Grade Diamond = 35 damage, 0.21s swing, 37-block disc at the base that shrinks to 5 blocks at the summit):

| Tool | Damage | Swing | Blocks per swing |
|---|---:|---:|---:|
| Military Grade Diamond Pickaxe (best pickaxe) | 35 | 0.21s | **37 at the base**, shrinking to **5 at the summit** (an area disc; 1,762 blocks/s at the base on soft rock) |
| **Excavator** (v15 rebalance) | **55** (higher than 35) | **0.12s** (faster than 0.21s) | **up to 25 (5x5) at every height** - 2,083 blocks/s on soft rock, so it out-dig the best pickaxe even at the base and never shrinks as you climb |
| **Drill** | **90** (higher than 35) | **0.10s** (faster than 0.21s) | 1 - and one-shots normal blocks plus the Verdant (61 HP) and Crimson (74 HP) Hearts |

- **Permanent and saved:** bought once with Cash, kept forever. They survive Results, lobby death/respawns, rejoin, and pickaxe Forge upgrades.
- **Hotbar:** your Pickaxe is always in the Roblox hotbar, and owned Excavator / Drill appear alongside it. Click/tap the tool or press its hotbar number key to switch; only one tool is held at once. After a respawn the Pickaxe is equipped first and owned Power Tools wait in the Backpack.
- **Independent of pickaxe tiers and grades:** the Forge only changes your Pickaxe's temporary tier; resetting that pickaxe to Wooden at Results never touches your Excavator or Drill. Pickaxe grades do not change Power Tool damage.
- **Workshop cards:** `BUY - $20,000 CASH` / `BUY - $25,000 CASH` (gold when affordable, muted when short), then `OWNED - IN YOUR HOTBAR` with the button disabled. Buying one equips it immediately and moves your Pickaxe to the Backpack.
- **Cost for both:** $45,000 Cash. If you cannot afford one, the Workshop tells you exactly how much Cash you are short and takes nothing.
- **Models:** the Excavator is a yellow handheld digger rig with an amber motor, dark cab with glowing cab glass, forward arm, wide steel-orange bucket with a hazard lip and a neon stripe. The Drill is a heavy yellow motordrill with dark back, metal chuck, glowing cyan bit + tip, side stripes and a headlight. Both swing with the same hand animation as the pickaxe.

### Backpack Tent - paid in Coins, permanent

At camp (`-24, 0, 92`). Bought with mountain Coins during a run, kept forever.

| Backpack | Coin cost | Ore capacity |
|---|---:|---:|
| Canvas Backpack | Free (starting bag) | 30 |
| Leather Pack | 100 | 50 |
| Miner's Pack | 250 | 85 |
| Expedition Pack | 550 | 130 |
| Titan Pack | 1,200 | 220 |

### Boots Stand - paid in Coins, permanent

At camp (`24, 0, 92`). Bought with mountain Coins during a run, kept forever.

| Boots | Coin cost | Walk speed | Jump power |
|---|---:|---:|---:|
| Hiking Boots | Free (starting boots) | 16 | 66 |
| Climber's Boots | 120 | 20 | 70 |
| Summit Boots | 300 | 24 | 74 |
| Skyrunner Boots | 650 | 29 | 79 |

Regular Roblox jump power is 50 (about a 6-stud jump). Hiking Boots' 66 gives about an 11-stud jump, which clears the mountain's 5-stud voxel steps and its 10-stud terraces comfortably.

---

## Drivable Excavator (v7)

Besides the hand-held Excavator power tool in the hotbar, a real full-size **drivable Excavator** is parked in the **EXCAVATOR BAY** at `(40, 0, 88)` - on the right side of the arena camp, just past the Boots Stand. Since v13.3 it is bought once with lobby Cash for **$12,000**; see the v13.3 section for the shop menu.

- **Getting in (owned):** walk up to the cab and press **E** at the rig (tap it on a phone) to open its menu, then choose **DRIVE** during a run. Only one driver at a time - anyone else sees "Someone is already driving the Excavator!". Pressing **E** while seated hops you back out.
- **Driving:** standard Roblox vehicle-seat controls, so it works on every device:
  - **W / S** drive forward (17 studs/s) and reverse (11 studs/s) along the tracks.
  - **A / D** spin the whole rig left / right (70 degrees/s, a tracked tank turn - you can turn on the spot, and steering also curves while driving).
  - **Phone:** the on-screen vehicle thumbstick drives and steers. **Gamepad:** left stick drives and steers, **B** hops out.
- **Bucket digging:** push forward into the mountain and the bucket bites blocks out of the way every **0.18s**:
  - each bite deals **55 damage** (the same as the Excavator power tool) to up to **9 blocks** whose 5-stud cubes overlap the bucket zone in front of the rig, at ground height (block layers 0 and 1).
  - That carves a clean **15-stud-wide, 10-stud-tall tunnel** (three block columns across, two layers high), so the rig fits through what it digs. Blocks above (layer 2+) are left alone, and the Mountain Heart takes two or more bites (61 HP on Verdant Peak).
  - Every block breaks through the normal mining code: the ore lands in the **driver's** backpack, counts toward Pass XP and daily contracts (blocks, Gold, Diamond, Heart...), and pops the usual break effects.
  - Driving back within 15 studs of the **Ore Smelter** still auto-sells your backpack - sitting in the cab counts as standing there.
  - If your backpack is full, the bucket stops, the rig stops against the wall, and you get a "Backpack full! Drive back to the Ore Smelter to sell." warning.
  - The rig cannot drive through unbroken mountain blocks, the camp buildings (Smelter, Forge, Backpack Tent, Boots Stand, campfire) or outside the arena. The arena limits grow with the mountain: `x` -88..88 and `z` -138..110 on Verdant Peak, up to `x` -104..104 and `z` -170..110 on Emberforge.
- **Getting out:** press **E** at the prompt again, click the gold **EXIT EXCAVATOR** button that appears on the HUD while driving, press **B** on a gamepad, or jump. When the run ends, the driver is hopped out beside the rig and the Excavator returns to its bay.
- **HUD while driving:** the bottom hint pill switches to the driving controls, the block target highlight and hold-to-mine pauses (the bucket digs for you), and **EXIT EXCAVATOR** shows above the hint pill.
- **How it moves:** the rig is one anchored Model with a `VehicleSeat` (no loose physics parts), slid and turned by the server every frame from the seat's `ThrottleFloat` / `SteerFloat` input. It cannot flip, tip over or get flung, and it resets to the bay at the start and end of every run.
- **Model:** a yellow tracked excavator about 15 studs wide and 13 studs long - two rubber tracks with fenders, road wheels and rear sprockets, yellow chassis and engine house with vents, exhaust stack, hazard stripe and counterweight, an open-sided cab with glass, roof, lamps and beacon, a boom + stick with hydraulic cylinders, and a wide orange bucket with a steel lip and four teeth. The bay has a slate slab with painted gold guide lines and an **EXCAVATOR BAY** signpost.

Tuning lives in `Shared.Excavator` in [`src/ReplicatedStorage/Shared.luau`](src/ReplicatedStorage/Shared.luau) (speeds, turn rate, dig damage / cooldown / bite zone, parking spot, arena limits).

---

## Giant Drill (v8)

Next to the Excavator bay is a second painted bay at `(60, 0, 88)` with a **Giant Drill**: a yellow truck with four wheels, an open-sided cab and a huge spinning drill bit mounted on its nose. Since v13.3 it is bought once with lobby Cash for **$20,000**; see the v13.3 section for the shop menu.

- **Getting in (owned):** press **E** at the rig (tap on phones) to open its menu, then choose **DRIVE** during a run. One driver at a time; pressing **E** while seated hops you back out.
- **Driving:** the same standard vehicle-seat controls as the Excavator - **W/S** forward (16 studs/s) / reverse (10 studs/s), **A/D** spin the truck on the spot (80 degrees/s). Phone thumbstick or gamepad left stick also work.
- **Half manual drilling - this is the big one:**
  - Driving moves the truck, but the drill only bores while you **HOLD the mining trigger**: **left click** on desktop, the **MINE** button on phones, **X / R2** on gamepad.
  - While you hold it, every **0.22s** the bit chews a **large chunk** in the direction you're driving: every block whose cube overlaps the bite zone in front of the nose takes **90 damage** (one bite breaks any normal block - Verdant's 61-HP Mountain Heart pops in one bite too, later Hearts take more), up to **18 blocks per bite**, nearest first.
  - The bore is **3 block columns wide and 3 layers tall** - a 15 x 15-stud tunnel, big enough to drive the whole truck through. Blocks above (layer 3+) are left alone, and the columns outside the bore stay put, so you carve a clean giant tunnel.
  - Release the trigger and the drill instantly stops boring - but you can keep driving. The trigger state is re-sent by the client every half second, so a dropped or stuck input can never leave the drill running on its own.
  - Broken blocks go through the normal mining code: ore into the **driver's** backpack, +2 Pass XP and daily contract progress per block, the usual break effects. Drive within 15 studs of the **Ore Smelter** to auto-sell while seated.
  - A full backpack stops the bore (with a "Backpack full!" warning) and unbroken blocks still stop the truck - no phasing through the mountain, no digging without the trigger.
- **Getting out:** **E** at the prompt again, the gold **EXIT DRILL** HUD button, gamepad **B**, or jump. The driver is hopped out at run end and both rigs return to their bays.
- **HUD while driving:** the hint pill switches to the drill controls ("HOLD LEFT CLICK to drill"), the block highlight and hold-to-mine pause (the drill bores for you), and **EXIT DRILL** shows above the hint pill. The same button reads **EXIT EXCAVATOR** in the Excavator.
- **How it moves:** same server-driven anchored Model as the Excavator (`VehicleSeat` input, `Model:PivotTo` every frame) - it cannot flip, tip or get flung, and it resets to its bay at the start and end of every run.
- **Model:** yellow truck chassis and side rails, four dark rubber wheels with steel hubs, a steel bumper, cab with glass/roof/posts/beacon, rear engine box with exhaust stack and hazard stripe, and the drill itself - a mounting collar, a long tapering steel bit with yellow spiral blades and a glowing amber tip ring.

Tuning lives in `Shared.DrillRig` (speeds, turn rate, drill damage / cooldown / max blocks, bite zone, layers bored, parking spot, arena limits).

---

## Crystals & the Crystal Skill Tree (v9)

### Crystals - a rare third currency

Blue glowing **Crystals** form inside the mountain (never on the surface). Unlike regular ores they **never enter the backpack**: the moment a crystal block breaks, the crystals **fly from that spot into the top-left wallet** with a pop-and-fly animation.

- The **wallet** sits right below the Cash/Coins wallet. The top wallet keeps its icons now: a **vibrant green money ($) icon** for lobby Cash, **two gold coins stacked** for mountain Coins - and there is still **no Coins wallet in the lobby** (Coins reset every mountain). The crystals wallet has a **blue sharp-crystal diamond icon**, shows the count, and never resets.
- **Rarity:** crystal odds grow with depth and height inside the rock. A normal un-upgraded run of digging finds roughly **3-5 crystals**, so a run buys about **1-2 early upgrades** - not hours of grinding, and not four upgrades in one go. Veins spread them into little pockets, and the block glows blue so you can spot it.
- Each crystal block pays **1 crystal** (more with Prospector's Eye). Breaking one also gives the usual +2 Pass XP and contract progress.

### The Skill Tree - permanent upgrades

Open it with the **SKILLS** button (top-right) or the **Crystal Shrine** at `(-6, 1, 197)` in the lobby - a stone pedestal with a glowing crystal cluster. The tree looks like classic RPG skill trees (Skyrim's constellations, Path of Exile's nodes, Arkham Knight's diamond tiles) re-drawn in the game's own style: a **golden spine with diamond skill nodes branching left and right**.

- **Press a node** to select it: a description of what it does appears in a bar at the **bottom middle** with a red **CANCEL** button and a vibrant green **UPGRADE** button. Press UPGRADE to spend the crystals.
- Every skill upgrades through **roman numerals I, II, III, IV, V**, and **every upgrade costs a different amount of crystals** (from 3 for the cheapest level I up to 50 for Prospector's Eye V). All 10 skills cost 809 crystals in total.
- The ten skills:

| Skill | What each level does |
|---|---:|
| **Swift Boots** I-V | +2 permanent walk speed |
| **Mountain Legs** I-V | +6 permanent jump power |
| **Miner's Rhythm** I-V | -8% pickaxe swing cooldown |
| **Strong Arm** I-V | +12% pickaxe damage |
| **Deep Pockets** I-V | +5 backpack ore slots |
| **Smelter's Favor** I-V | +8% Coins from selling ore |
| **Rig Mechanic** I-V | +6% Excavator & Drill drive speed |
| **Time Keeper** I-V | +30s on runs you start |
| **Prospector's Eye** I-V | +1 crystal per crystal found |
| **Titan Drill** I-V | I = the Giant Drill **bores on its own with no trigger held**; each level beyond also +12% drill damage |

- Skills are saved with your profile, take effect instantly (boots speed and the pickaxe's swing/damage update right away), and stack on top of everything else - the Boots Stand tiers, pickaxe grades, Lucky Charms and Time Boosts.

---

## Blocks, ores and height/depth hardness

Ore odds get richer the higher you go and the deeper inside the mountain a block sits, and ores have a small chance to spread into neighbouring stone to form little veins. Mountains are **about 21,000 to 38,000 blocks** big (Verdant Peak is the smallest, Emberforge the biggest) and each has exactly one Mountain Heart.

> Since v14 a "block" is one **4 x 4 x 4-stud terrain voxel** (4 studs wide instead of 5), and v15.1 made every mountain bigger: Verdant Peak is **37 blocks (148 studs) tall** and **43 x 43 columns**, while Emberforge is **47 blocks (188 studs) tall** and **51 x 51 columns**. Blocks still line up 1:1 with the smooth terrain cells and with everything that targets them.

### Hardness climbs the higher or deeper you go

Every non-dirt block's HP is:

```
HP = base HP + round(elevation x 12 + depth x 0.6)
```

- **elevation** is 0 on layer 0 (bottom) and 1 on the summit layer (layer 36 on Verdant Peak; later mountains are taller) -> going higher adds up to **+12 HP**.
- **depth** is how many blocks below that column's top surface the block sits -> going deeper/lower adds **+0.6 HP per block** (about +1 HP every 1.7 blocks; up to +22 HP at the bottom of the tallest columns, 36 deep).
- **Dirt** never scales: always **1 HP**.
- **Mountain Heart** uses the same formula scaled by the mountain's toughness: on Verdant Peak it is 45 base + 16 at its layer-20 core spot = **61 HP** (Crimson 74, Frostspire 91, Emberforge 112).

| Example Stone block | HP | Wooden Regular hits (1 damage each) |
|---|---:|---:|
| Regular Stone on the low foot surface | **4** | **4** |
| Stone halfway up the surface | 10 | 10 |
| Stone on the summit surface | 16 | 16 |
| Stone at the bottom of the tallest column (36 deep) | 26 | 26 |
| Mountain Heart (layer 20 centre, 16 deep) | 61 | 61 |

Generated Stone runs from **4 HP** on the low outer foot up to **26 HP** deep inside or high up (average about 13.6 HP in a test seed). The softest blocks are low foot-surface Stone, where a new Wooden Pickaxe should start.

### Base HP table

| Block | Sells for (Coins) | Base HP | Where it lives |
|---|---:|---:|---|
| Dirt | 1 | 1 (never scales) | Grass-topped blocks on the lower slopes, plus soil just beneath them |
| Stone | 2 | 4 | Everywhere - the bulk of the mountain |
| Coal | 5 | 5 | Common near the surface and everywhere at depth |
| Iron Ore | 10 | 6 | Fairly common, more likely deeper and higher |
| Gold Ore | 22 | 8 | Deeper, higher and nearer the centre of the mountain |
| Amethyst | 45 | 11 | Deep, high or central blocks; grows as neon crystal shards |
| Diamond | 90 | 15 | Rare - deepest, highest, most central rock; neon crystal shards |
| Crystal | wallet-only | 13 | Blue glowing crystals inside the mountain - fly to the wallet, never the backpack |
| Mountain Heart | 1,500 | 45 (61 on Verdant's core spot; more on later mountains) | One per mountain, at the exact centre on its Heart layer (20 / 21 / 23 / 25) |

### Hits = ceil(HP / pickaxe damage)

Regular pickaxes do 1 / 2 / 4 / 6 / 9 / 14 damage (Wooden -> Diamond). Reinforced and Military Grade grades multiply that by 1.5x / 2.5x (rounded) and speed up swings (see the Workshop table).

| Block HP | Wooden R | Stone R | Iron R | Gold R | Crystal R | Diamond R |
|---:|---:|---:|---:|---:|---:|---:|
| **4** (regular low Stone) | **4** | **2** | **1** | 1 | 1 | 1 |
| 10 (mid-height Stone) | 10 | 5 | 3 | 2 | 2 | 1 |
| 16 (summit Stone) | 16 | 8 | 4 | 3 | 2 | 2 |
| 26 (deepest Stone) | 26 | 13 | 7 | 5 | 3 | 2 |
| 61 (Mountain Heart on Verdant) | 61 | 31 | 16 | 11 | 7 | 5 |

With permanent grades (examples): Wooden Reinforced does 2 damage (2 hits on 4-HP Stone), Military Grade Wooden does 3 damage (2 hits on 4-HP Stone), Military Grade Stone does 5 damage (1 hit on 4-HP Stone, 2 hits on 10-HP Stone), Military Grade Diamond does 35 damage (2 hits on Verdant's 61-HP Heart). **Pickaxes and their grades are the only things that change block damage** - difficulty, Lucky Charms and Time Boosts only affect Coins/timer, never hits.

**Ore visuals:** base blocks use varied stone/dirt colours and materials. Each ore block gets 2 extra ore pieces (5 on the Heart) placed first on faces exposed to the outside of the mountain, so veins are visible from the trail before you dig and revealed as you dig in.

### How big is the mountain now? (v15.1)

- **Four footprints, all clipped to a circle:**
  - Verdant Peak: **43 x 43 columns** (radius 21 blocks = 84 studs; 172 studs across the square grid) and **37 blocks tall** (148 studs).
  - Crimson Mesa: **47 x 47** (radius 23; 188 studs across) and **40 blocks tall** (160 studs).
  - Frostspire: **49 x 49** (radius 24; 196 studs across) and **44 blocks tall** (176 studs).
  - Emberforge: **51 x 51** (radius 25; 204 studs across) and **47 blocks tall** (188 studs).
- About **21,300 breakable blocks** on Verdant Peak (Crimson Mesa about 27,600, Frostspire about 33,000, Emberforge about 38,200).
- The visible mountain is **smooth Roblox Terrain**, written as one 4-stud voxel grid whenever the mountain is generated (Verdant Peak 43 x 37 x 43 = 68,413 cells; Emberforge 51 x 47 x 51 = 122,247 cells). Blocks are **pure data** - `blockGrid` on the server and three packed byte strings on the client (about 67 KB per string on Verdant Peak, 122 KB on Emberforge); there are no per-block Parts, nuggets or lights.
- Centre is at `(2, -34)` on Verdant Peak (Crimson `(2, -42)`, Frostspire `(2, -46)`, Emberforge `(2, -50)`), so the front face stays at `z = 52`, just past the camp trail.
- Heart layers moved up with the taller peaks: **20 / 21 / 23 / 25** (Verdant / Crimson / Frostspire / Emberforge).

An offline simulation of the heightfield gives roughly 21,350 blocks for Verdant Peak (at average ridge noise), 27,600 for Crimson Mesa, 33,000 for Frostspire and 38,200 for Emberforge. Seeds vary slightly per run.

---

## Smelter smoke

The Ore Smelter at camp (`14, 0, 80`) is a working furnace:

- At rest the chimney gives a thin wisp (`ParticleEmitter.Rate = 2`).
- Selling ore for Coins - by auto-sell at the Smelter or the end-of-run backpack auto-sell - boosts chimney smoke to `Rate = 42`, flares the furnace light (brightness 3 -> 6, range 20 -> 26) and broadcasts a `Smelt` effect.
- Clients spawn a burst of 20 rising grey smoke puffs at the chimney and play a low puff sound.
- After 2.5 seconds it settles back to its idle wisp.

---

## Results screen and banking

When the timer hits zero, or the mountain is 100% cleared:

1. Mining, Smelter and all station prompts are disabled.
2. Every participant's backpack is auto-sold into Coins at the difficulty x Lucky Charm multiplier (including the Heart).
3. Unspent Coins are banked 1:1 into lobby Cash.
4. If the mountain was cleared, every participant also gets +$500 Cash.
5. The Results overlay shows:
   - **CASH EARNED THIS RUN** (banked Coins + clear bonus Cash)
   - **MOUNTAIN DESTROYED** percentage with a bar
   - Breakdown: `Coins earned in the mountain`, `Spent on mountain upgrades` (if any), `Backpack auto-sold at finish`, `Coins banked as lobby Cash`, `Mountain clear bonus` (if cleared), Lucky Charm bonus, Time Boost added, blocks mined by you, mountain size, and whether the timer ran out or the mountain was cleared.
6. **COLLECT & RETURN TO LOBBY** (or 12 seconds) sends everyone back to the lobby, resets temporary Forge tiers to Wooden, resets Coins to 0, and grows a fresh mountain.

`CASH EARNED THIS RUN` is what you actually banked. Spending 2,000 Coins on temporary Forge tiers and camp upgrades during the run lowers the Cash you bank (the breakdown shows exactly how much went where). Lucky Charm boosts Coins from ore; the clear bonus is flat Cash on top.

---

## World layout

```
                         far snowy mountain range (backdrop)
        -----------------------------------------------------------------
        |  ARENA (z -160 .. 118)                                        |
        |      smooth mountain: centre (2, -22), 148 wide, 128 tall     |
        |      peak & summit dais: (2, 128..131, -22)                   |
        |      Mountain Heart: (2, 70, -22)                             |
        |      trail slabs: z 56 .. 84                                  |
        |      ARENA CAMP (z 71 .. 101):                                |
        |        Pickaxe Forge (-14, 0, 80)  (temporary tiers, Coins)   |
        |        Ore Smelter (14, 0, 80)     (sells ore for Coins)      |
        |        Backpack Tent (-24, 0, 92)  (permanent, Coins)         |
        |        Boots Stand (24, 0, 92)     (permanent, Coins)         |
        |        Campfire (-10.5, 0, 71)     Spawn pad (0, 0.6, 93)     |
        -----------------------------------------------------------------
                (invisible arena boundary wall at z = 118)
                (40 studs of grass - not walkable between areas)
        -----------------------------------------------------------------
        |  LOBBY (z 158 .. 234, x -34 .. 34)                            |
        |      spawn pad (0, 1, 206) -> SpawnLocation                   |
        |      Pickaxe Workshop (-17, 1, 194), anvil + rack, LEFT side  |
        |      Mystery Case circle (17, 1, 194), radius 6.5, RIGHT side |
        |      Easy pad (-14, 1, 176)                                   |
        |      Medium pad (0, 1, 172)                                   |
        |      Hard pad (14, 1, 176)                                    |
        |      live status board (0, 7.4, 164)                          |
        |      lanterns at (+-20, 170/210), corner trees                |
        -----------------------------------------------------------------
```

Both lobby stations are off the straight spawn-to-pads path, so walking up to a difficulty pad never opens the case or workshop UI by accident.

---

## Miner Pass, daily rewards and daily contracts (v6)

The v6 retention layer adds three reward tracks on top of the existing loops. Everything is saved per player, and every fresh profile still starts with **$0 Cash**.

### Miner Pass - 24 tiers

You earn **Pass XP** from normal play:

| Action | Pass XP |
|---|---:|
| Break any block | +2 (the Mountain Heart block pays +62: +2 block +60 bonus) |
| Finish a run (timer out or mountain cleared) | +40 |
| Claim the summit | +35 |

- Tier `t` unlocks at `30 + 6 x (t-1)` XP **into that tier** (Tier 1 needs 30 XP, Tier 2 needs 36 more, Tier 3 needs 42 more ... Tier 24 needs 168 more).
- Cumulative gates: **30, 66, 108, 156, 210, 270, 336, 408, 486, 570, 660, 756, 858, 966, 1,080, 1,200, 1,326, 1,458, 1,596, 1,740, 1,890, 2,046, 2,208 and 2,376 XP**.
- Each unlocked tier is claimed with a click in the Miner Pass overlay, or with **CLAIM ALL READY**.
- Every 3rd tier pays a **Time Boost**, every 6th tier also pays a **Lucky Charm**, and Tier 24 is a jackpot:

| Tiers | Cash | Bonus |
|---|---:|---|
| 1-2 | $98, $116 | - |
| 3 | $265 | +1 Time Boost |
| 4-5 | $152, $170 | - |
| 6 | $650 | +1 Lucky Charm, +1 Time Boost |
| 7-23 | `$80 + tier x $18` normally; every 3rd tier `$220 + tier x $15` + 1 Boost; every 6th tier `$500 + tier x $25` + 1 Charm + 1 Boost | |
| 24 | $2,500 | +3 Lucky Charms, +3 Time Boosts |

- Full track total: **$11,236 Cash, 6 Lucky Charms and 10 Time Boosts**. The first four tiers already pay $631; tiers 1-7 pay $1,657.
- Claiming a tier pops a gold **Celebrate** burst + confetti, a toast (or a **MINER PASS** banner when the centre slot is free), and "1 REWARD CLAIMED!" / "N REWARDS CLAIMED!" for CLAIM ALL.

### Daily login reward - 7-day streak

Claim once per UTC day with the **CLAIM DAY N** button in the Miner Pass overlay (or the Daily tile). Missing a day resets the streak to Day 1; after Day 7 the cycle wraps back to Day 1 while the streak keeps counting.

| Cycle day | Cash | Bonus | Pass XP |
|---|---:|---|---:|
| Day 1 | $250 | - | 20 |
| Day 2 | $400 | - | 25 |
| Day 3 | $600 | +1 Time Boost | 30 |
| Day 4 | $900 | +1 Lucky Charm | 35 |
| Day 5 | $1,250 | +2 Time Boosts | 40 |
| Day 6 | $1,800 | +2 Lucky Charms | 50 |
| Day 7 | $3,000 | +3 Lucky Charms, +3 Time Boosts | 70 |

- A full 7-day cycle pays **$8,200 Cash, 6 Lucky Charms, 6 Time Boosts and 270 Pass XP**.
- The overlay shows all seven tiles with TODAY / CLAIMED / DAY N states, your streak, and a "Come back tomorrow for Day N" hint after claiming.

### Daily contracts - three per UTC day

Every UTC day gives each player three different contracts chosen from a pool of eight, shown on the **CONTRACTS** rows in the Miner Pass overlay. Claim each one from there when it is complete.

| Contract | Goal | Reward |
|---|---|---:|
| Break 80 mountain blocks | 80 blocks | $280 Cash + 70 Pass XP |
| Mine 12 Gold Ore | 12 Gold Ore | $360 Cash + 80 Pass XP |
| Mine 3 Diamond Ore | 3 Diamond Ore | $450 Cash + 90 Pass XP |
| Earn 800 Coins in runs | 800 Coins | $320 Cash + 80 Pass XP |
| Reach the Summit once | 1 summit | $380 Cash + 80 Pass XP |
| Break the Mountain Heart | 1 Heart | $500 Cash + 100 Pass XP |
| Finish 2 mining runs | 2 finished runs | $350 Cash + 85 Pass XP |
| Sell ore at the Smelter 3 times | 3 sales | $260 Cash + 65 Pass XP |

- Progress tracks automatically while you play (for example, finishing a run counts toward Finish 2 mining runs, and the end-of-run backpack auto-sell counts as a Smelter sale).
- Contracts reset at UTC midnight; the three on offer change each day and any unclaimed progress or rewards from yesterday are cleared.

### How it looks and feels

- Top-right HUD gains a gold **MINER PASS** button; the **Pass Mini** bar under the wallet shows your tier (`TIER 5 / 24`), XP progress toward the next tier and a badge (`2 CLAIMS!`, `1 CONTRACT!`, `DAILY READY!`, or `KEEP DIGGING`).
- Crossing into a new tier pops a **MINER PASS** banner ("Tier N unlocked - open your Miner Pass to claim the reward!") + confetti, or a toast if a banner is already showing.
- The Miner Pass overlay is a scrollable card: header (tier + XP to next), 7 daily tiles + claim button, 3 contract rows, 24 pass rows (XP needed, reward text, LOCKED / gold CLAIM / green CLAIMED), and a fixed **CLAIM ALL READY (n)** footer. It closes when a run starts, a case opens, the Workshop opens, the Help card opens, or on **X**.
- It fits desktop (1280x720 card 740x640) and phones (844x390 card 740x366; 568x320 card 540x296 with the mini bar shrinking to 187 px to clear the timer pill).

---

## Saving

Progress is saved with Roblox **DataStoreService** (`MineAMountain_v1`):

- **Cash** (the persistent lobby wallet)
- **Permanent pickaxe grades** for all six tiers (each 1 Regular, 2 Reinforced, 3 Military Grade)
- **Owned Power Tools** (Excavator, Drill and Rock Blaster - each a yes/no purchase)
- **Owned camp vehicles** (drivable Excavator, Giant Drill and Mole Tank - each bought once from its bay menu)
- **Earned tools and gear** (Quake Hammer, Frost Laser, Ember Core - awarded by Mountain Hearts)
- **Mountain records** - for each of the four mountains: summit claimed, Mountain Heart broken, cleared, best blocks broken and which Relics were found - plus the lobby's currently selected mountain
- Backpack tier and Boots tier
- Summits claimed and lifetime stats (ores mined, blocks mined, trips)
- Owned Lucky Charms and Time Boosts
- **Crystals** (the permanent skill currency) and every **skill level**
- **Miner Pass** progress: total Pass XP, which of the 24 tiers are claimed
- **Daily reward** state: last claimed UTC day and streak
- **Daily contracts** state: the UTC day, progress per contract and which ones are claimed

**Not saved:** mountain Coins / temporary Forge tier / backpack contents / run results / current mountain (they reset each run by design).

Old v2 saves are migrated: their stored `coins` wallet is read as lobby **Cash**; any old single `pickTier` is not kept as a permanent tier because regular tiers are now temporary per-run. Older saves without the v6 fields simply load with 0 Pass XP, no daily claim and no contract progress. `DataStore` failures are wrapped in `pcall`; in Studio without API access the game quietly runs as session-only.

---

## Files

```
MineAMountain.rbxlx                      <- open this in Roblox Studio (one-click place)
default.project.json                     <- Rojo project for live-sync editing
stylua.toml                              <- formatter settings
build/build_rbxlx.py                     <- packs the three scripts into MineAMountain.rbxlx
src/ReplicatedStorage/Shared.luau        <- balance tables: blocks, pickaxes, grades, case, difficulties, locations, hardness helpers, Miner Pass / daily / contracts
src/ServerScriptService/Main.server.luau <- world/lobby builders, mountain generator, run state machine, Cash/Coins economy, Workshop + Power Tools, saving, retention rewards
src/StarterPlayer/StarterPlayerScripts/Client.client.luau <- HUD, timer pill, Workshop/Case/Results UIs, Miner Pass overlay, input, FX, sounds
README.md                                <- this file
WORKLOG.md                               <- dated record of changes and next steps
```

### Editing with Rojo (optional)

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

Most tuning lives in [`src/ReplicatedStorage/Shared.luau`](src/ReplicatedStorage/Shared.luau):

- `Config`: mountain size fallback, countdown/results duration, summit reward, clear bonus, sell radius, height/depth hardness bonuses
- `Mountains` + `MountainOrder`: the four mountains - footprint, height, centre, Heart layer, hardness/payout multipliers, summit/clear/Heart rewards, ore tables, hidden Relic, earned tool/equipment, and each mountain's own lighting and environment colours/materials
- `Lobby`: case circle, Workshop, and pad positions
- `Difficulties`: minutes and Coins multiplier per difficulty
- `Pickaxes`: per-tier Forge tier cost (Coins), ReinforceCost / MilitaryCost (Cash), base Damage and Cooldown
- `PickaxeGrades`: damage/cooldown multipliers per grade
- `PowerTools`: Excavator and Drill (Cash prices) plus the earned Quake Hammer and Frost Laser and the bought Rock Blaster - Damage, Cooldown, AreaRadius (1 = 3x3, 2 = 5x5, 0 = single target), colours and descriptions; `Equipment`: Ember Core passive bonus; `MoleTank`: the third drivable rig's parking spot, speeds, bite zone and trench numbers
- `Case`: roll cost and reward weights/amounts
- `Backpacks`, `Boots`: Coin costs, capacity, speed, jump
- `Blocks`: sell value, base HP, visuals, scaling flag
- `Pass`, `PassRewards`, `Daily`, `Contracts`: Miner Pass tier XP, 24 tier rewards, 7-day login cycle and daily contract pool
- `Excavator`: drivable camp Excavator - parking spot, forward/reverse speed, turn speed, dig damage/cooldown/max blocks, bucket bite zone, body footprint, arena limits
- `DrillRig`: drivable Giant Drill truck - the same knobs plus `Layers` (how many block layers the bore clears) and the half-manual drill damage/cooldown/max-chunk numbers
- `Skills`: the ten crystal skills - costs per level (all different), effects, icons; `skill`, `skillCost`, `roman` helpers
- `Blocks.Crystal`: the wallet-only crystal block (value 0, blue glow)

Mountain shape, ore odds and rewards live in `generateMountain` / `rollOre` in `Main.server.luau` - all three read the active mountain from `Shared.Mountains`. Each mountain's lighting and ground/stream/hill colours are built from its `Lighting` / `Environment` tables. Both drivable rigs are built by `buildExcavator` / `buildDrillRig` and driven by the shared `updateRig` in the same file.

---

## Vibrant pass (v10)

A whole-game pop pass - vibrant colours and cartoon-style black outlines, because bright + outlined is what makes games catch attention:

- **Almost all text now has a soft black outline** (`TextStrokeColor3` / `TextStrokeTransparency`): every HUD label, button, toast, banner, overlay title, wallet count, target panel, results card and the world billboards/signs. A caller can still opt out per-label.
- **All wallet icons have black outlines:** the green Cash banknote, the two stacked gold Coins, and the blue crystal gem.
- **Brighter palette:** gold/green/cyan/red/purple/pink accents are more saturated, panels are a touch richer, and the crystal blue is punchier.
- **Brighter world:** stronger colour grading (saturation 0.2 -> 0.34, more contrast and brightness), slightly stronger bloom, greener grass, bluer stream water, and more vivid ore accents (Iron, Gold, Amethyst, Diamond, Crystal and the Heart glow harder).

No gameplay numbers changed - this pass is purely visual.

---

## Mountains & Progression Expansion (v11)

Four mountains now sit behind the lobby's **Mountain Stones**. Each one is its own place - its own footprint, height, colours, materials, sky, lighting, ground and atmosphere, not a resized copy - and each one is bigger, taller, tougher and richer than the last.

### The four mountains

| # | Mountain | Footprint / height | Toughness | Coin payout | Summit | Clear bonus | Mountain Heart | New ore | Hidden Relic | Heart reward |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | **Verdant Peak** | 43 x 43 cols (172 studs) / 37 blocks (148 studs) | x1.0 | x1.0 | +150 Coins | +$500 | 1,500 Coins | Coal, Iron, Gold, Amethyst, Diamond, Crystal | - | - |
| 2 | **Crimson Mesa** | 47 x 47 (188 studs) / 40 (160 studs) | x1.2 | x1.5 | +250 Coins | +$800 | 2,250 Coins | + **Copper Ore** | **Sunstone Relic** | **Quake Hammer** |
| 3 | **Frostspire** | 49 x 49 (196 studs) / 44 (176 studs) | x1.45 | x2.0 | +400 Coins | +$1,200 | 3,000 Coins | + **Silver Ore** | **Aurora Shard** | **Frost Laser** |
| 4 | **Emberforge** | 51 x 51 (204 studs) / 47 (188 studs) | x1.75 | x2.75 | +600 Coins | +$1,800 | 4,125 Coins | + **Obsidian** | **Ember Sigil** | **Ember Core** (+12% Coins forever) |

- **Unlocking:** a mountain opens once the previous mountain's **summit flag has been claimed** AND its **Mountain Heart has been broken** (`Shared.isMountainUnlocked`). Verdant Peak is always open, and existing saves keep everything they already had.
- **Choosing:** each **Mountain Stone** in the lobby selects the server's mountain for the next run; changing it rebuilds the valley in the lobby right in front of you (only while the lobby is between runs). If a player who joins has not unlocked the selected mountain, they dig Verdant Peak and get a note explaining how to unlock it.
- **Toughness:** every block on a later mountain multiplies the normal height/depth hardness by `HardnessMultiplier` (Verdant stays x1.0, so its numbers are identical to earlier versions). Later mountains therefore want better tools, permanent grades and Crystal skills to clear in time - and pay proportionally more.
- **Looks and feel:** each mountain has its own lighting (clock time, sun angle, ambient, atmosphere haze, bloom, colour grading, sun rays), rock/cap/dirt colours and materials, floor/arena/camp/stream/hill colours and materials, stream glow and reeds. Verdant Peak is the familiar green valley; **Crimson Mesa** is a sunset sandstone mesa with red rock, warm sky and a canyon camp; **Frostspire** is an icy pale-blue glacier under a cold morning sky with snow and frozen ground; **Emberforge** is a dark basalt volcano with glowing lava veins in the rock, lava streams and a red-orange ash sky.
- **Ores and Relics:** each new mountain rolls its own ore table (Crimson adds Copper, Frostspire adds Silver, Emberforge adds Obsidian) and hides one unique glowing **Relic** block deep off-centre. Breaking a Relic pays Coins and Crystals straight to your wallet (never into the backpack) with a big Relic burst; each Relic can only be found once per mountain per player.
- **Summit and Heart:** summit flags pay that mountain's SummitReward and Mountain Hearts pay its HeartValue. Breaking a Heart awards that mountain's tool or gear and unlocks the next mountain. A fully cleared mountain pays its own ClearBonus.

### New ores and Relics

| Block | Where it hides | Value (Coins) | Base HP |
|---|---|---:|---:|
| Copper Ore | Crimson Mesa (all new mountains) | 16 | 7 |
| Silver Ore | Frostspire, Emberforge | 34 | 10 |
| Obsidian | Emberforge | 75 | 16 |
| Sunstone Relic | Crimson Mesa | Relic: +450 Coins, +12 Crystals | 26 |
| Aurora Shard | Frostspire | Relic: +750 Coins, +18 Crystals | 34 |
| Ember Sigil | Emberforge | Relic: +1,200 Coins, +26 Crystals | 44 |

Relic HP still climbs with height and depth like other blocks. Relics have Value 0 so they never enter the backpack or get sold.

### Earned tools and equipment

| Reward | Earned by | What it does |
|---|---|---|
| **Quake Hammer** | Breaking the **Crimson Mesa** Mountain Heart | Hotbar power tool. 120 damage, 0.30s swing, **5x5 quake** (up to 25 blocks per swing). |
| **Frost Laser** | Breaking the **Frostspire** Mountain Heart | Hotbar power tool. 160 damage, 0.07s beam, single target - one-shots any block including an Emberforge Heart. |
| **Ember Core** | Breaking the **Emberforge** Mountain Heart | Passive equipment (not a hotbar tool). **+12% Coins on every run, forever**, added to the Cash banked at Results as its own line. |

- Both new tools sit in the hotbar next to the Pickaxe, Excavator and Drill; switching tools and hold-to-mine work the same way. They are never sold for Cash: the Workshop shows them as **MOUNTAIN REWARD** cards with an `EARN ON ...` button, and the server rejects any purchase attempt.
- The **Ember Core** appears as an equipment card in the same Workshop overlay once owned.
- Earlier tools stay useful: the Excavator is now the 5x5 digger (v15 rebalance: 25 blocks, 0.12s swing, fixed at every height) and the Drill still one-hits the Hearts on Verdant and Crimson (and still auto-bores with Titan Drill I). Crystal Skill Tree upgrades work on every mountain; the UPGRADE button in the Crystal Skill Tree is now disabled and shows a red `NEED N MORE` when you cannot afford the next level.

### What the UI shows

- Top-right progress panel title becomes the active mountain's name in its accent colour (for example **CRIMSON MESA EXCAVATED**). The top-right button row was spaced out so PICKAXES, MINER PASS, SKILLS and ? never overlap.
- Help card gains **MOUNTAINS** and **RELICS & REWARDS** rows and updated upgrade/summit wording.
- Results screen shows the mountain name in the subtitle, a `Mountain: ...` line, and an `Ember Core bonus: +$X Cash (+12% Coins forever)` line when it pays.
- Relic bursts and banner/toast styles for the new `relic` and `tool` themes.

No existing currency, inventory, upgrade, skill, Miner Pass, daily, contract or case save data is reset: old saves load with the new mountain records empty (Verdant open) and every existing field keeps its meaning.

---

## More mining tools & vehicles (v12)

Two new ways to dig:

| Addition | How you get it | What it does |
|---|---|---:|
| **Rock Blaster** (hotbar weapon) | $35,000 Cash in the Pickaxe Workshop, owned forever | A slow, heavy blast launcher. Each swing (1.50s) blasts a **5x5 area** around the target with **200 damage** - one shot breaks any block, Mountain Hearts included. Best for clearing big squares fast; bad for chasing ore pockets because of the slow swing. |
| **Mole Tank** (drivable vehicle) | **$30,000** Cash from the menu at its bay (v13.3), like the Excavator ($12,000) and Giant Drill ($20,000) | A small tracked tank parked in its own bay right of the Giant Drill (80, 0, 88). Drives with the same W/S + A/D VehicleSeat controls and **ploughs a trench on its own whenever you push forward** - no trigger to hold. Each bite clears up to 6 blocks across 2 layers (a 10-stud-tall corridor), at 45 damage per bite. |

- The Mole Tank reuses the rig rules every vehicle follows: it stops against unbroken rock and camp stations, clamps inside the valley walls on every mountain, kicks the driver out when a run ends, resets to its bay at the start of each run, and its **EXIT MOLE TANK** button / gamepad B work like the other two rigs.
- Workshop cards show the Rock Blaster's stats line (`Damage 200 | Swing 1.50s | 5x5 blast`) and treat it exactly like the Excavator/Drill purchases (affordability checks, OWNED state, hotbar handoff).
- Rock Blaster ownership is saved like the other tools, and the tool has its own model: shoulder tank, wide blast barrel, glowing fuse and hazard stripes.

---

## Random run events (v13)

Every **1-2 minutes while a run is going**, the server rolls one of five random events that lasts 25-30 seconds. A small pill right under the run timer (deliberately smaller than the timer text) counts down `NEXT EVENT IN 1:12`, then flips to the live event's name, remaining time and colour. Events apply to every mining tool and vehicle at the same time, and one event is never active at once:

| Event | Colour | What it does while active |
|---|---|---|
| **Gold Rush** | Gold | Every block you break has a 35% chance to also drop a bonus **Gold Ore** into your backpack (a `BONUS Gold Ore` float pops where it drops). |
| **Ore Frenzy** (2x ores) | Green | Every broken block drops **2 ores instead of 1**, so the backpack fills twice as fast. |
| **Swift Swing** | Cyan | Your swing cooldown is halved - pickaxes, power tools and rig bites all swing twice as fast. |
| **Deep Charge** | Red-orange | All mining damage is **doubled** - hand tools and all three drivable rigs break blocks in half the hits. |
| **Crystal Shower** | Blue | Every block you break has an 8% chance to add a bonus **Crystal** straight to your wallet. |

- The event pick is a fair random roll each time (`Shared.RandomEventOrder`); the gap between events is a random 60-120 seconds (`Shared.EventIntervalMin` / `EventIntervalMax`).
- Event start and end are announced with banners, and everything is read from `Shared.RandomEvents` so the names, durations, colours and odds are one-table tweaks.
- Events end with the run; the countdown pill hides outside Running (nothing is saved - events are per-run fun, not progression).

---

## Signs, menus and vehicle shop (v13.3)

A pass over every floating world label, plus two new menus and a reworked vehicle shop:

- **Hovering info cards removed.** The old `BillboardGui` cards kept a fixed pixel size while the physical signs shrank into the distance, so they looked huge and annoying the farther you walked away. Every station, pad, trail sign, Mystery Case, Workshop, Crystal Shrine and Summit card is gone. Where a sign still needs words, they are painted **onto the physical board** (the Lobby Board's title and live status, and the wooden "THE MOUNTAIN" trail sign), so they shrink with the board like real paint.
- **Boots Stand:** only the glowing green title **"Boots Stand"** floats above it - no card, no description.
- **Vehicles (Excavator, Giant Drill, Mole Tank):** only each vehicle's **name** floats on top. Press **E** (tap on phones, **X** on gamepad) at the rig to open its menu, which shows the vehicle's name, description, and price, with a **BUY** button ($12,000 / $20,000 / $30,000 lobby Cash). Once owned the card shows **OWNED** and the button becomes **DRIVE** (only works during a run, as before). Ownership is saved forever per player; the vehicle menu's buy button checks you are standing at the rig and that you have enough Cash.
- **Mountains menu (lobby only):** the four Mountain Stones no longer show any floating text, ever. The selected stone's orb glows brighter, and a **MOUNTAINS [M]** tab on the left edge of the screen (or the **M** key) opens a side panel listing Verdant Peak, Crimson Mesa, Frostspire and Emberforge with their colour accent, tagline, LOCKED / UNLOCKED / SELECTED state and a **SELECT** button. Unlocking is checked with the same rule as the server (previous mountain's summit + Heart). The tab and panel only exist in the Lobby phase; selecting still goes through the server's lobby check and rebuilds the valley.
- **HOW TO PLAY button:** the top-right help button now reads **HOW TO PLAY** instead of a tiny "?"; the Pass / Pickaxes / Skills buttons beside it shifted left to make room. The help card, lobby hint and drive hints were updated for the new menus and the third vehicle.
- **Crash fix:** `skillsOverlay` is declared before the pass menu is built instead of after, fixing `attempt to index nil with 'Visible'` in `togglePassMenu` (Studio log line 3445).
- **Server:** new remotes `OpenVehicleMenu`, `VehicleAction`, `MountainAction`; profile gains saved `Vehicles`; player attributes gain `OwnsVehicle_<key>`; rig prompts now say **Open Menu**. The server script was already at Luau's 200-local limit, so the new server state and functions are globals; the client's two menu builders are wrapped in functions for the same reason.

---

## "How to play" kiosk and E shortcut (v13.4)

The help button now also works with the **E** key, both at a physical kiosk and as a lobby shortcut:

- **How to play kiosk:** a wooden sign post with a gold-trimmed dark board is built right beside the big lobby board (to its right, at about `(11.2, 164.5)`), facing the spawn pad. Its face is painted with **"How to play"** and a small **"Press E"** hint (no hovering card), with a glowing gold round push-button on the post. Walking up shows the **How to play / Show Help** prompt; pressing **E** there fires the new `OpenHelp` remote, and the server tells that player's client to open the how-to-play card. The prompt is re-created and re-wired whenever the world is rebuilt for another mountain, like every other lobby prompt.
- **E shortcut in the lobby:** pressing **E** while in the lobby with no proximity prompt on screen (and no other menu open) opens the same how-to-play card. When a prompt is showing (difficulty pad, kiosk, workshop, stone...), **E** stays with that prompt so starting runs and opening menus are unchanged. During a run, **E** does nothing new.
- **One help card, three openers:** the top-right button, the kiosk prompt, and the E shortcut all call the same `openHelpCard()` / `toggleHelpCard()` helpers on the client, which also close the Pass, Skills, vehicle and Mountains overlays.
- **Button and card title:** the top-right button and the help card heading now read **"How to play"** (matching the kiosk and the original request's capitalisation).

---

## Smooth mountain & area mining (v14)

Two big changes: the mountain is no longer blocky, and every pickaxe digs an area.

### 1. Smooth terrain instead of stacked cubes

- The mountain's shape and colours are painted into **Roblox Terrain** as a grid of 4-stud voxels. The height is a **smooth heightfield**: each column's top voxel is only partly filled (occupancy `0.02` to `1`), so the surface flows down the mountain instead of stepping. The summit stays a flat 5 x 5-block table for the flag and dais.
- Every logical block is still there. In v14 it was an **invisible, non-colliding hitbox Part**; since v15 the same grid is **pure data** and the client targets it by raycasting the smooth terrain and looking the voxel up in its packed grid copy.
- **Target marker:** `Highlight` needs a visible mesh to wrap, so the old glowing highlight was replaced by a local translucent box Part plus a `SelectionBox` outline that sits on the targeted block cell (cyan/ore-coloured, pulsing, `CanQuery = false` so it never blocks the camera ray).
- **Colours:** the mountain uses **custom terrain material slots** (slots 23-63). Each mountain gets a palette built from the values already in `Shared.Mountains`: four rock bands x shallow/deep shades, a dirt layer (shallow, deep, and the mountain's own grass / sandstone / snow / basalt top), the summit cap, lava veins on Emberforge, and one tinted slot per ore so ore pockets read as bright patches inside the rock. Ores whose block material is not a terrain material (Glass Heart, etc.) use the mountain's rock as their base.
- **Breaking carves:** when a block breaks, its 4 x 4 x 4 voxel is removed from the terrain (`Terrain:FillBlock` with Air in v14; batched `ReadVoxels`/`WriteVoxelChannels` per layer since v15). Holes, shafts and tunnels dug by pickaxes, power tools and the drivable rigs open up in the smooth rock exactly where the block used to be.
- **Nuggets:** ore nuggets stay as real parts; on the top block they are tucked against the actual smooth surface height instead of floating at the top of the invisible box.
- **Safety net:** if terrain slots or the voxel write ever fail, the blocks switch back to the old visible, colliding cubes and the game still plays. `SkipMountain = true` still builds its 4 test blocks on cleared terrain.
- **Scale:** a block is now **4 studs** (was 5) so one block = exactly one terrain voxel. At the time footprints, peak heights and Heart layers were unchanged in block counts; v15.1 later enlarged them (see "How big is the mountain now? (v15.1)"). The world centres move with each footprint so the front face still meets the camp trail at `z = 52`.

### 2. Pickaxes mine an area

Each pickaxe swing now hits a **disc of blocks on the target's layer**, nearest block first (a plus shape is the smallest disc):

`radius = 1 + (AreaRadius - 1) * (1 - elevation)`, where `elevation = layer / (PeakHeight - 1)` (0 at the bottom, 1 on the summit layer). Blocks per swing on Verdant Peak (37 layers, v15.1):

| Pickaxe | AreaRadius | Base | Quarter up | Half up | Three-quarters up | Summit |
|---|---:|---:|---:|---:|---:|---:|
| Wooden | 1.0 | 5 (plus) | 5 | 5 | 5 | 5 |
| Stone | 1.5 | 9 | 5 | 5 | 5 | 5 |
| Iron | 2.0 | 13 | 9 | 9 | 5 | 5 |
| Gold | 2.5 | 21 | 13 | 9 | 5 | 5 |
| Crystal | 3.0 | 29 | 21 | 13 | 9 | 5 |
| Diamond | 3.5 | 37 | 25 | 21 | 9 | 5 |

- **Higher = smaller, even for the best pickaxe.** At the summit layer every tier is back to a 5-block plus. Later mountains are taller, so the same tier stays bigger for more layers before it shrinks.
- **Grades (Reinforced / Military) do not change the area** - only damage and swing speed. The Pickaxe Workshop rows show the area at base and at the summit ("Area 37 blocks at base, 5 at summit").
- Every block in the patch takes the full swing damage, drops its ore into your backpack as usual and counts for Pass XP and contracts. A block that would break is skipped if your backpack has just filled up, and the swing stops if the mountain is cleared.
- **Power tools in v14:** Excavator had a fixed 3x3 square, Quake Hammer and Rock Blaster their fixed 5x5 blasts, Drill and Frost Laser stay single-target. The drivable rigs also keep their own fixed bite shapes. (v15 rebalanced the hand-held Excavator power tool to a 5x5, 0.12s swing - the drivable rigs themselves are unchanged.)
- The **How to play** card's MINE row now mentions area mining.

---

## Visual pass (v5)

No gameplay numbers changed in v5 - this pass was lighting, atmosphere, models, effects and HUD polish:

- **Lighting and sky:** warmer low sun with soft shadows, layered atmosphere haze, richer blue-purple sky gradient, glowing clouds, stars and far mountain silhouettes around the valley.
- **Mountain and valley:** snow-capped summit, altitude rock colour bands, darker dirt near the surface, grassy valley floor with a stream, boulders, scattered rocks, pine and blossom trees, hills that ring the arena and hide the invisible walls.
- **Arena camp and lobby:** rebuilt Smelter (chimney smoke, fire glow, glowing sell grate), Forge (anvil, glowing coals, tool rack), Backpack Tent (striped canvas, lantern, crates), Boots Stand (sign, shelves of boots), campfire with stone ring, wooden trail with lantern posts, and a decorated lobby plaza with banners, lamps, crates and a summit viewing platform.
- **Tools:** pickaxes now have a pommel, wrapped grip, socket, head cap and swing trail; the Excavator has hazard stripes, exhaust, teeth and a bucket trail; the Drill has a side handle, battery, vents and a neon bit trail.
- **Block-breaking effects:** light flashes, neon shockwave rings, dust puffs for Stone/Dirt/Coal, extra ore shards, popping floating numbers, extra bursts and flashes on rare ore, the Heart, summit, upgrades, case rolls and sales.
- **HUD:** gradient panels and cards, hover/press scale feedback on buttons, smoothly animated bars, coin pop, toast/banner pop-in, soft dark screen vignette, a ring reticle with a center dot on touch, auto-sizing help rows, a footnote rule on the Workshop card and tidier Results/Workshop layout.

## Verification

Roblox Studio was not opened while building these updates, so verification used local tools plus offline tests running the real game code:

- **v14 smooth terrain + area mining (offline checks):** `luau-compile --null` exit 0 on all three scripts; `stylua --check` clean (LF copies); `python build/build_rbxlx.py` rebuilt `MineAMountain.rbxlx` (536.6 KB) and verified the embedded scripts byte-for-byte. Terrain API signatures (`SetMaterialSlot(slot, baseMaterial, "", color)`, `WriteVoxelChannels(region, 4, { SolidMaterialIndex = ..., SolidOccupancy = ... })`, `FillBlock(cframe, size, Enum.Material.Air)`, `Clear`) and the writable slot range 2-63 were checked against the Roblox API dump and the official Terrain docs. A Python simulation of the heightfield confirmed every mountain's terrain region is aligned to the 4-stud grid on all axes (Verdant x -72..76, y 0..128, z -96..52; Emberforge x -88..92, y 0..164, z -128..52), the block counts (~13.7k / 18.4k / 22.0k / 25.9k), that every top-block occupancy is inside 0.0001..1 (clamped 0.02..1), the flat summit plateau (5x5 minus corners), the disc block counts 5 / 9 / 13 / 21 / 29 / 37 at the base and the per-layer shrink tables (Diamond 37, 37, 37, 37, 37, 29, 29, 25, 25, 21 ... 13, 9, 9 ... 5; Wooden 5 everywhere), and that every palette uses at most 23 of the 41 available custom slots. **Not yet verified in Roblox Studio:** the actual in-engine look of the smooth terrain, material slot tinting, raycast targeting through invisible parts, terrain carving, and the F5 build time.
- **v7/v8 drivable rig logic tests (51 checks, all passing):** the real `rigBlocked`, `rigBite`, `updateRig`, `updateExcavator` and `updateDrillRig` functions are extracted verbatim from `Main.server.luau` and run against minimal `Vector3` / `CFrame` stand-ins and a stub block grid. Excavator coverage: 17 studs/s forward, 11 reverse, 70 degrees/s left/right tank turns, deadzone, arena clamping at x = 94 and z = 110, chewing a 4-column wall while digging exactly the 3-wide x 2-tall lane (24 blocks), side columns and layer-2 roof untouched, the 60-HP Heart surviving one bite (Hit FX) then breaking, a full backpack stopping the rig with a warning, stopping at the Boots Stand, throttle ignored during the countdown, the `DrivingExcavator` attribute / prompt Drive-Exit flips, kick-out outside Running and re-seating. Giant Drill coverage: 16 studs/s forward / 10 reverse / 80 degrees/s turns, **driving into the rock with NO trigger breaks nothing (half manual)**, holding the trigger bores a 3-wide x 3-tall lane (36 blocks) through the wall with side columns and layer-3 roof untouched, a bite is capped at exactly 18 blocks, 90 damage pops the 60-HP Heart in one bite, a stale trigger older than 1.5s no longer bores while a fresh hold resumes, the `DrivingDrill` attribute / prompt flips, kick-out outside Running, and a full backpack stops the held drill with a warning.
- **v9 crystal skill logic (9 extra checks, 60 total, all passing):** the same extracted harness now also loads the real `Shared.Skills` table and `skillLevel` helper. It verifies the roman numerals I-V, 10 skills with five distinct costs each (and skills do not all share one price), per-level cost lookups and unknown-key rejection, **Rig Mechanic V driving the Excavator 30% faster (17 -> 22.1 studs/s) and the Drill 30% faster (16 -> 20.8 studs/s)**, **Titan Drill I auto-boring a 4-column wall with NO trigger held**, Titan Drill II raising damage from 90 to 100.8 so a 95-HP block breaks in one bite (it survives at 90), and the crystal block definition.
- **v11 mountain data smoke test (415 checks, all passing):** an offline script loads the real `Shared.luau` with tiny Color3/Enum/Vector3 stand-ins and checks all four mountain definitions, strictly rising footprint / height / toughness / payout / rewards, unique Relics matching their blocks, every ore rule pointing at a real block, the unlock chain (summit + Heart on the previous mountain), `blockHardness` staying identical to the old formula at x1 and scaling on later mountains, tool/equipment links and costs, the 10-skill tree costs (total 809), and that the Quake Hammer, Frost Laser and Ember Core point at the right mountains and Relics.
- **v7-v10 static checks:** `luau-compile` exit 0 for all three scripts; `stylua --check` clean; every `Enum.*`, `Instance.new` class, `GetService` and the VehicleSeat / Model.PivotTo / RunService.Heartbeat / KeyCode.ButtonB / Camera.WorldToScreenPoint / Part.Shape / TextLabel.TextStrokeColor3 / ColorCorrectionEffect symbols checked against the Roblox API dump; `python build/build_rbxlx.py` verified the embedded scripts byte-identical; `rojo build` exit 0. The 60-check rig+skill harness was re-run after the v10 visual pass and still passes (no gameplay logic changed).
- **v6 and earlier:** the offline Roblox mock suites (735 desktop + 79 mobile = **814 checks**) were not re-run for v7/v8 (their temp workspace was cleared between days); the v7/v8 changes do not touch the Miner Pass, daily, contract, shop, case, Forge or RunResults code paths.

- **Luau compiler:** all three scripts compile with `luau-compile` (exit 0).
- **Formatter:** `stylua --check` passes with the repo's `stylua.toml`.
- **Roblox API check:** every `Enum.*`, class name, property and method used was checked against the Roblox API dump (8 MB, 978 classes, 682 enums).
- **Place file:** `python build/build_rbxlx.py` validates the XML and verifies embedded scripts byte-identical to source; `rojo build` succeeds.
- **Offline mock playthrough:** **735 desktop checks** and **79 touch/small-screen checks** pass (**814 total**). Coverage includes:
  - giant mountain generation (~13,000 blocks), hardness formula for every generated block, Stone 4..23 HP, Heart 60 HP, Dirt 1 HP
  - regular pickaxe damage 1/2/4/6/9/14; all 18 grade combinations (6 tiers x 3 grades) with exact names, damage, cooldown and hit checks; Reinforced/Military Grade costs; full table total $29,840 Cash
  - lobby start with Cash $0 / Coins $0, Cash wallet label, PICKAXES button, Workshop overlay with all six rows, muted unaffordable styling and explicit "Need $X Cash" rejection with no Cash taken
  - Lobby Mystery Case circle/lid with Cash wording and insufficient-Cash rejection; stepping out closes it
  - Easy run countdown, wallet switching to **COINS**, 4 Wooden hits on regular low Stone, exact HP-panel updates, Iron taking its full HP in swings, timer ticking
  - Coins/auto-sell at Smelter, smoke Rate 42 + fire flare + 20-puff client burst + 2.5s settle, sale toast "12 Coins"
  - mountain Forge temporary tiers: Stone ($100 Coins) -> Iron ($300) -> Gold ($750), stopping at Crystal (1,600 Coins unaffordable); material/colour checks; temporary-tier toast; temporary tier reset back to Wooden at Results; permanent grade applied when reaching a tier in a run (Military Grade Stone in the Hard run)
  - Backpack Tent and Boots Stand paid in Coins, costs/toasts/capacity/stats, unaffordable rejections
  - Workshop from the HUD and Workshop prompt: Wooden Reinforced ($60) -> Military Grade Wooden ($180) with collar / brace + sight + lens + rank-stripe part checks; Stone Reinforced ($150) -> Military Grade Stone ($400); Iron Reinforced ($450); Gold unaffordable rejection; upgrading a non-equipped tier leaves the held tool alone; maxed rows disabled; workshop rejected during a run (both via remote and HUD button)
  - **Excavator and Drill (Power Tools):** costs $20,000 / $25,000 Cash; both out-damage and out-speed Military Grade Diamond (55/0.18s and 90/0.10s vs 35/0.21s at the time - v15 later tuned the Excavator to 55 damage, 0.12s, 5x5); Workshop cards with stats, "Beats Military Grade Diamond" preview, muted unaffordable styling and explicit "Need $X Cash" rejection with no Cash taken; buying each through the UI deducts Cash, flips the row to OWNED + disabled, equips the tool, moves the Pickaxe/other tool to the Backpack, updates the HUD label, and builds all model parts (Excavator motor/cab/glass/arm/bucket/lip/stripe; Drill motor/back/chuck/neon bit/tip/stripes/headlight); Workshop rejects Power Tool actions in the mountain; in a run the Drill one-shots the 60-HP Mountain Heart (single-target) and its 0.10s swing rejects a hit 0.05s later but accepts the next at 0.09s; one Excavator swing breaks all 9 blocks of a 3x3 patch, removes 9 from BlocksLeft and adds all 9 to the backpack + bag value; auto-sell at Results banks those Coins as Cash plus the $500 clear bonus; Excavator + Drill survive Results, the temporary pickaxe reset and Forge-style swaps; the save stores ownsExcavator / ownsDrill, rejoin and respawn restore both tools in the hotbar, a new mid-run joiner gets neither for free, and Smith's $10,160 cannot buy the Excavator (no Cash taken)
  - summit +150 Coins and Heart 1,500 Coins, both banked at Results; HURRY under 60 seconds; natural timer expiry and cleared-run hook; results cash = unspent Coins + clear bonus, breakdown lines for earned/spent/banked/auto-sold/clear; multi-player return flow
  - Lucky Charms & Time Boosts via case rolls (Tester and a preseeded Roller): Cash-only docking, charm payout multiplier, starter-only Time Boost, timer pill bonus chips, Hard 1.6x payout, Coins-vs-Cash separation during the run
  - persistence of Cash, all permanent grades, bags, boots, summits, charms and boosts across rejoin; old schema keys absent; lobby death/respawn keeps grades; mid-run join starts at Regular Wooden; DataStore-off fallback; Smith buying all 12 grade upgrades for $29,840 Cash to verify every tier
  - mobile: PICKAXES button/Workshop overlay with the Excavator + Drill cards and Cash prices, help card mentioning Power Tools, Cash wallet, step-in case, Easy run, 4 touch hold ticks to break 4-HP Stone, 844x390 and 568x320 layouts including the workshop card
  - **retention (v6):** Miner Pass 24-tier table and cumulative gates (30 / 66 / 108 / 270 / 2,376 XP total), Tier 1/3/6/24 rewards and $11,236 track total; 7-day daily table and wrap-around; daily contract pool, deterministic daily triples and unknown-id ignoring; fresh profile $0 and daily-ready snapshot; +2 block / +62 Heart / +40 run / +35 summit XP; claiming locked, valid and duplicate tiers from the server; CLAIM ALL single and multi reward notifications, cash/charm/boost totals and Celebrate FX; contract completion, claim validation and day rollover resets (days 20445, 20448, 20449); save/rejoin restoring Pass XP, claimed tiers, streak, contracts, Cash, Charms and Boosts; desktop UI for the Miner Pass overlay (7 tiles, 3 contracts, 24 rows, progress text, button states, CLAIM ALL, toasts, banners, overlay coordination with help/case/workshop/results); mobile overlay layout at 844x390 and 568x320 with the Pass Mini bar clearing the narrow timer pill
- **Real bugs caught and fixed in earlier/current iterations:**
  - `upright()` returning multiple values broke world building; `ProximityPrompt.MaxDistance` -> `MaxActivationDistance`; `Highlight.OutlineSize` -> `LineThickness`.
  - Missing `local resultsStroke` crashed the Results UI on run end.
  - Time Boost rewards stored 60 boosts instead of 1 (+1 hour per roll); now one boost = +60s.
  - Case circle originally sat in the spawn-to-pads path; moved right. Lobby lanterns floated off the plaza; moved inward.
  - Forge/Pickaxe Workshop split reworked mid-build to match the requested economy: permanent grades use lobby Cash, temporary Forge tiers use mountain Coins, and every run banks unspent Coins at Results.

**Not yet done:** a visual playtest inside real Roblox Studio. In particular the v11 mountains have never been generated in-engine: the four different environments/lighting setups, the lava-vein and cap materials on each mountain, the new ore and Relic glow, the four Mountain Stone pedestals and their placements around the lobby shrine/pads, the world rebuild when the lobby selection changes, the earned Quake Hammer/Frost Laser models and 5x5 quake, and the Ember Core Results line all need one F5 pass. Also the two drivable rigs have never been sat in or driven inside real Roblox: the seat weld carrying the driver as the rig is pivoted, the default movement input filling `ThrottleFloat` / `SteerFloat` on desktop, phone and gamepad, the feel of the drive speeds and tank turns, the Giant Drill's hold-to-drill trigger cadence in-engine, the tunnel walls and camera inside them, and the bay model scales all need one F5 pass. Physics, camera feel, pickaxe grip angle and extra grade parts, Excavator/Drill grip and model scale, hotbar switching, Workshop/Case UI spacing, HUD readability over the lighting, and the 22k-part mountain's load time and frame rate on real devices also still need checking before publishing to Roblox. Offline preview renders (`renders\*.png` in the test workspace) approximate the look; they are not a Studio screenshot.

---

## v15 QoL + performance pass (2027-01-02)

### Quality of life

| Feature | What you see |
|---|---|
| **Swing-area preview** | Every live block the equipped tool will hit on the target's layer is outlined in the world (cyan; the aimed block white). Pickaxes show the same shrinking disc the server carves; the Excavator / Quake Hammer / Rock Blaster show their 5x5 patch; the Drill and Frost Laser show just the target. The target panel adds `Area: N blocks` next to the sell price. |
| **Height / summit meter** | A new bottom row on the top-right mountain panel reads `Layer X / Y  ·  Zm to summit` with a little arrow that rotates to point at the summit. When the backpack is full the row turns amber, reads `... to Smelter` and the arrow points at the Ore Smelter instead. Only visible during a run. |
| **Return to camp / Unstuck** | A `RETURN TO CAMP` button in the bottom-right during runs. The server teleports you to camp, hops you out of any rig first, and enforces a 25-second cooldown; the button counts down as `CAMP IN Ns`. |
| **Underground headlamp** | While any live mountain block still sits above you in your column (a tunnel or under an overhang), one soft warm `PointLight` turns on at your character. It stays off in the open, in the lobby and while driving a rig. |
| **Backpack warning + Forge preview** | From 80% full the ore counter turns amber, flashes `BACKPACK P% FULL  x / y` and shows one toast; at 100% it turns red `BACKPACK FULL`. The Pickaxe Forge panel now adds `Next tier: N blocks at base  ·  M at summit` (or `Top tier: ...` at Diamond) before you spend Coins. |

### Performance

- **Pure-data blocks:** the mountain is now a server table (`blockGrid`) of `{ Ore, Hp, MaxHp, Ix, Iz, K }` entries keyed by cell. There are **no per-block Parts, ore nuggets or glow lights** - the smooth terrain itself is the mountain, painted with custom material slots. Clients receive the whole grid as three packed byte strings (`Ore`, `Hp`, `MaxHp`) through the `GetMountainData` RemoteFunction and the `MountainData` broadcast.
- **Terrain-raycast targeting:** the client aims with a ray against `workspace.Terrain`, nudges the hit point back into the voxel and looks the cell up in its grid copy. Targeting runs at ~25 Hz (cached between probes) instead of every frame.
- **Batched carving:** broken cells are queued and carved out at the end of each swing / rig bite with one `ReadVoxels` + `WriteVoxelChannels` (`SolidOccupancy`) pass per layer, so a 37-block swing is a handful of terrain writes instead of 37 `FillBlock` calls. A per-block `FillBlock` fallback stays in place.
- **Pooled/capped FX:** reusable burst emitters, 8 pooled flash lights, 8 pooled shockwave rings, and a chip pool capped at 40 Parts. A swing's FX budget gives the first 8 breaks the full show and the rest a tiny sparkle; hit bursts are capped at one per 30 ms and floating text / sounds are throttled per swing.

### Power-tool rebalance

| Tool | Damage | Swing | Blocks per swing | Soft-rock rate |
|---|---:|---:|---|---:|
| Military Grade Diamond Pickaxe (best pickaxe) | 35 | 0.21s | 37-block disc at the base, shrinking to 5 at the summit | 1,762 blocks/s at the base, far less up high |
| **Excavator power tool** (v15) | **55** | **0.12s** | **5x5 = up to 25 blocks at every height** | **2,083 blocks/s everywhere** |

- `Shared.PowerTools.Excavator` is now `AreaRadius = 2`, `Cooldown = 0.12` (Damage stays 55) with updated `StatsLine` / `Blurb` and How-to-play text (`Excavator 5x5 dig`).
- The **drivable** Excavator rig, Giant Drill truck and Mole Tank are unchanged (the rig's bucket still bites up to 9 blocks every 0.18s).

### Verification

- `luau-compile --null` exit 0 on `Shared.luau`, `Main.server.luau` and `Client.client.luau`.
- `stylua --check` clean on LF copies of all three scripts.
- `python build/build_rbxlx.py` rebuilt `MineAMountain.rbxlx` and byte-verified the embedded scripts.
- Not yet playtested inside Roblox Studio (see below) - this pass has only been compiled, formatted and built.

---

## v15.1 Bigger mountains (2027-01-02)

Now that v15 removed the per-block Parts and batches carving, every mountain grew by 3-5 blocks of radius and 5-6 layers of height. The front face still meets the trail at `z = 52`, and every grid stays aligned to the 4-stud terrain voxels.

| Mountain | Footprint (columns) | Height (blocks / studs) | Heart layer | Terrain cells | Simulated blocks | Payload per string |
|---|---:|---:|---:|---:|---:|---:|
| Verdant Peak | 43 x 43 (R 21) | 37 / 148 | 20 | 68,413 | ~21,350 | ~67 KB |
| Crimson Mesa | 47 x 47 (R 23) | 40 / 160 | 21 | 88,360 | ~27,600 | ~86 KB |
| Frostspire | 49 x 49 (R 24) | 44 / 176 | 23 | 105,644 | ~33,000 | ~103 KB |
| Emberforge | 51 x 51 (R 25) | 47 / 188 | 25 | 122,247 | ~38,200 | ~119 KB |

- `Shared.Config` defaults match Verdant's new size (`GridRadius = 21`, `PeakHeight = 37`, `CenterZ = -34`, `HeartLayer = 20`, `Locations.Summit = (2, 151, -34)`), and each `Shared.Mountains` entry has its own new `GridRadius`, `PeakHeight`, `CenterZ` and `HeartLayer`.
- `CenterZ` was picked for each mountain so `CenterZ + GridRadius * BlockSize + BlockSize / 2 = 52` (the front outer face of the last voxel row): -34 / -42 / -46 / -50. That keeps the camp, trail, smelter and lobby untouched while the extra size grows sideways and backwards.
- Everything else scaled automatically because it already reads `R`, `Peak` or `CZ`: the terrain write region (corners stay on the 4-stud grid), the packed payload and client grid, terrain-raycast targeting, swing-area preview, altitude HUD, summit dais and flag (`Peak * 4`), arena walls, valley hills, rig bounds, and rig digging/obstacle scans (they clamp to the live `R`).
- Higher peaks mean deeper columns (up to 36 blocks on Verdant, 46 on Emberforge), which lifts the Heart layers to 20 / 21 / 23 / 25 and their HP to 61 / 74 / 91 / 112. Stone now tops out at 26 HP deep down on Verdant. Bigger grids also mean the pickaxe disc stays wider for longer on the way up (Diamond on Verdant: 37 blocks at the base, 25 a quarter up, 21 at halfway, 9 three-quarters up, 5 at the summit).
- Payload stays modest: each packed string is at most 122 KB (Emberforge) and 67 KB on Verdant, about 358 KB total on Emberforge, sent as one `MountainData` broadcast and served to joiners by `GetMountainData`.

### Verification

- `luau-compile --null` exit 0 on `Shared.luau`, `Main.server.luau` and `Client.client.luau`.
- `stylua --check` clean on LF copies of all three scripts.
- `python build/build_rbxlx.py` rebuilt `MineAMountain.rbxlx` and byte-verified the embedded scripts.
- Python heightfield simulation: terrain regions stay aligned to 4-stud voxels on all axes and end at `z = 52` (Verdant x -84..88, z -120..52, y 0..148; Emberforge x -100..104, z -152..52, y 0..188), simulated block counts are 21.3k / 27.6k / 33.0k / 38.2k, top-block occupancies stay valid, and the largest packed string is 122,247 bytes.
- Not yet playtested inside Roblox Studio (see below) - this pass has only been compiled, formatted, built and simulated.

---

## Status & next steps

**Status:** playable v15.1 (2027-01-02). Round-based lobby/case/timer/results loop, lobby Cash vs mountain Coins economy, permanent tier grades in the lobby Pickaxe Workshop, temporary tier upgrades at the mountain Forge, endgame Excavator + Drill Power Tools, height/depth hardness, 4-hit Wooden Stone, smelting smoke, full visual/HUD/FX pass, the retention layer (24-tier Miner Pass, 7-day daily streak, three daily contracts, tier-up banners and confetti), the drivable tracked Excavator, the half-manual Giant Drill truck, the crystal currency with the 10-skill Crystal Skill Tree (I-V roman levels, different costs, cancel/upgrade confirm bar), the v10 vibrant pass (black text outlines, black-outlined wallet icons, brighter palette and world grade), the v11 Mountains & Progression Expansion (Verdant Peak, Crimson Mesa, Frostspire, Emberforge with their own environments, ore tables, new Copper/Silver/Obsidian ores, Relics, Quake Hammer, Frost Laser, Ember Core, Mountain Stones and earned-tool Workshop cards), and the v12 tools & vehicles (the Rock Blaster 5x5 blast launcher and the drivable Mole Tank trench plough), the v13 random run events (Gold Rush, Ore Frenzy, Swift Swing, Deep Charge, Crystal Shower with the small countdown pill under the run timer), and the v13.3 signs/menus/shop pass (hover cards removed, title-only Boots Stand and vehicle labels, vehicle Buy/Drive menus with saved ownership, lobby-only Mountains side menu with M key, How to play button, skillsOverlay crash fix) the v13.4 How to play kiosk + E shortcut, and the v14 smooth terrain + area mining update (smooth Roblox Terrain mountain painted from a continuous heightfield in 4-stud voxels with custom tinted material slots, invisible queryable hitbox blocks, terrain carving on break, box target marker, and pickaxe disc area mining that grows per tier and shrinks with elevation down to a 5-block plus at the summit), and the v15 QoL + performance pass (pure-data block grid with no per-block Parts/nuggets/lights, batched terrain carving, pooled FX, ~25 Hz targeting, swing-area preview with "Area: N blocks", height/summit meter with waypoint arrow, Return to camp button with 25s cooldown, underground headlamp, 80% backpack warning + toast, Forge next-tier area preview, the 5x5 / 0.12s Excavator power-tool rebalance, and the v15.1 bigger-mountains pass (about 50% larger footprints and 5-6 extra layers per mountain, Heart layers 20 / 21 / 23 / 25, front faces still at z = 52) are complete; not yet published to Roblox or visually playtested in Studio.

**Suggested next steps:**
1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5 and start a run: confirm the bigger mountain shows as smooth terrain (not cubes) with no per-block Parts or glow lights, the Output prints `Mountain built: ~21,300 blocks, smooth terrain=true` on Verdant Peak, the summit dais/flag sit at the new height, aiming at a block outlines the whole swing patch (cyan, aimed block white) and the target panel shows `Area: N blocks`.
2. Check the v15 HUD: `Layer X / Y · Zm to summit` + arrow (Verdant should read `Y = 37`), `RETURN TO CAMP` (25s countdown), headlamp inside a tunnel, amber `BACKPACK 80% FULL` warning + toast, arrow switching to the Smelter at 100%, and the Forge `Next tier: N blocks at base · M at summit` line. Hold-click mining should carve a 37-block disc with a single-frame hitch at most, and the Excavator power tool should carve a 5x5 patch every 0.12s; check the bigger terrain build time and frame rate.
3. If anything looks off in Studio, send the red Output line - the terrain build falls back to solid blocks automatically if slots or the voxel write fail.
4. Do the v12/v11 pass: drive the Mole Tank trench, buy the Rock Blaster and blast a 5x5 area, then Crimson Mesa / Frostspire / Emberforge relics and rewards.
5. Tune area sizes via `AreaRadius` on each pickaxe in `Shared.luau`, or events via `Shared.RandomEvents`.
6. Publish the place to Roblox and record the live URL here.
