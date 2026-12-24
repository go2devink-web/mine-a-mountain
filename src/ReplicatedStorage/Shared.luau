--[[
	Shared - configuration and content tables used by both the server and the client.

	Everything about ores, pickaxes, backpacks, boots, run difficulties, the
	lobby Mystery Case and world locations lives here, so balancing the game
	only means editing this one file.
]]

local Shared = {}

Shared.Config = {
	BlockSize = 5,
	GridRadius = 18, -- columns span -18..18 (a 37 x 37 footprint, clipped to a circle)
	PeakHeight = 32, -- blocks tall; 32 * 5 = 160 studs above the valley floor
	CenterX = 0,
	CenterZ = -40, -- keeps the mountain's front edge at z = 52.5, just past the trail
	Reach = 20, -- how far from your character a block can be mined
	SellRadius = 15, -- walk this close to the smelter (covers the camp path) and ore sells automatically
	SummitRadius = 10.5,
	SummitReward = 150,
	ClearBonus = 500,
	SaveInterval = 45,
	HeartLayer = 17, -- layer where the Mountain Heart hides in the central column
	StartCountdown = 5, -- seconds between choosing a difficulty and the timer starting
	ResultsDuration = 12, -- seconds the results screen stays before auto-returning to the lobby
	-- Hardness climbs as you go higher up the mountain or deeper into it.
	-- Extra HP = round(elevation * HeightHardnessBonus + depth * DepthHardnessBonus),
	-- where elevation is 0 at the bottom layer and 1 at the top (summit), and
	-- depth is the number of blocks down from that column's surface.
	HeightHardnessBonus = 12, -- a summit surface Stone block has 4 + 12 = 16 HP
	DepthHardnessBonus = 0.6, -- a bottom-layer block 31 deep has 4 + 19 = 23 HP
}

-- Where the arena camp buildings and the summit sit. The server builds them
-- here and the client uses the same points to show camp hints.
Shared.Locations = {
	Spawn = Vector3.new(0, 4.5, 93),
	Smelter = Vector3.new(14, 0, 80),
	Forge = Vector3.new(-14, 0, 80),
	Backpacks = Vector3.new(-24, 0, 92),
	Boots = Vector3.new(24, 0, 92),
	Summit = Vector3.new(0, 163, -40),
}

-- The lobby is a separate plaza south of the arena. Players wait here between
-- runs, roll the Mystery Case and choose a difficulty.
Shared.Lobby = {
	Center = Vector3.new(0, 1, 190),
	Spawn = Vector3.new(0, 4.5, 206),
	Case = Vector3.new(17, 1, 194), -- off to the right of the spawn-to-pads path
	CaseRadius = 6.5,
	Pads = {
		Easy = Vector3.new(-14, 1, 176),
		Medium = Vector3.new(0, 1, 172),
		Hard = Vector3.new(14, 1, 176),
	},
}

-- Less time = harder = bigger cash multiplier. The timer counts down from the
-- listed minutes (plus any Time Boosts the player who starts the run owns).
Shared.Difficulties = {
	Easy = {
		Key = "Easy",
		Name = "EASY",
		Minutes = 30,
		Seconds = 1800,
		Multiplier = 1.0,
		Color = Color3.fromRGB(120, 235, 150),
		Blurb = "relaxed dig",
	},
	Medium = {
		Key = "Medium",
		Name = "MEDIUM",
		Minutes = 20,
		Seconds = 1200,
		Multiplier = 1.25,
		Color = Color3.fromRGB(255, 190, 80),
		Blurb = "1.25x cash",
	},
	Hard = {
		Key = "Hard",
		Name = "HARD",
		Minutes = 15,
		Seconds = 900,
		Multiplier = 1.6,
		Color = Color3.fromRGB(255, 108, 118),
		Blurb = "1.6x cash",
	},
}

Shared.DifficultyOrder = { "Easy", "Medium", "Hard" }

