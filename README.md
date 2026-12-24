# Mine a Mountain

A complete, self-contained Roblox mining game: **dig anywhere into a 110-stud voxel mountain, haul ore back to camp, upgrade your pickaxe, backpack and boots, climb to the summit flag, hunt the hidden Mountain Heart, and clear the whole mountain to make a fresh one rise.**

Zero external assets. Every block, tree, cloud, building, pickaxe, particle and pixel of HUD is built from Luau code at run time.

![status](https://img.shields.io/badge/status-playable%20v1-ffbe50)
![engine](https://img.shields.io/badge/engine-Roblox-6ee1ff)
![players](https://img.shields.io/badge/players-1%2B%20co--op-78eb96)

---

## Play it right now (no coding)

1. Download **[MineAMountain.rbxlx](MineAMountain.rbxlx)** from this repo.
2. Double-click it. Roblox Studio opens with the whole game inside.
3. Press **F5** (or click Play). When the **HOW TO PLAY** card appears, click **LET'S DIG**.

That's it. There is nothing else to install and no models or assets to import.

> A `.rbxlx` file is a Roblox **place** - the same kind of file Studio saves. The whole valley, camp, mountain, pickaxe, HUD and game logic live inside it. The first time you play, Studio may ask you to save the place; that is normal.

---

## Controls

| Action | Desktop | Phone / tablet | Gamepad |
|---|---|---|---|
| **Mine** | Hold left click on a mountain block | Aim with the center dot, then hold the **MINE** button | Hold **X** or **R2** while looking at a block |
| **Sell ore** | Walk close to the **Ore Smelter** at camp - it sells automatically | Same | Same |
| **Use a camp station** | Press **E** at the on-screen prompt | Tap the on-screen prompt | Press **X** at the prompt |
| **Equip pickaxe** | It is equipped automatically; press **1** or use the hotbar if you unequip it | Tap the pickaxe slot in the hotbar | Use the hotbar |

The bottom of the screen always tells you what to do next:
- aiming at a block shows its name, value and health bar
- standing at a camp station shows the next upgrade and whether you can afford it
- a full backpack tells you to go to the Smelter

---

## How a session plays

1. **Mine.** Hold click (or MINE) on any block within reach. Blocks crack down hit by hit and burst into debris, sparks, a sound and a floating `+1 [ore]` popup. Your pickaxe swings faster and hits harder as you upgrade it.
2. **Fill your backpack.** Every broken block takes one backpack slot. When the backpack is full, mining pauses and the hint at the bottom tells you to sell. The backpack bar lives in the top-left panel.
3. **Sell at camp.** Walk back down the trail. Getting within 15 studs of the **Ore Smelter** sells everything in your backpack automatically and pays coins.
4. **Upgrade at the three camp stations.**
   - **Pickaxe Forge** - faster, stronger pickaxes (five tiers, from Rusty to Diamond).
   - **Backpack Tent** - carry more ore per trip (from 30 up to 220 blocks).
   - **Boots Stand** - run faster and jump higher (useful for climbing and for hopping between mountain terraces).
5. **Climb the summit.** The flat 3 x 3 block top of the mountain holds a round stone dais, a glowing flag and a bright beacon you can see from camp. Reach the top and you earn **+$150**, once per mountain per player. Everyone sees a **SUMMIT REACHED!** banner.
6. **Find the Mountain Heart.** One legendary block worth **$1,500** hides at the centre of the mountain, on layer 11 of 22. It glows, and breaking it sends a burst across the screen with a **MOUNTAIN HEART FOUND!** banner for the whole server. The HUD tracks whether it is still hidden or already found.
7. **Clear the mountain.** When the last block breaks, every player gets **+$500**, everyone respawns at camp, and a brand new mountain grows six seconds later with fresh ore veins and a new Mountain Heart. The summit reward resets too.

The top-right panel tracks **MOUNTAIN EXCAVATED %**, how many blocks are left, and the Heart status.

---

## Blocks and ores

Ore odds get richer the higher you go and the deeper inside the mountain a block sits, and ores have a small chance to spread into neighbouring stone to form little veins. Every mountain has roughly 4,000 blocks and exactly one Mountain Heart.

| Block | Sells for | HP with Rusty Pick | Where it lives |
|---|---:|---:|---|
| Dirt | $1 | 1 hit | Grass-topped blocks on the lower slopes, plus soil just beneath them |
| Stone | $2 | 1 hit | Everywhere - the bulk of the mountain |
| Coal | $5 | 2 hits | Common near the surface and everywhere at depth |
| Iron Ore | $10 | 3 hits | Fairly common, more likely deeper and higher |
| Gold Ore | $22 | 4 hits | Deeper, higher and nearer the centre of the mountain |
| Amethyst | $45 | 6 hits | Deep, high or central blocks; grows as neon crystal shards |
| Diamond | $90 | 9 hits | Rare - deepest, highest, most central rock; neon crystal shards |
| Mountain Heart | $1,500 | 25 hits | One per mountain, at the exact centre on layer 11 |

A pickaxe's **Damage** is subtracted from a block's remaining HP on every accepted swing. The Rusty Pickaxe does 1 damage, so "HP = hits" for it; an Iron Pickaxe (2 damage) cuts those hit counts roughly in half, and a Diamond Pickaxe (8 damage) cracks even a Mountain Heart in four swings.

**Ore visuals:** base blocks use varied stone/dirt colours and materials. Each ore block gets 3 extra ore pieces (5 on the Mountain Heart) placed first on faces that are actually exposed to the outside of the mountain, so veins are visible from the trail before you start digging.

---

## Upgrades

### Pickaxe Forge

| Pickaxe | Cost | Damage | Seconds between swings |
|---|---:|---:|---:|
| Rusty Pickaxe | Free (starting tool) | 1 | 0.42 |
| Iron Pickaxe | $150 | 2 | 0.40 |
| Gold Pickaxe | $400 | 3 | 0.35 |
| Crystal Pickaxe | $900 | 5 | 0.31 |
| Diamond Pickaxe | $2,000 | 8 | 0.27 |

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

Regular Roblox jump power is 50 (about a 6-stud jump). Hiking Boots start at 66 (about an 11-stud jump), which clears the mountain's 5-stud voxel steps and even its 10-stud terraces comfortably; even without boots, 5-stud steps are climbable.

---

## Camp map

The trail runs straight from the spawn pad toward the mountain, which sits at the centre of the valley `(0, -8)` and reaches `y = 110`.

| Place | Position (x, y, z) | What happens there |
|---|---|---|
| Spawn pad | (0, 0.6, 93) | You respawn here |
| Ore Smelter | (14, 0, 80) | Auto-sell within 15 studs; "Sell Ore" prompt |
| Pickaxe Forge | (-14, 0, 80) | Anvil, glowing firebox, display rack and quench barrel |
| Backpack Tent | (-24, 0, 92) | A-frame canvas tent with a table of display backpacks |
| Boots Stand | (24, 0, 92) | Striped-awning stall with boots on the counter |
| Campfire | (-10.5, 0, 71) | Warm light, embers and two log benches beside the trail |
| Summit dais | (0, 110, -8) | Flag, beacon, lanterns and a 10.5-stud climb-claim radius |
| Mountain Heart | (0, 57.5, -8) | Inside the central column on layer 11 |

The camp layout was checked so station slabs, lantern posts, the campfire, trail flagstones and crates do not overlap.

---

## Saving

Progress is saved with Roblox **DataStoreService** (`MineAMountain_v1`):

- coins
- pickaxe tier, backpack tier, boots tier
- number of summits claimed
- lifetime ore mined, blocks mined and trips sold
- the backpack itself is **not** saved (it is session-only)

If DataStore is unavailable - for example, in Studio with **Enable Studio Access to API Services** turned off, or in a local test - every save/load is wrapped in `pcall` and the game quietly runs as session-only instead of erroring. In a published Roblox experience, progress persists between visits.

Leaderstats shown in the Roblox player list: **Coins**, **Ore** (current backpack count) and **Summits**.

---

## Files

```
MineAMountain.rbxlx                     <- open this in Roblox Studio (one-click place)
default.project.json                    <- Rojo project for live-sync editing
stylua.toml                             <- formatter settings
build/build_rbxlx.py                    <- packs the three scripts into MineAMountain.rbxlx
src/ReplicatedStorage/Shared.luau       <- balance tables: blocks, pickaxes, backpacks, boots, locations
src/ServerScriptService/Main.server.luau<- world builder, mountain generator, mining, economy, saving
src/StarterPlayer/StarterPlayerScripts/Client.client.luau <- HUD, input, aim highlight, FX, sounds
README.md                               <- this file
WORKLOG.md                              <- dated record of what changed and what's next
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

Almost everything you would want to tune lives in [`src/ReplicatedStorage/Shared.luau`](src/ReplicatedStorage/Shared.luau): ore values and hardness, pickaxe damage/cost/cooldown, backpack capacities, boot speed/jump, sell radius, summit reward, clear bonus and rebuild delay. Mountain shape and ore odds live in `generateMountain` / `rollOre` in `Main.server.luau`.

---

## Verification

This machine does not have Roblox Studio opened during the build, so verification was done with local tools plus an offline mock of Roblox:

- **Luau compiler:** all three scripts compile with `luau-compile` (exit 0).
- **Formatter:** `stylua` runs clean with the repo's `stylua.toml`.
- **Roblox API check:** every `Enum.*`, class name, property and method used in the three scripts was checked against the Roblox API dump (8 MB, 978 classes, 682 enums). This caught and fixed two real typos: `ProximityPrompt.MaxDistance` -> `MaxActivationDistance`, and `Highlight.OutlineSize` -> `LineThickness`.
- **Place file:** `python build/build_rbxlx.py` validates the XML and verifies all three embedded scripts are byte-identical to source; `rojo build` also succeeds.
- **Offline mock playthrough:** the real `Shared`, server and client sources were run together against a mock Roblox runtime: **189 checks** for the desktop flow and **28 checks** for touch/small screens, all passing. Covered:
  - world and mountain generation (~4,000 blocks, 30 diamonds, 70 amethyst, 166 gold, 398 iron, 528 coal, one Heart in the test seed)
  - target highlight, target panel, 1-hit Stone, 3-hit Iron with updating HP bar
  - bag full client hint + server rejection, auto-sell at the Smelter, coins and HUD updates
  - Pickaxe Forge, Backpack Tent and Boots Stand upgrades, including re-equipping the new pickaxe, stat changes, rejected unaffordable upgrades and empty-smelter prompt
  - summit claim, no double claim, banner and fade
  - Mountain Heart mining, `$1,500` payout, banners and HUD state
  - mountain clear bonus, respawn, rebuild with a new seed/heart, progress reset and re-claimable summit
  - persistence across rejoin, death/respawn, and DataStore-unavailable fallback
  - mobile MINE button, center-dot aiming, reticle, shifted bottom panels, and responsive layout at 844x390 and 568x320
- The mock found and fixed two bugs during the build: a helper returning three values where one CFrame was expected (which broke camp building at run time), and a first-swing cooldown edge case when `os.clock()` starts near zero.

**Not yet done:** a visual playtest inside real Roblox Studio. Physics, camera feel, tool grip angle, lighting and UI rendering should get one quick F5 check on this machine or another one before publishing to Roblox.

---

## Status & next steps

**Status:** playable v1 (2026-12-24). Source, one-click Studio place and docs are complete; not yet published to Roblox or visually playtested in Studio.

**Suggested next steps:**
1. Open `MineAMountain.rbxlx` in Roblox Studio, press F5, and play a quick trip: mine, sell, upgrade, climb.
2. Check the pickaxe grip/swing and the mountain's lighting/materials; tune numbers in `Shared.luau` or `Main.server.luau`.
3. Publish the place to Roblox and add the live link here.
4. Future ideas: daily ore challenges, more pickaxe tiers, cosmetic trails, a cave or second mountain biome.
