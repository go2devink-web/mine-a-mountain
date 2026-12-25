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
	Workshop = Vector3.new(-17, 1, 194), -- Pickaxe Workshop, mirrored on the left side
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
		Blurb = "1.0x Coins from ore - relaxed dig",
	},
	Medium = {
		Key = "Medium",
		Name = "MEDIUM",
		Minutes = 20,
		Seconds = 1200,
		Multiplier = 1.25,
		Color = Color3.fromRGB(255, 190, 80),
		Blurb = "1.25x Coins from ore - shorter run",
	},
	Hard = {
		Key = "Hard",
		Name = "HARD",
		Minutes = 15,
		Seconds = 900,
		Multiplier = 1.6,
		Color = Color3.fromRGB(255, 108, 118),
		Blurb = "1.6x Coins from ore - fast run",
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
			Blurb = "Next run: +25% Coins from ore",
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
		Accent = Color3.fromRGB(242, 162, 96),
		IconColor = Color3.fromRGB(242, 162, 96),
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
		Accent = Color3.fromRGB(255, 216, 64),
		IconColor = Color3.fromRGB(255, 216, 64),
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
		Accent = Color3.fromRGB(206, 112, 255),
		IconColor = Color3.fromRGB(206, 112, 255),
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
		Accent = Color3.fromRGB(126, 246, 255),
		IconColor = Color3.fromRGB(126, 246, 255),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 2,
		Shard = true,
	},
	Crystal = {
		Name = "Crystal",
		Value = 0, -- never sold: breaking one adds Crystals straight to the wallet
		Hardness = 13,
		Color = Color3.fromRGB(60, 74, 118),
		Accent = Color3.fromRGB(106, 176, 255),
		IconColor = Color3.fromRGB(106, 176, 255),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 3,
		Shard = true,
		Glow = true,
	},
	Heart = {
		Name = "Mountain Heart",
		Value = 1500,
		Hardness = 45,
		Color = Color3.fromRGB(104, 24, 48),
		Accent = Color3.fromRGB(255, 96, 124),
		IconColor = Color3.fromRGB(255, 96, 124),
		Material = Enum.Material.Slate,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 5,
		Shard = true,
		Glow = true,
	},
}

-- Index 1 is the starting tier. Regular tiers unlock in order; each tier can
-- then be upgraded on its own to Reinforced and finally Military Grade in the
-- Pickaxe Workshop menu. Base stats are the Regular grade.
Shared.Pickaxes = {
	{
		Name = "Wooden Pickaxe",
		Cost = 0,
		ReinforceCost = 60,
		MilitaryCost = 180,
		Damage = 1,
		Cooldown = 0.42,
		HeadColor = Color3.fromRGB(176, 124, 74),
		HeadMaterial = Enum.Material.Wood,
	},
	{
		Name = "Stone Pickaxe",
		Cost = 100,
		ReinforceCost = 150,
		MilitaryCost = 400,
		Damage = 2,
		Cooldown = 0.4,
		HeadColor = Color3.fromRGB(156, 160, 170),
		HeadMaterial = Enum.Material.Slate,
	},
	{
		Name = "Iron Pickaxe",
		Cost = 300,
		ReinforceCost = 450,
		MilitaryCost = 1100,
		Damage = 4,
		Cooldown = 0.36,
		HeadColor = Color3.fromRGB(200, 206, 218),
		HeadMaterial = Enum.Material.Metal,
	},
	{
		Name = "Gold Pickaxe",
		Cost = 750,
		ReinforceCost = 1100,
		MilitaryCost = 2500,
		Damage = 6,
		Cooldown = 0.33,
		HeadColor = Color3.fromRGB(255, 200, 62),
		HeadMaterial = Enum.Material.Metal,
	},
	{
		Name = "Crystal Pickaxe",
		Cost = 1600,
		ReinforceCost = 2400,
		MilitaryCost = 5500,
		Damage = 9,
		Cooldown = 0.3,
		HeadColor = Color3.fromRGB(188, 104, 255),
		HeadMaterial = Enum.Material.Neon,
	},
	{
		Name = "Diamond Pickaxe",
		Cost = 3500,
		ReinforceCost = 5000,
		MilitaryCost = 11000,
		Damage = 14,
		Cooldown = 0.27,
		HeadColor = Color3.fromRGB(112, 238, 255),
		HeadMaterial = Enum.Material.Neon,
	},
}