-- The lobby Mystery Case. Each roll costs RollCost and picks one reward using
-- the weights below (they add up to 100, so a weight is also its % chance).
Shared.Case = {
	RollCost = 150,
	Rewards = {
		{
			Key = "Cash",
			Name = "Cash",
			Kind = "cash",
			Amount = 200,
			Weight = 40,
			Color = Color3.fromRGB(120, 235, 150),
			Blurb = "+$200",
		},
		{
			Key = "MoreCash",
			Name = "More Cash",
			Kind = "cash",
			Amount = 500,
			Weight = 27,
			Color = Color3.fromRGB(110, 225, 255),
			Blurb = "+$500",
		},
		{
			Key = "ALotOfCash",
			Name = "A Lot of Cash",
			Kind = "cash",
			Amount = 1500,
			Weight = 13,
			Color = Color3.fromRGB(255, 190, 80),
			Blurb = "+$1,500",
		},
		{
			Key = "LuckyCharm",
			Name = "Lucky Charm",
			Kind = "charm",
			Amount = 1,
			Weight = 12,
			Color = Color3.fromRGB(204, 146, 255),
			Blurb = "Next run: +25% ore cash",
		},
		{
			Key = "TimeBoost",
			Name = "Time Boost",
			Kind = "time",
			Amount = 60,
			Weight = 8,
			Color = Color3.fromRGB(255, 112, 164),
			Blurb = "Next run: +60 seconds",
		},
	},
}

-- Every breakable block type. "Value" is what one block sells for. "Hardness"
-- is the block's base HP at the lowest, surface level; the Wooden Pickaxe does
-- 1 damage, so base Stone (4 HP) takes 4 Wooden hits. Hardness then climbs with
-- height and depth (see Shared.blockHardness). Dirt does not scale.
Shared.Blocks = {
	Dirt = {
		Name = "Dirt",
		Value = 1,
		Hardness = 1,
		Scales = false,
		Color = Color3.fromRGB(112, 82, 54),
		TopColor = Color3.fromRGB(88, 140, 70),
		Accent = Color3.fromRGB(88, 140, 70),
		IconColor = Color3.fromRGB(88, 140, 70),
		Material = Enum.Material.Ground,
		TopMaterial = Enum.Material.Grass,
		AccentMaterial = Enum.Material.SmoothPlastic,
		Nuggets = 0,
		Shard = false,
	},
	Stone = {
		Name = "Stone",
		Value = 2,
		Hardness = 4,
		Color = Color3.fromRGB(126, 132, 142),
		Accent = Color3.fromRGB(164, 170, 180),
		IconColor = Color3.fromRGB(150, 156, 166),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Slate,
		Nuggets = 0,
		Shard = false,
	},
	Coal = {
		Name = "Coal",
		Value = 5,
		Hardness = 5,
		Color = Color3.fromRGB(72, 76, 86),
		Accent = Color3.fromRGB(22, 22, 26),
		IconColor = Color3.fromRGB(46, 48, 56),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Slate,
		Nuggets = 2,
		Shard = false,
	},
	Iron = {
		Name = "Iron Ore",
		Value = 10,
		Hardness = 6,
		Color = Color3.fromRGB(120, 110, 102),
		Accent = Color3.fromRGB(214, 146, 92),
		IconColor = Color3.fromRGB(214, 146, 92),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Metal,
		Nuggets = 2,
		Shard = false,
	},
	Gold = {
		Name = "Gold Ore",
		Value = 22,
		Hardness = 8,
		Color = Color3.fromRGB(124, 116, 98),
		Accent = Color3.fromRGB(255, 202, 64),
		IconColor = Color3.fromRGB(255, 202, 64),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Metal,
		Nuggets = 2,
		Shard = false,
	},
	Amethyst = {
		Name = "Amethyst",
		Value = 45,
		Hardness = 11,
		Color = Color3.fromRGB(92, 76, 112),
		Accent = Color3.fromRGB(186, 100, 255),
		IconColor = Color3.fromRGB(186, 100, 255),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 2,
		Shard = true,
	},
	Diamond = {
		Name = "Diamond",
		Value = 90,
		Hardness = 15,
		Color = Color3.fromRGB(88, 112, 128),
		Accent = Color3.fromRGB(112, 238, 255),
		IconColor = Color3.fromRGB(112, 238, 255),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 2,
		Shard = true,
	},
	Heart = {
		Name = "Mountain Heart",
		Value = 1500,
		Hardness = 45,
		Color = Color3.fromRGB(104, 24, 48),
		Accent = Color3.fromRGB(255, 90, 112),
		IconColor = Color3.fromRGB(255, 90, 112),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 5,
		Shard = true,
		Glow = true,
	},
}

