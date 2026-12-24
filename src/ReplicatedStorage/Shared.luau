--[[
	Shared - configuration and content tables used by both the server and the client.

	Everything about ores, pickaxes, backpacks, boots and camp locations lives
	here, so balancing the game only means editing this one file.
]]

local Shared = {}

Shared.Config = {
	BlockSize = 5,
	GridRadius = 12, -- columns span -12..12 (a 25 x 25 footprint, clipped to a circle)
	PeakHeight = 22, -- blocks tall; 22 * 5 = 110 studs above the valley floor
	CenterX = 0,
	CenterZ = -8,
	Reach = 20, -- how far from your character a block can be mined
	SellRadius = 15, -- walk this close to the smelter (covers the camp path) and ore sells automatically
	SummitRadius = 10.5,
	SummitReward = 150,
	ClearBonus = 500,
	RebuildDelay = 6,
	SaveInterval = 45,
	HeartLayer = 11, -- layer where the Mountain Heart hides in the central column
}

-- Where the camp buildings and the summit sit in the world. The server builds
-- them here and the client uses the same points to show camp hints.
Shared.Locations = {
	Spawn = Vector3.new(0, 4, 93),
	Smelter = Vector3.new(14, 0, 80),
	Forge = Vector3.new(-14, 0, 80),
	Backpacks = Vector3.new(-24, 0, 92),
	Boots = Vector3.new(24, 0, 92),
	Summit = Vector3.new(0, 113, -8),
}

-- Every breakable block type. "Value" is what one block sells for, "Hardness"
-- is how many hits it takes with a Rusty Pickaxe (damage 1).
Shared.Blocks = {
	Dirt = {
		Name = "Dirt",
		Value = 1,
		Hardness = 1,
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
		Hardness = 1,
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
		Hardness = 2,
		Color = Color3.fromRGB(72, 76, 86),
		Accent = Color3.fromRGB(22, 22, 26),
		IconColor = Color3.fromRGB(46, 48, 56),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Slate,
		Nuggets = 3,
		Shard = false,
	},
	Iron = {
		Name = "Iron Ore",
		Value = 10,
		Hardness = 3,
		Color = Color3.fromRGB(120, 110, 102),
		Accent = Color3.fromRGB(214, 146, 92),
		IconColor = Color3.fromRGB(214, 146, 92),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Metal,
		Nuggets = 3,
		Shard = false,
	},
	Gold = {
		Name = "Gold Ore",
		Value = 22,
		Hardness = 4,
		Color = Color3.fromRGB(124, 116, 98),
		Accent = Color3.fromRGB(255, 202, 64),
		IconColor = Color3.fromRGB(255, 202, 64),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Metal,
		Nuggets = 3,
		Shard = false,
	},
	Amethyst = {
		Name = "Amethyst",
		Value = 45,
		Hardness = 6,
		Color = Color3.fromRGB(92, 76, 112),
		Accent = Color3.fromRGB(186, 100, 255),
		IconColor = Color3.fromRGB(186, 100, 255),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 3,
		Shard = true,
	},
	Diamond = {
		Name = "Diamond",
		Value = 90,
		Hardness = 9,
		Color = Color3.fromRGB(88, 112, 128),
		Accent = Color3.fromRGB(112, 238, 255),
		IconColor = Color3.fromRGB(112, 238, 255),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 3,
		Shard = true,
	},
	Heart = {
		Name = "Mountain Heart",
		Value = 1500,
		Hardness = 25,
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

-- Index 1 is the starting tier; each next entry is bought at its station.
Shared.Pickaxes = {
	{
		Name = "Rusty Pickaxe",
		Cost = 0,
		Damage = 1,
		Cooldown = 0.42,
		HeadColor = Color3.fromRGB(164, 112, 74),
		HeadMaterial = Enum.Material.Metal,
	},
	{
		Name = "Iron Pickaxe",
		Cost = 150,
		Damage = 2,
		Cooldown = 0.4,
		HeadColor = Color3.fromRGB(200, 206, 218),
		HeadMaterial = Enum.Material.Metal,
	},
	{
		Name = "Gold Pickaxe",
		Cost = 400,
		Damage = 3,
		Cooldown = 0.35,
		HeadColor = Color3.fromRGB(255, 200, 62),
		HeadMaterial = Enum.Material.Metal,
	},
	{
		Name = "Crystal Pickaxe",
		Cost = 900,
		Damage = 5,
		Cooldown = 0.31,
		HeadColor = Color3.fromRGB(188, 104, 255),
		HeadMaterial = Enum.Material.Neon,
	},
	{
		Name = "Diamond Pickaxe",
		Cost = 2000,
		Damage = 8,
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