-- Grade 1 is Regular, 2 is Reinforced, 3 is Military Grade. Damage is the only
-- thing that changes how many hits a block takes; higher grades hit harder and
-- swing faster. Example: 4-HP low Stone takes 4 hits with Wooden Regular,
-- 2 with Wooden Reinforced or Stone Regular/Reinforced, and 1 from Iron Regular
-- or Military Grade Stone onward.
Shared.PickaxeGrades = {
	{
		Key = "Regular",
		Name = "Regular",
		DamageMultiplier = 1.0,
		CooldownMultiplier = 1.0,
	},
	{
		Key = "Reinforced",
		Name = "Reinforced",
		DamageMultiplier = 1.5,
		CooldownMultiplier = 0.9,
	},
	{
		Key = "Military",
		Name = "Military Grade",
		DamageMultiplier = 2.5,
		CooldownMultiplier = 0.78,
	},
}

function Shared.pickaxeStats(tierIndex, gradeIndex)
	local base = Shared.Pickaxes[tierIndex] or Shared.Pickaxes[1]
	local grade = Shared.PickaxeGrades[gradeIndex] or Shared.PickaxeGrades[1]
	local damage = math.max(1, math.floor(base.Damage * grade.DamageMultiplier + 0.5))
	local cooldown = math.floor(base.Cooldown * grade.CooldownMultiplier * 100 + 0.5) / 100
	return damage, cooldown
end

function Shared.pickaxeName(tierIndex, gradeIndex)
	local base = Shared.Pickaxes[tierIndex] or Shared.Pickaxes[1]
	local tierWord = base.Name:gsub(" Pickaxe$", "")
	if gradeIndex >= 3 then
		return "Military Grade " .. tierWord .. " Pickaxe"
	elseif gradeIndex == 2 then
		return tierWord .. " Reinforced Pickaxe"
	end
	return base.Name
end

-- Cost of the next grade for a tier (Regular -> Reinforced -> Military Grade).
function Shared.pickaxeUpgradeCost(tierIndex, currentGrade)
	local base = Shared.Pickaxes[tierIndex]
	if not base then
		return nil
	end
	if currentGrade <= 1 then
		return base.ReinforceCost
	elseif currentGrade == 2 then
		return base.MilitaryCost
	end
	return nil
end

-- Colours and materials used to build (and preview) a graded pickaxe.
function Shared.pickaxeVisual(tierIndex, gradeIndex)
	local base = Shared.Pickaxes[tierIndex] or Shared.Pickaxes[1]
	if gradeIndex >= 3 then
		return {
			HeadColor = base.HeadColor:Lerp(Color3.fromRGB(52, 66, 46), 0.42),
			HeadMaterial = Enum.Material.Metal,
			HandleColor = Color3.fromRGB(44, 48, 40),
			HandleMaterial = Enum.Material.Metal,
			BandColor = Color3.fromRGB(110, 138, 82),
		}
	elseif gradeIndex == 2 then
		return {
			HeadColor = base.HeadColor:Lerp(Color3.new(1, 1, 1), 0.16),
			HeadMaterial = base.HeadMaterial,
			HandleColor = Color3.fromRGB(84, 62, 44),
			HandleMaterial = Enum.Material.Wood,
			BandColor = base.HeadColor,
		}
	end
	return {
		HeadColor = base.HeadColor,
		HeadMaterial = base.HeadMaterial,
		HandleColor = Color3.fromRGB(104, 72, 46),
		HandleMaterial = Enum.Material.Wood,
		BandColor = base.HeadColor,
	}
end