-- Index 1 is the starting tier; each next entry is bought at the Pickaxe Forge.
-- Damage is the only thing that speeds up breaking blocks: Wooden 1, Stone 2,
-- Iron 4, Gold 6, Crystal 9, Diamond 14. Example hit counts: 4-HP low Stone
-- goes 4 -> 2 -> 1 -> 1 -> 1 -> 1; a 23-HP deep Stone goes 23 -> 12 -> 6 -> 4 -> 3 -> 2.
Shared.Pickaxes = {
	{
		Name = "Wooden Pickaxe",
		Cost = 0,
		Damage = 1,
		Cooldown = 0.42,
		HeadColor = Color3.fromRGB(176, 124, 74),
		HeadMaterial = Enum.Material.Wood,
	},
	{
		Name = "Stone Pickaxe",
		Cost = 100,
		Damage = 2,
		Cooldown = 0.4,
		HeadColor = Color3.fromRGB(156, 160, 170),
		HeadMaterial = Enum.Material.Slate,
	},
	{
		Name = "Iron Pickaxe",
		Cost = 300,
		Damage = 4,
		Cooldown = 0.36,
		HeadColor = Color3.fromRGB(200, 206, 218),
		HeadMaterial = Enum.Material.Metal,
	},
	{
		Name = "Gold Pickaxe",
		Cost = 750,
		Damage = 6,
		Cooldown = 0.33,
		HeadColor = Color3.fromRGB(255, 200, 62),
		HeadMaterial = Enum.Material.Metal,
	},
	{
		Name = "Crystal Pickaxe",
		Cost = 1600,
		Damage = 9,
		Cooldown = 0.3,
		HeadColor = Color3.fromRGB(188, 104, 255),
		HeadMaterial = Enum.Material.Neon,
	},
	{
		Name = "Diamond Pickaxe",
		Cost = 3500,
		Damage = 14,
		Cooldown = 0.27,
		HeadColor = Color3.fromRGB(112, 238, 255),
		HeadMaterial = Enum.Material.Neon,
	},
}

Shared.Backpacks = {
	{ Name = "Canvas Backpack", Capacity = 30, Cost = 0 },
	{ Name = "Leather Pack", Capacity = 50, Cost = 100 },
	{ Name = "Miner's Pack", Capacity = 85, Cost = 250 },
	{ Name = "Expedition Pack", Capacity = 130, Cost = 550 },
	{ Name = "Titan Pack", Capacity = 220, Cost = 1200 },
}

Shared.Boots = {
	{ Name = "Hiking Boots", Speed = 16, Jump = 66, Cost = 0 },
	{ Name = "Climber's Boots", Speed = 20, Jump = 70, Cost = 120 },
	{ Name = "Summit Boots", Speed = 24, Jump = 74, Cost = 300 },
	{ Name = "Skyrunner Boots", Speed = 29, Jump = 79, Cost = 650 },
}

-- Extra HP added by height and depth. Rounded to the nearest whole hit point.
function Shared.hardnessBonus(elevation, depth)
	local bonus = elevation * Shared.Config.HeightHardnessBonus + depth * Shared.Config.DepthHardnessBonus
	return math.floor(bonus + 0.5)
end

-- Starting HP of a block at an elevation (0 = bottom layer, 1 = summit) and a
-- depth below its column's surface (0 = on the surface).
function Shared.blockHardness(blockKey, elevation, depth)
	local def = Shared.Blocks[blockKey]
	if not def then
		return 1
	end
	if def.Scales == false then
		return def.Hardness
	end
	return def.Hardness + Shared.hardnessBonus(elevation or 0, depth or 0)
end

-- Total sale value of a backpack table shaped like { Coal = 4, Gold = 1 }.
function Shared.bagValue(bag)
	local total = 0
	for key, count in pairs(bag) do
		local block = Shared.Blocks[key]
		if block then
			total += block.Value * count
		end
	end
	return total
end

return Shared
