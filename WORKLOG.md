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