-- Endgame power tools bought permanently with lobby Cash in the Pickaxe
-- Workshop. Once owned they sit in the hotbar next to the Pickaxe. Both beat
-- the strongest pickaxe (Military Grade Diamond = 35 damage, 0.21s swing).
Shared.PowerTools = {
	Excavator = {
		Key = "Excavator",
		Name = "Excavator",
		Cost = 20000,
		Damage = 55,
		Cooldown = 0.18,
		AreaRadius = 1, -- 3x3 patch at the target's layer: up to 9 blocks per swing
		Color = Color3.fromRGB(255, 166, 48),
		Accent = Color3.fromRGB(86, 92, 108),
		StatsLine = "Damage 55  |  Swing 0.18s  |  3x3 dig (up to 9 blocks)",
		Blurb = "Smashes a 3x3 patch of blocks around your target.",
	},
	Drill = {
		Key = "Drill",
		Name = "Drill",
		Cost = 25000,
		Damage = 90,
		Cooldown = 0.1,
		AreaRadius = 0, -- single target
		Color = Color3.fromRGB(255, 206, 84),
		Accent = Color3.fromRGB(110, 225, 255),
		StatsLine = "Damage 90  |  Swing 0.10s  |  One-hits the 60-HP Heart",
		Blurb = "Rapid single-target drill - the Mountain Heart pops in one hit.",
	},
}

Shared.PowerToolOrder = { "Excavator", "Drill" }

-- ===========================================================================
-- Drivable camp Excavator (v7)
--
-- A full-size tracked excavator is parked in its bay beside the arena camp
-- during runs. Anyone can hop in (ProximityPrompt "Drive Excavator" or sitting
-- on the VehicleSeat) and drive it with the standard VehicleSeat controls:
-- W/S throttle, A/D steer (thumbstick on phones, left stick on gamepad).
-- Pushing the bucket into the mountain bites blocks out of the way using the
-- same damage and swing rate as the Excavator power tool.
--
-- The rig itself is moved by the server (anchored Model + PivotTo), so it can
-- never flip, tip or get flung, and all numbers live here for tuning.
-- ===========================================================================
Shared.Excavator = {
	ParkX = 40,
	ParkZ = 88,
	ParkYaw = 0, -- degrees; 0 faces the mountain (-Z)
	ParkY = 0, -- the rig's ground plane (valley floor top is y = 0)
	ForwardSpeed = 17, -- studs per second at full throttle
	ReverseSpeed = 11, -- studs per second at full reverse
	TurnSpeed = 70, -- degrees per second at full steer (tracked tank turn)
	DigCooldown = 0.18, -- seconds between bucket bites (matches the Excavator power tool swing)
	DigDamage = 55, -- matches the Excavator power tool
	DigMaxBlocks = 9, -- up to 9 blocks per bite, like the power tool's 3x3 patch
	Layers = 2, -- the bucket reaches block layers 0-1 (a 10-stud-tall tunnel)
	-- Bucket bite zone in the rig's local space (+X right, +Y up, -Z forward).
	BiteMinX = -4.6,
	BiteMaxX = 4.6,
	BiteMinY = 0,
	BiteMaxY = 8.5,
	BiteMinZ = -12.0,
	BiteMaxZ = -6.0,
	-- Solid body used to block against unbroken mountain blocks and camp stations.
	FootHalfWidth = 4.25,
	FootMinY = 0.3,
	FootMaxY = 8.4,
	FootFront = -8.8,
	FootBack = 4.8,
	-- Where the driver hops out (rig-local offsets) when leaving the cab.
	ExitX = 6.4,
	ExitZ = 0.8,
	ExitLift = 3.4,
	-- Arena limits for the rig centre.
	MinX = -94,
	MaxX = 94,
	MinZ = -150,
	MaxZ = 110,
}

-- ===========================================================================
-- Drivable Giant Drill (v8)
--
-- A truck with a huge drill bit on its nose, parked in its own bay next to the
-- Excavator. It drives with the same VehicleSeat controls, but the drill is
-- HALF MANUAL: it only bores while the driver holds the drill trigger (left
-- click on desktop, the MINE button on phones, X/R2 on gamepad). When it does
-- bite, it chews a much bigger chunk than the Excavator bucket - a 3-wide x
-- 3-tall tunnel (15 x 15 studs) - in the direction the rig is facing, so you
-- drive straight into the rock while holding the trigger and bore through it.
-- ===========================================================================
Shared.DrillRig = {
	ParkX = 60,
	ParkZ = 88,
	ParkYaw = 0, -- degrees; 0 faces the mountain (-Z)
	ParkY = 0,
	ForwardSpeed = 16, -- studs per second at full throttle
	ReverseSpeed = 10, -- studs per second at full reverse
	TurnSpeed = 80, -- degrees per second at full steer
	DigCooldown = 0.22, -- seconds between bites
	DigDamage = 90, -- one bite breaks every normal block, the Heart included
	DigMaxBlocks = 18, -- a large chunk per bite
	Layers = 3, -- the giant drill bores layers 0-2 (a 15-stud-tall tunnel)
	-- Drill bite zone in the rig's local space (+X right, +Y up, -Z forward).
	BiteMinX = -4.6,
	BiteMaxX = 4.6,
	BiteMinY = 0,
	BiteMaxY = 13.5,
	BiteMinZ = -13.5,
	BiteMaxZ = -6.8,
	-- Solid body used to block against unbroken mountain blocks and camp stations.
	FootHalfWidth = 3.0,
	FootMinY = 0.3,
	FootMaxY = 13.4,
	FootFront = -10.4,
	FootBack = 4.6,
	-- Where the driver hops out (rig-local offsets) when leaving the cab.
	ExitX = 5.6,
	ExitZ = 1.0,
	ExitLift = 3.4,
	-- Arena limits for the rig centre.
	MinX = -94,
	MaxX = 94,
	MinZ = -150,
	MaxZ = 110,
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

-- ===========================================================================
-- Retention: Miner Pass, daily streak rewards and daily contracts
--
-- The pass is tuned for roughly 30-60 minutes of active mining: 24 tiers that
-- cost 2,376 XP in total, with 2 XP per block, 40 per finished run, 35 for a
-- summit and 60 for the Mountain Heart. Daily rewards and contracts reset at
-- 00:00 UTC each day, so maxing everything (the pass plus permanent Workshop
-- grades, Power Tools and a full 7-day streak) spans a couple of days.
-- ===========================================================================

Shared.Pass = {
	TierCount = 24,
	XpPerBlock = 2,
	XpPerHeart = 60,
	XpPerSummit = 35,
	XpPerRun = 40,
}

-- XP needed to go from the previous tier to this tier.
function Shared.passTierXp(tier)
	if tier < 1 or tier > Shared.Pass.TierCount then
		return 0
	end
	return 30 + 6 * (tier - 1)
end

-- Total XP needed to unlock a tier (tier 0 -> 0).
function Shared.passXpForTier(tier)
	tier = math.clamp(math.floor(tonumber(tier) or 0), 0, Shared.Pass.TierCount)
	local total = 0
	for index = 1, tier do
		total += Shared.passTierXp(index)
	end
	return total
end

-- Highest tier unlocked by an XP total (0..TierCount).
function Shared.passTierForXp(xp)
	local points = math.max(0, math.floor(tonumber(xp) or 0))
	local tier = 0
	while tier < Shared.Pass.TierCount and points >= Shared.passXpForTier(tier + 1) do
		tier += 1
	end
	return tier
end

Shared.PassRewards = {}
do
	for tier = 1, Shared.Pass.TierCount do
		local reward = {
			Tier = tier,
			Xp = Shared.passTierXp(tier),
			TotalXp = Shared.passXpForTier(tier),
			Cash = 80 + tier * 18,
			Charms = 0,
			TimeBoosts = 0,
		}
		if tier == Shared.Pass.TierCount then
			reward.Cash = 2500
			reward.Charms = 3
			reward.TimeBoosts = 3
		elseif tier % 6 == 0 then
			reward.Cash = 500 + tier * 25
			reward.Charms = 1
			reward.TimeBoosts = 1
		elseif tier % 3 == 0 then
			reward.Cash = 220 + tier * 15
			reward.TimeBoosts = 1
		end
		Shared.PassRewards[tier] = reward
	end
end

-- One-line summary like "$1,234 Cash + 2 Charms + 1 Time Boost".
function Shared.passRewardText(reward)
	if type(reward) ~= "table" then
		return ""
	end
	local function commas(value)
		local text = tostring(math.floor(math.abs(value or 0)))
		local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		if (value or 0) < 0 then
			formatted = "-" .. formatted
		end
		return formatted
	end
	local bits = {}
	if (reward.Cash or 0) > 0 then
		table.insert(bits, "$" .. commas(reward.Cash) .. " Cash")
	end
	if (reward.Charms or 0) > 0 then
		table.insert(bits, tostring(reward.Charms) .. " Lucky Charm" .. (reward.Charms == 1 and "" or "s"))
	end
	if (reward.TimeBoosts or 0) > 0 then
		table.insert(bits, tostring(reward.TimeBoosts) .. " Time Boost" .. (reward.TimeBoosts == 1 and "" or "s"))
	end
	return table.concat(bits, " + ")
end

-- 7-day login streak. The cycle day is ((streak - 1) % 7) + 1, so a full week
-- pays the Day 7 jackpot and then starts the cycle again while keeping the
-- streak alive.
Shared.Daily = {
	CycleDays = 7,
	Rewards = {
		{ Day = 1, Cash = 250, Charms = 0, TimeBoosts = 0, PassXp = 20 },
		{ Day = 2, Cash = 400, Charms = 0, TimeBoosts = 0, PassXp = 25 },
		{ Day = 3, Cash = 600, Charms = 0, TimeBoosts = 1, PassXp = 30 },
		{ Day = 4, Cash = 900, Charms = 1, TimeBoosts = 0, PassXp = 35 },
		{ Day = 5, Cash = 1250, Charms = 0, TimeBoosts = 2, PassXp = 40 },
		{ Day = 6, Cash = 1800, Charms = 2, TimeBoosts = 0, PassXp = 50 },
		{ Day = 7, Cash = 3000, Charms = 3, TimeBoosts = 3, PassXp = 70 },
	},
}

function Shared.utcDay(timestamp)
	return math.floor((timestamp or os.time()) / 86400)
end

function Shared.dailyCycleDay(streak)
	local cycle = Shared.Daily.CycleDays
	return ((math.max(1, math.floor(tonumber(streak) or 1)) - 1) % cycle) + 1
end

function Shared.dailyReward(cycleDay)
	local cycle = Shared.Daily.CycleDays
	local index = ((math.floor(tonumber(cycleDay) or 1) - 1) % cycle) + 1
	return Shared.Daily.Rewards[index]
end

-- Three daily contracts chosen deterministically from the pool for each UTC
-- day, so everyone sees the same three and rejoining does not reroll them.
Shared.Contracts = {
	Count = 3,
	Pool = {
		{
			Id = "mine_blocks",
			Metric = "blocks",
			Name = "Break 80 mountain blocks",
			Goal = 80,
			Cash = 280,
			PassXp = 70,
		},
		{
			Id = "mine_gold",
			Metric = "gold",
			Name = "Mine 12 Gold Ore",
			Goal = 12,
			Cash = 360,
			PassXp = 80,
		},
		{
			Id = "mine_diamond",
			Metric = "diamond",
			Name = "Mine 3 Diamond Ore",
			Goal = 3,
			Cash = 450,
			PassXp = 90,
		},
		{
			Id = "sell_coins",
			Metric = "coins",
			Name = "Earn 800 Coins in runs",
			Goal = 800,
			Cash = 320,
			PassXp = 80,
		},
		{
			Id = "reach_summit",
			Metric = "summit",
			Name = "Reach the Summit once",
			Goal = 1,
			Cash = 380,
			PassXp = 80,
		},
		{
			Id = "break_heart",
			Metric = "heart",
			Name = "Break the Mountain Heart",
			Goal = 1,
			Cash = 500,
			PassXp = 100,
		},
		{
			Id = "finish_runs",
			Metric = "runs",
			Name = "Finish 2 mining runs",
			Goal = 2,
			Cash = 350,
			PassXp = 85,
		},
		{
			Id = "sell_ore",
			Metric = "sales",
			Name = "Sell ore at the Smelter 3 times",
			Goal = 3,
			Cash = 260,
			PassXp = 65,
		},
	},
}

function Shared.dailyContracts(day)
	local pool = Shared.Contracts.Pool
	local count = #pool
	local order = {}
	for index = 1, count do
		order[index] = index
	end
	-- Park-Miller shuffle seeded by the UTC day number (safe integer range).
	local state = (math.floor(tonumber(day) or 0) % 2147483646) + 1
	for index = count, 2, -1 do
		state = (state * 48271) % 2147483647
		local swap = (state % index) + 1
		order[index], order[swap] = order[swap], order[index]
	end
	local picked = {}
	for slot = 1, math.min(Shared.Contracts.Count, count) do
		local def = pool[order[slot]]
		picked[slot] = {
			Id = def.Id,
			Metric = def.Metric,
			Name = def.Name,
			Goal = def.Goal,
			Cash = def.Cash,
			PassXp = def.PassXp,
		}
	end
	return picked
end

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

-- ===========================================================================
-- Crystal Skill Tree (v9)
--
-- Crystals are a rare currency found inside the mountain. They never enter the
-- backpack - they fly straight to the top-left wallet - and they buy permanent
-- skill upgrades at the Crystal Shrine in the lobby. Every skill goes I..V in
-- roman numerals and every upgrade costs a different amount of crystals.
-- ===========================================================================

Shared.SkillMaxLevel = 5

-- Costs are tuned around a normal (un-upgraded) run yielding roughly 3-5
-- crystals, so a run buys about one or two early upgrades - not four.
Shared.Skills = {
	{
		Key = "SwiftBoots",
		Name = "Swift Boots",
		IconColor = Color3.fromRGB(120, 235, 150),
		Costs = { 3, 5, 9, 14, 20 },
		Blurb = "Permanent walk speed.",
		Effect = 2, -- +2 walk speed per level
	},
	{
		Key = "MountainLegs",
		Name = "Mountain Legs",
		IconColor = Color3.fromRGB(150, 240, 255),
		Costs = { 4, 7, 11, 16, 22 },
		Blurb = "Permanent jump power.",
		Effect = 6, -- +6 jump power per level
	},
	{
		Key = "MinersRhythm",
		Name = "Miner's Rhythm",
		IconColor = Color3.fromRGB(255, 214, 92),
		Costs = { 4, 8, 13, 19, 26 },
		Blurb = "Pickaxe swing speed.",
		Effect = 0.08, -- -8% swing cooldown per level
	},
	{
		Key = "StrongArm",
		Name = "Strong Arm",
		IconColor = Color3.fromRGB(255, 150, 60),
		Costs = { 5, 9, 14, 21, 30 },
		Blurb = "Pickaxe damage.",
		Effect = 0.12, -- +12% pickaxe damage per level
	},
	{
		Key = "DeepPockets",
		Name = "Deep Pockets",
		IconColor = Color3.fromRGB(110, 130, 220),
		Costs = { 3, 6, 10, 15, 22 },
		Blurb = "Backpack capacity.",
		Effect = 5, -- +5 ore slots per level
	},
	{
		Key = "SmeltersFavor",
		Name = "Smelter's Favor",
		IconColor = Color3.fromRGB(255, 190, 80),
		Costs = { 5, 10, 16, 24, 34 },
		Blurb = "Selling ore pays more Coins.",
		Effect = 0.08, -- +8% coins from sales per level
	},
	{
		Key = "RigMechanic",
		Name = "Rig Mechanic",
		IconColor = Color3.fromRGB(204, 146, 255),
		Costs = { 4, 8, 14, 20, 28 },
		Blurb = "The Excavator and Giant Drill drive faster.",
		Effect = 0.06, -- +6% rig drive speed per level
	},
	{
		Key = "TimeKeeper",
		Name = "Time Keeper",
		IconColor = Color3.fromRGB(110, 225, 255),
		Costs = { 6, 11, 18, 27, 38 },
		Blurb = "Runs you start last longer.",
		Effect = 30, -- +30 seconds per level
	},
	{
		Key = "ProspectorsEye",
		Name = "Prospector's Eye",
		IconColor = Color3.fromRGB(96, 160, 255),
		Costs = { 8, 15, 24, 35, 50 },
		Blurb = "Every crystal you find pays more crystals.",
		Effect = 1, -- +1 crystal per crystal block per level
	},
	{
		Key = "TitanDrill",
		Name = "Titan Drill",
		IconColor = Color3.fromRGB(255, 150, 60),
		Costs = { 6, 12, 18, 26, 36 },
		Blurb = "The Giant Drill bores on its own (no trigger needed), then hits harder.",
		Effect = 0.12, -- +12% drill damage per level beyond I
	},
}

function Shared.skill(key)
	for _, def in ipairs(Shared.Skills) do
		if def.Key == key then
			return def
		end
	end
	return nil
end

function Shared.skillCost(key, nextLevel)
	local def = Shared.skill(key)
	if not def or type(nextLevel) ~= "number" or nextLevel < 1 or nextLevel > Shared.SkillMaxLevel then
		return nil
	end
	return def.Costs[nextLevel]
end

function Shared.roman(value)
	local ROMAN = { "I", "II", "III", "IV", "V" }
	return ROMAN[value] or tostring(value)
end

return Shared
