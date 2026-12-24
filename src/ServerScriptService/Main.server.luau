--[[
	Mine a Mountain - server

	Builds the whole world at run time (valley, camp, voxel mountain, summit
	flag), then runs the mining loop:

		mine blocks -> haul ore to the Smelter -> upgrade at camp -> dig deeper
		-> climb the summit -> find the Mountain Heart -> clear the mountain

	Every block is a real, anchored Part. When the mountain is completely
	excavated a new one rises with fresh ore veins and a new Mountain Heart.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")
local Workspace = workspace

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Config = Shared.Config
local B = Config.BlockSize
local R = Config.GridRadius
local Peak = Config.PeakHeight
local CX = Config.CenterX
local CZ = Config.CenterZ

-- Characters are spawned by hand after a player's saved profile has loaded.
Players.CharacterAutoLoads = false

-- ===========================================================================
-- Remotes
-- ===========================================================================

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local MineEvent = Instance.new("RemoteEvent")
MineEvent.Name = "MineBlock"
MineEvent.Parent = remotes

local FXEvent = Instance.new("RemoteEvent")
FXEvent.Name = "FX"
FXEvent.Parent = remotes

local NotifyEvent = Instance.new("RemoteEvent")
NotifyEvent.Name = "Notify"
NotifyEvent.Parent = remotes

-- ===========================================================================
-- State
-- ===========================================================================

local profiles = {} -- [Player] = profile
local loading = {} -- [Player] = true while a DataStore load is in flight
local lastMine = {} -- [Player] = os.clock() of the last accepted swing
local lastWarn = {} -- [Player] = os.clock() of the last throttled warning
local swingTweens = {} -- [Player] = active pickaxe swing tween
local blockInfo = {} -- [BasePart] = { Ore, Hp, MaxHp }

local worldFolder
local stationPrompts = {}

local store = nil
local currentRun = 1
local rebuilding = false
local heartFound = false
local blocksRemaining = 0
local blocksTotal = 0

do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("MineAMountain_v1")
	end)
	if ok then
		store = result
	end
end

-- ===========================================================================
-- Small helpers
-- ===========================================================================

local function notify(player, text, kind)
	if player and player.Parent then
		NotifyEvent:FireClient(player, text, kind or "info")
	end
end

local function warnThrottled(player, text, kind, minGap)
	local now = os.clock()
	if now - (lastWarn[player] or 0) < (minGap or 1.2) then
		return
	end
	lastWarn[player] = now
	notify(player, text, kind or "warn")
end

local function announce(title, subtitle, theme)
	FXEvent:FireAllClients({
		Kind = "Banner",
		Title = title,
		Subtitle = subtitle,
		Theme = theme,
	})
end

local function inXZRadius(position, center, radius)
	local dx = position.X - center.X
	local dz = position.Z - center.Z
	return (dx * dx + dz * dz) <= radius * radius
end

local function makeSeed()
	local seed = (os.time() + currentRun * 7919) % 2147483647
	if seed <= 1 then
		seed = 12345
	end
	return seed
end

-- ===========================================================================
-- Profiles, stats and saving
-- ===========================================================================

local function defaultProfile()
	return {
		Coins = 0,
		PickTier = 1,
		BagTier = 1,
		BootsTier = 1,
		Summits = 0,
		OresMined = 0,
		BlocksMined = 0,
		Trips = 0,
		Bag = {},
		BagCount = 0,
		SummitRun = 0,
	}
end

local function clampInt(value, lo, hi, fallback)
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	value = math.floor(value)
	if value < lo then
		return lo
	elseif value > hi then
		return hi
	end
	return value
end

local function profileFromSave(data)
	local profile = defaultProfile()
	if type(data) ~= "table" then
		return profile
	end
	profile.Coins = clampInt(data.coins, 0, 1000000000, 0)
	profile.PickTier = clampInt(data.pickTier, 1, #Shared.Pickaxes, 1)
	profile.BagTier = clampInt(data.bagTier, 1, #Shared.Backpacks, 1)
	profile.BootsTier = clampInt(data.bootsTier, 1, #Shared.Boots, 1)
	profile.Summits = clampInt(data.summits, 0, 1000000, 0)
	profile.OresMined = clampInt(data.oresMined, 0, 1000000000, 0)
	profile.BlocksMined = clampInt(data.blocksMined, 0, 1000000000, 0)
	profile.Trips = clampInt(data.trips, 0, 1000000, 0)
	return profile
end

local function savePayload(profile)
	return {
		v = 1,
		coins = profile.Coins,
		pickTier = profile.PickTier,
		bagTier = profile.BagTier,
		bootsTier = profile.BootsTier,
		summits = profile.Summits,
		oresMined = profile.OresMined,
		blocksMined = profile.BlocksMined,
		trips = profile.Trips,
	}
end

local function loadProfile(player)
	local data = nil
	if store then
		local ok, result = pcall(function()
			return store:GetAsync("player_" .. player.UserId)
		end)
		if ok and type(result) == "table" then
			data = result
		end
	end
	return profileFromSave(data)
end

-- Returns true when the save succeeded. If DataStore is unavailable (for
-- example Studio without "Enable Studio Access to API Services") the game
-- keeps working for the session and this quietly returns false.
local function saveProfile(player)
	local profile = profiles[player]
	if not profile or not store then
		return false
	end
	local ok = pcall(function()
		store:SetAsync("player_" .. player.UserId, savePayload(profile))
	end)
	return ok
end

local function bagCapacity(profile)
	return Shared.Backpacks[profile.BagTier].Capacity
end

local function updateStats(player, profile)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local coins = stats:FindFirstChild("Coins")
		local ore = stats:FindFirstChild("Ore")
		local summits = stats:FindFirstChild("Summits")
		if coins and coins:IsA("IntValue") then
			coins.Value = profile.Coins
		end
		if ore and ore:IsA("IntValue") then
			ore.Value = profile.BagCount
		end
		if summits and summits:IsA("IntValue") then
			summits.Value = profile.Summits
		end
	end
	player:SetAttribute("PickTier", profile.PickTier)
	player:SetAttribute("BagTier", profile.BagTier)
	player:SetAttribute("BootsTier", profile.BootsTier)
	player:SetAttribute("BagValue", Shared.bagValue(profile.Bag))
end

local function updateMountainAttributes()
	ReplicatedStorage:SetAttribute("BlocksLeft", blocksRemaining)
	ReplicatedStorage:SetAttribute("BlocksTotal", blocksTotal)
	ReplicatedStorage:SetAttribute("Generation", currentRun)
	ReplicatedStorage:SetAttribute("HeartFound", heartFound)
end

-- ===========================================================================
-- Character setup: boots and pickaxe
-- ===========================================================================

local function applyBoots(player, profile)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local boots = Shared.Boots[profile.BootsTier] or Shared.Boots[1]
	humanoid.UseJumpPower = true
	humanoid.WalkSpeed = boots.Speed
	humanoid.JumpPower = boots.Jump
end

local function destroyOldPickaxes(player)
	local character = player.Character
	if character then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and child.Name == "Pickaxe" then
				child:Destroy()
			end
		end
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in ipairs(backpack:GetChildren()) do
			if child:IsA("Tool") and child.Name == "Pickaxe" then
				child:Destroy()
			end
		end
	end
end

local function attachPickaxePart(tool, handle, name, size, shape, material, color, offset)
	local part = Instance.new("Part")
	part.Name = name
	if shape then
		part.Shape = shape
	end
	part.Size = size
	part.Material = material
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = handle.CFrame * offset
	part.Parent = tool

	local joint = Instance.new("Motor6D")
	joint.Name = name .. "Joint"
	joint.Part0 = handle
	joint.Part1 = part
	joint.C0 = offset
	joint.C1 = CFrame.new()
	joint.Parent = handle
	return part
end

local function makePickaxe(tierIndex)
	local tier = Shared.Pickaxes[tierIndex] or Shared.Pickaxes[1]

	local tool = Instance.new("Tool")
	tool.Name = "Pickaxe"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = tier.Name .. " - hold click on the mountain to mine"
	tool.Grip = CFrame.new(0, -0.45, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(-16))

	-- The Handle is the part Roblox grips. Every other part is Motor6D-welded
	-- to it at explicit offsets, so the pickaxe looks the same on every rig.
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.42, 3.4, 0.42)
	handle.Material = Enum.Material.Wood
	handle.Color = Color3.fromRGB(104, 72, 46)
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CanCollide = false
	handle.CFrame = CFrame.new(0, 0, 0)
	handle.Parent = tool

	attachPickaxePart(
		tool,
		handle,
		"Grip",
		Vector3.new(0.52, 0.36, 0.52),
		nil,
		Enum.Material.Metal,
		tier.HeadColor,
		CFrame.new(0, -0.55, 0)
	)

	attachPickaxePart(
		tool,
		handle,
		"HeadCenter",
		Vector3.new(2.2, 0.64, 0.64),
		Enum.PartType.Cylinder,
		tier.HeadMaterial,
		tier.HeadColor,
		CFrame.new(0, 1.12, 0)
	)

	attachPickaxePart(
		tool,
		handle,
		"HeadLeftTip",
		Vector3.new(1.7, 0.5, 0.5),
		Enum.PartType.Cylinder,
		tier.HeadMaterial,
		tier.HeadColor,
		CFrame.new(-1.05, -0.3, 0) * CFrame.Angles(0, 0, math.rad(35))
	)

	attachPickaxePart(
		tool,
		handle,
		"HeadRightTip",
		Vector3.new(1.7, 0.5, 0.5),
		Enum.PartType.Cylinder,
		tier.HeadMaterial,
		tier.HeadColor,
		CFrame.new(1.05, -0.3, 0) * CFrame.Angles(0, 0, math.rad(-35))
	)

	return tool
end

local function givePickaxe(player, profile, equip)
	local character = player.Character
	local wasEquipped = character ~= nil and character:FindFirstChild("Pickaxe") ~= nil
	destroyOldPickaxes(player)

	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local tool = makePickaxe(profile.PickTier)
	tool.Parent = backpack

	if equip or wasEquipped then
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			pcall(function()
				humanoid:EquipTool(tool)
			end)
		end
	end
end

local function swingPickaxe(player, tier)
	local character = player.Character
	if not character then
		return
	end
	local tool = character:FindFirstChild("Pickaxe")
	local handle = tool and tool:FindFirstChild("Handle")
	local weld = character:FindFirstChild("RightGrip", true)
	if not tool or not handle or not weld or not weld:IsA("Weld") or weld.Part1 ~= handle then
		return
	end

	local oldTween = swingTweens[player]
	if oldTween then
		oldTween:Cancel()
	end

	local base = tool.Grip
	weld.C0 = base * CFrame.Angles(math.rad(-68), 0, 0)
	local duration = math.max(0.12, tier.Cooldown * 0.72)
	local tween = TweenService:Create(
		weld,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ C0 = base }
	)
	swingTweens[player] = tween
	tween:Play()
end

-- ===========================================================================
-- Economy: selling ore and upgrading at camp
-- ===========================================================================

local function sellOre(player, profile)
	if not profile or profile.BagCount <= 0 then
		return false
	end
	local count = profile.BagCount
	local value = Shared.bagValue(profile.Bag)

	profile.Bag = {}
	profile.BagCount = 0
	profile.Coins += value
	profile.Trips += 1
	updateStats(player, profile)

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		FXEvent:FireAllClients({
			Kind = "Sell",
			Position = root.Position + Vector3.new(0, 7, 0),
			Amount = value,
		})
	end

	if value > 0 then
		notify(player, string.format("Sold %d ore for $%d!", count, value), "sale")
	end
	saveProfile(player)
	return true
end

local function tryUpgradePickaxe(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local nextTier = Shared.Pickaxes[profile.PickTier + 1]
	if not nextTier then
		notify(player, "Your pickaxe is already maxed out!", "info")
		return
	end
	if profile.Coins < nextTier.Cost then
		notify(
			player,
			string.format("Need $%d for the %s (you have $%d).", nextTier.Cost, nextTier.Name, profile.Coins),
			"warn"
		)
		return
	end

	profile.Coins -= nextTier.Cost
	profile.PickTier += 1
	updateStats(player, profile)
	givePickaxe(player, profile, false)
	saveProfile(player)

	local tier = Shared.Pickaxes[profile.PickTier]
	notify(player, string.format("%s equipped! Pickaxe damage is now %d.", tier.Name, tier.Damage), "upgrade")
	FXEvent:FireAllClients({
		Kind = "Upgrade",
		Position = Shared.Locations.Forge + Vector3.new(0, 5, 0),
		Color = tier.HeadColor,
	})
end

local function tryUpgradeBackpack(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local nextTier = Shared.Backpacks[profile.BagTier + 1]
	if not nextTier then
		notify(player, "Your backpack is already maxed out!", "info")
		return
	end
	if profile.Coins < nextTier.Cost then
		notify(
			player,
			string.format("Need $%d for the %s (you have $%d).", nextTier.Cost, nextTier.Name, profile.Coins),
			"warn"
		)
		return
	end

	profile.Coins -= nextTier.Cost
	profile.BagTier += 1
	updateStats(player, profile)
	saveProfile(player)

	notify(player, string.format("%s bought! Backpack now holds %d ore.", nextTier.Name, nextTier.Capacity), "upgrade")
	FXEvent:FireAllClients({
		Kind = "Upgrade",
		Position = Shared.Locations.Backpacks + Vector3.new(0, 7, 0),
		Color = Color3.fromRGB(90, 225, 225),
	})
end

local function tryUpgradeBoots(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local nextTier = Shared.Boots[profile.BootsTier + 1]
	if not nextTier then
		notify(player, "Your boots are already maxed out!", "info")
		return
	end
	if profile.Coins < nextTier.Cost then
		notify(
			player,
			string.format("Need $%d for the %s (you have $%d).", nextTier.Cost, nextTier.Name, profile.Coins),
			"warn"
		)
		return
	end

	profile.Coins -= nextTier.Cost
	profile.BootsTier += 1
	updateStats(player, profile)
	applyBoots(player, profile)
	saveProfile(player)

	notify(
		player,
		string.format("%s laced up! Speed %d, jump power %d.", nextTier.Name, nextTier.Speed, nextTier.Jump),
		"upgrade"
	)
	FXEvent:FireAllClients({
		Kind = "Upgrade",
		Position = Shared.Locations.Boots + Vector3.new(0, 6, 0),
		Color = Color3.fromRGB(120, 235, 160),
	})
end

-- ===========================================================================
-- Mountain generation
-- ===========================================================================

local ORE_SPREAD = {
	Coal = true,
	Iron = true,
	Gold = true,
	Amethyst = true,
	Diamond = true,
}

-- Faces of a cube, in world space. Each entry gives the outward normal and
-- two tangents that run along the face.
local FACES = {
	{ Name = "+X", Normal = Vector3.new(1, 0, 0), A = Vector3.new(0, 0, 1), B = Vector3.new(0, 1, 0) },
	{ Name = "-X", Normal = Vector3.new(-1, 0, 0), A = Vector3.new(0, 0, -1), B = Vector3.new(0, 1, 0) },
	{ Name = "+Z", Normal = Vector3.new(0, 0, 1), A = Vector3.new(1, 0, 0), B = Vector3.new(0, 1, 0) },
	{ Name = "-Z", Normal = Vector3.new(0, 0, -1), A = Vector3.new(-1, 0, 0), B = Vector3.new(0, 1, 0) },
	{ Name = "+Y", Normal = Vector3.new(0, 1, 0), A = Vector3.new(1, 0, 0), B = Vector3.new(0, 0, 1) },
}
local SIDE_FACES = {
	{ Name = "+X", Normal = Vector3.new(1, 0, 0), A = Vector3.new(0, 0, 1), B = Vector3.new(0, 1, 0), DX = 1, DZ = 0 },
	{
		Name = "-X",
		Normal = Vector3.new(-1, 0, 0),
		A = Vector3.new(0, 0, -1),
		B = Vector3.new(0, 1, 0),
		DX = -1,
		DZ = 0,
	},
	{ Name = "+Z", Normal = Vector3.new(0, 0, 1), A = Vector3.new(1, 0, 0), B = Vector3.new(0, 1, 0), DX = 0, DZ = 1 },
	{
		Name = "-Z",
		Normal = Vector3.new(0, 0, -1),
		A = Vector3.new(-1, 0, 0),
		B = Vector3.new(0, 1, 0),
		DX = 0,
		DZ = -1,
	},
}
local TOP_FACE = { Name = "+Y", Normal = Vector3.new(0, 1, 0), A = Vector3.new(1, 0, 0), B = Vector3.new(0, 0, 1) }

local function shuffled(list, rng)
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

local function variantColor(color, rng, spread)
	local factor = 1 + rng:NextNumber(-(spread or 0.05), spread or 0.05)
	return Color3.new(
		math.clamp(color.R * factor, 0, 1),
		math.clamp(color.G * factor, 0, 1),
		math.clamp(color.B * factor, 0, 1)
	)
end

-- Adds glowing / metallic ore pieces to the faces of a block. Children are
-- anchored to the block, so they vanish with it when the block breaks.
local function addNuggets(block, def, rng, exposedFaces)
	local count = def.Nuggets or 0
	if count <= 0 then
		return
	end

	local chosen = {}
	local used = {}

	-- Prefer faces that are actually visible on the outside of the mountain.
	local exposedShuffled = shuffled(exposedFaces, rng)
	for _, face in ipairs(exposedShuffled) do
		if #chosen >= count then
			break
		end
		table.insert(chosen, face)
		used[face.Name] = true
	end

	-- Fill any remaining slots with other faces (they matter once the block is
	-- revealed by digging).
	if #chosen < count then
		local rest = {}
		for _, face in ipairs(FACES) do
			if not used[face.Name] then
				table.insert(rest, face)
			end
		end
		rest = shuffled(rest, rng)
		for _, face in ipairs(rest) do
			if #chosen >= count then
				break
			end
			table.insert(chosen, face)
		end
	end

	local half = B * 0.5
	for _, face in ipairs(chosen) do
		local nugget = Instance.new("Part")
		nugget.Name = "OreNugget"
		nugget.Anchored = true
		nugget.CanCollide = false
		nugget.CanTouch = false
		nugget.CastShadow = false
		nugget.TopSurface = Enum.SurfaceType.Smooth
		nugget.BottomSurface = Enum.SurfaceType.Smooth
		nugget.Material = def.AccentMaterial
		nugget.Color = variantColor(def.Accent, rng, 0.06)

		local aOffset = rng:NextNumber(-1.5, 1.5)
		local bOffset = rng:NextNumber(-1.5, 1.5)
		local facePoint = face.Normal * half + face.A * aOffset + face.B * bOffset

		if def.Shard then
			-- A pointed crystal shard sticking out of the face.
			local width = rng:NextNumber(0.38, 0.54)
			local length = rng:NextNumber(1.05, 1.65)
			nugget.Size = Vector3.new(width, length, width)
			local axisZ = face.A:Cross(face.Normal)
			local baseCF = CFrame.fromMatrix(
				block.Position + facePoint + face.Normal * (length * 0.18),
				face.A,
				face.Normal,
				axisZ
			)
			local tilt =
				CFrame.Angles(rng:NextNumber(-0.55, 0.55), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.55, 0.55))
			nugget.CFrame = baseCF * tilt
		elseif def.AccentMaterial == Enum.Material.Metal and rng:NextNumber() < 0.45 then
			-- A chunky angled metal nugget.
			local size = rng:NextNumber(0.72, 1.05)
			nugget.Size = Vector3.new(size, size * rng:NextNumber(0.7, 0.95), size * rng:NextNumber(0.75, 1.0))
			local point = block.Position + facePoint + face.Normal * (size * 0.18)
			nugget.CFrame = CFrame.new(point)
				* CFrame.Angles(rng:NextNumber(-0.7, 0.7), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.7, 0.7))
		else
			-- A rounded lump for coal, iron and gold.
			local size = rng:NextNumber(0.78, 1.18)
			nugget.Shape = Enum.PartType.Ball
			nugget.Size = Vector3.new(size, size, size)
			nugget.CFrame = CFrame.new(block.Position + facePoint + face.Normal * (size * 0.16))
		end

		nugget.Parent = block
	end
end

local function rollOre(rng, depth, elevation, depthNorm, radial)
	-- Surface: grass on the lower slopes, rocky (with a chance of dirt) higher up.
	if depth == 0 then
		if elevation < 0.5 and rng:NextNumber() < ((elevation < 0.32) and 0.82 or 0.08) then
			return "Dirt"
		end
	elseif depth <= 1 and elevation < 0.22 and rng:NextNumber() < 0.7 then
		return "Dirt"
	end

	local pCoal = 0.06 + 0.045 * elevation + 0.04 * depthNorm
	local pIron = 0.028 + 0.05 * elevation + 0.04 * depthNorm + 0.02 * radial * depthNorm
	local pGold = 0.006 + 0.025 * elevation + 0.026 * depthNorm + 0.03 * radial * depthNorm * elevation
	local pAmethyst = 0.0016 + 0.009 * elevation + 0.009 * depthNorm + 0.017 * radial * depthNorm * elevation
	local pDiamond = 0.0004 + 0.0018 * elevation + 0.002 * depthNorm + 0.008 * radial * depthNorm

	local roll = rng:NextNumber()
	local acc = 0
	acc += pCoal
	if roll < acc then
		return "Coal"
	end
	acc += pIron
	if roll < acc then
		return "Iron"
	end
	acc += pGold
	if roll < acc then
		return "Gold"
	end
	acc += pAmethyst
	if roll < acc then
		return "Amethyst"
	end
	acc += pDiamond
	if roll < acc then
		return "Diamond"
	end
	return "Stone"
end

local function generateMountain(seed)
	local existing = worldFolder:FindFirstChild("Mountain")
	if existing then
		existing:Destroy()
	end
	blockInfo = {}
	heartFound = false

	local mountain = Instance.new("Folder")
	mountain.Name = "Mountain"
	mountain.Parent = worldFolder

	local rng = Random.new(seed)
	local ridgePhase = rng:NextNumber(0, math.pi * 2)

	-- Pass 1: work out how tall every column is.
	local heights = {} -- [ix + R] = { [iz + R] = height or false }
	for ix = -R, R do
		heights[ix + R] = {}
		for iz = -R, R do
			local dx = ix / R
			local dz = iz / R
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= 1.0 then
				local ridge = 1
					+ 0.07 * math.sin(ix * 0.85 + ridgePhase) * math.cos(iz * 0.75 + 0.4)
					+ 0.035 * math.sin((ix + iz) * 0.6 + 2.1)
				local shape = math.max(0, 1 - d ^ 1.35)
				local h = math.floor(Peak * shape * ridge + 0.5)
				if d < 0.12 then
					h = Peak -- flat 3 x 3 plateau for the summit flag
				end
				heights[ix + R][iz + R] = math.clamp(h, 1, Peak)
			else
				heights[ix + R][iz + R] = false
			end
		end
	end

	-- Pass 2: roll the blocks, spread veins, and build the Parts.
	local placed = {} -- [ix + R][iz + R][layer] = ore key
	local total = 0

	for ix = -R, R do
		placed[ix + R] = {}
		for iz = -R, R do
			local h = heights[ix + R][iz + R]
			if h then
				local d = math.sqrt((ix / R) ^ 2 + (iz / R) ^ 2)
				local radial = math.max(0, 1 - d)
				local columnOres = {}
				placed[ix + R][iz + R] = columnOres

				for k = 0, h - 1 do
					local ore
					if ix == 0 and iz == 0 and k == Config.HeartLayer and k < h then
						ore = "Heart"
					else
						local depth = h - 1 - k
						local elevation = k / (Peak - 1)
						local depthNorm = math.min(1, depth / 6)
						ore = rollOre(rng, depth, elevation, depthNorm, radial)

						-- Stone touching an ore has a small chance to become the
						-- same ore, which makes little veins and clusters.
						if ore == "Stone" and rng:NextNumber() < 0.18 then
							local neighbours = {}

							local leftCols = placed[ix + R - 1]
							local leftCol = leftCols and leftCols[iz + R]
							if leftCol and leftCol[k] and ORE_SPREAD[leftCol[k]] then
								table.insert(neighbours, leftCol[k])
							end

							local prevCols = placed[ix + R]
							local prevCol = prevCols and prevCols[iz + R - 1]
							if prevCol and prevCol[k] and ORE_SPREAD[prevCol[k]] then
								table.insert(neighbours, prevCol[k])
							end

							if k > 0 and columnOres[k - 1] and ORE_SPREAD[columnOres[k - 1]] then
								table.insert(neighbours, columnOres[k - 1])
							end

							if #neighbours > 0 then
								ore = neighbours[rng:NextInteger(1, #neighbours)]
							end
						end
					end

					columnOres[k] = ore
					local def = Shared.Blocks[ore]
					local isTop = k == h - 1
					local depth = h - 1 - k

					local material = def.Material
					local color = variantColor(def.Color, rng, 0.035)
					if ore == "Dirt" and isTop and depth == 0 then
						material = def.TopMaterial
						color = variantColor(def.TopColor, rng, 0.04)
					elseif ore == "Dirt" then
						material = Enum.Material.Ground
					end

					local position = Vector3.new(CX + ix * B, k * B + B * 0.5, CZ + iz * B)
					local block = Instance.new("Part")
					block.Name = "Block_" .. ore
					block.Anchored = true
					block.CanCollide = true
					block.CanTouch = false
					block.CastShadow = false
					block.TopSurface = Enum.SurfaceType.Smooth
					block.BottomSurface = Enum.SurfaceType.Smooth
					block.Material = material
					block.Color = color
					block.Size = Vector3.new(B, B, B)
					block.CFrame = CFrame.new(position)

					local maxHp = def.Hardness
					block:SetAttribute("Mineable", true)
					block:SetAttribute("Ore", ore)
					block:SetAttribute("Hp", maxHp)
					block:SetAttribute("MaxHp", maxHp)
					block.Parent = mountain

					blockInfo[block] = { Ore = ore, Hp = maxHp, MaxHp = maxHp }
					total += 1

					-- Which faces of this block touch open air right now?
					local exposed = {}
					for _, face in ipairs(SIDE_FACES) do
						local nx = ix + face.DX
						local nz = iz + face.DZ
						local nh = 0
						if nx >= -R and nx <= R and nz >= -R and nz <= R then
							nh = heights[nx + R][nz + R] or 0
						end
						if k >= nh then
							table.insert(exposed, face)
						end
					end
					if isTop then
						table.insert(exposed, TOP_FACE)
					end

					addNuggets(block, def, rng, exposed)

					if def.Glow then
						local light = Instance.new("PointLight")
						light.Color = def.Accent
						light.Range = 16
						light.Brightness = 3
						light.Shadows = false
						light.Parent = block
					end
				end
			end
		end
	end

	blocksTotal = total
	blocksRemaining = total
	updateMountainAttributes()
end

-- Forward declaration: breakBlock below can finish the mountain.
local handleMountainCleared

local function resolveHit(block, hitPos)
	local localPos = block.CFrame:PointToObjectSpace(hitPos)
	local limit = B * 0.5 + 0.35
	localPos = Vector3.new(
		math.clamp(localPos.X, -limit, limit),
		math.clamp(localPos.Y, -limit, limit),
		math.clamp(localPos.Z, -limit, limit)
	)
	return block.CFrame:PointToWorldSpace(localPos)
end

local function breakBlock(block, info, player, profile)
	blockInfo[block] = nil
	blocksRemaining = math.max(0, blocksRemaining - 1)

	local oreKey = info.Ore
	profile.Bag[oreKey] = (profile.Bag[oreKey] or 0) + 1
	profile.BagCount += 1
	profile.OresMined += 1
	profile.BlocksMined += 1

	local center = block.Position
	local color = block.Color
	FXEvent:FireAllClients({
		Kind = "Break",
		Position = center,
		Color = color,
		Ore = oreKey,
	})
	block:Destroy()

	updateStats(player, profile)
	updateMountainAttributes()

	if oreKey == "Heart" and not heartFound then
		heartFound = true
		ReplicatedStorage:SetAttribute("HeartFound", true)
		FXEvent:FireAllClients({ Kind = "HeartBurst", Position = center })
		announce(
			"MOUNTAIN HEART FOUND!",
			string.format(
				"%s uncovered the heart of the mountain - worth $%d!",
				player.DisplayName,
				Shared.Blocks.Heart.Value
			),
			"heart"
		)
	elseif blocksRemaining <= 0 then
		task.spawn(function()
			if handleMountainCleared then
				handleMountainCleared()
			end
		end)
	end
end

local function onMine(player, target, hitPos)
	if rebuilding then
		return
	end
	if typeof(target) ~= "Instance" or not target:IsA("BasePart") then
		return
	end
	local info = blockInfo[target]
	if not info then
		return
	end
	local profile = profiles[player]
	if not profile then
		return
	end

	local tier = Shared.Pickaxes[profile.PickTier] or Shared.Pickaxes[1]
	local now = os.clock()
	local last = lastMine[player]
	if last and now - last < tier.Cooldown * 0.75 then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local tool = character:FindFirstChild("Pickaxe")
	if not tool or not tool:IsA("Tool") then
		return
	end

	-- The block centre can be at most half a block diagonal further than the
	-- point the client hit, so allow Reach + a little slack (never trust the
	-- client's claimed hit position for range).
	if (root.Position - target.Position).Magnitude > Config.Reach + 5.0 then
		return
	end

	if typeof(hitPos) ~= "Vector3" then
		hitPos = target.Position + Vector3.new(0, 0, B * 0.5)
	end

	lastMine[player] = now
	swingPickaxe(player, tier)

	if profile.BagCount >= bagCapacity(profile) then
		warnThrottled(player, "Backpack full! Sell your ore at the Smelter.", "warn", 1.6)
		return
	end

	local fxPos = resolveHit(target, hitPos)
	info.Hp -= tier.Damage
	target:SetAttribute("Hp", math.max(0, info.Hp))

	if info.Hp <= 0 then
		breakBlock(target, info, player, profile)
	else
		FXEvent:FireAllClients({
			Kind = "Hit",
			Position = fxPos,
			Ore = info.Ore,
			Attacker = player,
		})
	end
end

handleMountainCleared = function()
	if rebuilding then
		return
	end
	rebuilding = true

	for _, player in ipairs(Players:GetPlayers()) do
		local profile = profiles[player]
		if profile then
			profile.Coins += Config.ClearBonus
			updateStats(player, profile)
			saveProfile(player)
		end
	end

	announce(
		"MOUNTAIN CLEARED!",
		string.format(
			"Every miner earned $%d - a fresh mountain rises in %d seconds",
			Config.ClearBonus,
			Config.RebuildDelay
		),
		"clear"
	)

	-- Send everyone back to camp before the mountain vanishes under their feet.
	for _, player in ipairs(Players:GetPlayers()) do
		if profiles[player] then
			pcall(function()
				player:LoadCharacter()
			end)
		end
	end

	task.wait(0.75)
	local mountain = worldFolder:FindFirstChild("Mountain")
	if mountain then
		mountain:Destroy()
	end
	blockInfo = {}
	blocksRemaining = 0
	updateMountainAttributes()

	task.wait(math.max(0.5, Config.RebuildDelay - 0.75))

	currentRun += 1
	heartFound = false
	generateMountain(makeSeed())
	rebuilding = false

	announce("A FRESH MOUNTAIN RISES", "New ore veins and a new Mountain Heart. Grab your pickaxe!", "new")
end

local function claimSummit(player, profile)
	if profile.SummitRun == currentRun then
		return
	end
	profile.SummitRun = currentRun
	profile.Summits += 1
	profile.Coins += Config.SummitReward
	updateStats(player, profile)
	saveProfile(player)

	local summit = Shared.Locations.Summit
	FXEvent:FireAllClients({ Kind = "SummitBurst", Position = summit + Vector3.new(0, 4, 0) })
	notify(player, string.format("Summit bonus +$%d!", Config.SummitReward), "summit")
	announce(
		"SUMMIT REACHED!",
		string.format("%s climbed to the peak - +$%d!", player.DisplayName, Config.SummitReward),
		"summit"
	)
end

-- ===========================================================================
-- World building helpers
-- ===========================================================================

local function newPart(parent, props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props) do
		part[key] = value
	end
	part.Parent = parent
	return part
end

-- A cylinder whose round axis is local X. Pass a rotation CFrame to stand it
-- up (rotate 90 degrees around Z) or point it along Z (rotate 90 around Y).
local function cylinder(parent, pos, length, diameter, color, material, rotation, extra)
	local props = {
		Name = "Cylinder",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(length, diameter, diameter),
		CFrame = CFrame.new(pos) * (rotation or CFrame.new()),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for key, value in pairs(extra) do
			props[key] = value
		end
	end
	return newPart(parent, props)
end

-- Rotation that stands a cylinder up on its round end (cylinders lie along X).
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function makeSphere(parent, pos, size, color, material, extra)
	local props = {
		Name = "Sphere",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		CFrame = CFrame.new(pos),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for key, value in pairs(extra) do
			props[key] = value
		end
	end
	return newPart(parent, props)
end

local function makeAnchor(parent, pos, name, size)
	return newPart(parent, {
		Name = name or "Anchor",
		Size = size or Vector3.new(0.8, 0.8, 0.8),
		CFrame = CFrame.new(pos),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
end

local function makePrompt(parentPart, objectText, actionText, maxDistance)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = maxDistance or 12
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = parentPart
	return prompt
end

local function addBillboard(adornee, title, subtitle, width, accent, maxDistance)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Billboard"
	gui.Adornee = adornee
	gui.Size = UDim2.new(0, width or 240, 0, 62)
	gui.AlwaysOnTop = false
	gui.MaxDistance = maxDistance or 140
	gui.LightInfluence = 0
	gui.Parent = adornee

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.BackgroundColor3 = Color3.fromRGB(20, 18, 28)
	frame.BackgroundTransparency = 0.16
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = accent or Color3.fromRGB(255, 190, 80)
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.Parent = frame

	local titleLabel = Instance.new("TextLabel")
	titleLabel.BackgroundTransparency = 1
	titleLabel.Position = UDim2.new(0, 8, 0, 7)
	titleLabel.Size = UDim2.new(1, -16, 0, 26)
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.TextSize = 18
	titleLabel.TextColor3 = accent or Color3.fromRGB(255, 190, 80)
	titleLabel.Text = title
	titleLabel.Parent = frame

	local subLabel = Instance.new("TextLabel")
	subLabel.BackgroundTransparency = 1
	subLabel.Position = UDim2.new(0, 8, 0, 32)
	subLabel.Size = UDim2.new(1, -16, 0, 22)
	subLabel.Font = Enum.Font.GothamBold
	subLabel.TextSize = 11
	subLabel.TextColor3 = Color3.fromRGB(232, 234, 244)
	subLabel.Text = subtitle
	subLabel.Parent = frame

	return gui
end

-- ===========================================================================
-- Lighting and valley
-- ===========================================================================

local function buildLighting()
	Lighting.ClockTime = 14.2
	Lighting.GeographicLatitude = 38
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(96, 106, 126)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 154, 176)
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.ShadowSoftness = 0.35
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.15

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "MountainAtmosphere"
	atmosphere.Density = 0.25
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(199, 221, 245)
	atmosphere.Decay = Color3.fromRGB(108, 134, 176)
	atmosphere.Glare = 0.25
	atmosphere.Haze = 1.0
	atmosphere.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "MountainBloom"
	bloom.Intensity = 0.35
	bloom.Size = 24
	bloom.Threshold = 0.95
	bloom.Parent = Lighting

	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "MountainGrade"
	correction.Brightness = 0.02
	correction.Contrast = 0.08
	correction.Saturation = 0.12
	correction.TintColor = Color3.fromRGB(255, 250, 245)
	correction.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Name = "MountainSunRays"
	rays.Intensity = 0.08
	rays.Spread = 0.85
	rays.Parent = Lighting
end

local function buildEnvironment(parent)
	-- A big grass valley floor; the far part of it carries distant peaks.
	newPart(parent, {
		Name = "ValleyFloor",
		Size = Vector3.new(520, 2, 560),
		CFrame = CFrame.new(0, -1, -20),
		Color = Color3.fromRGB(104, 148, 80),
		Material = Enum.Material.Grass,
		CastShadow = false,
	})

	-- Invisible walls keep everyone in the playable valley.
	local wallColor = Color3.fromRGB(1, 1, 1)
	newPart(parent, {
		Name = "BoundaryWest",
		Size = Vector3.new(4, 200, 236),
		CFrame = CFrame.new(-87, 90, 12),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(parent, {
		Name = "BoundaryEast",
		Size = Vector3.new(4, 200, 236),
		CFrame = CFrame.new(87, 90, 12),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(parent, {
		Name = "BoundaryNorth",
		Size = Vector3.new(178, 200, 4),
		CFrame = CFrame.new(0, 90, -92),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(parent, {
		Name = "BoundarySouth",
		Size = Vector3.new(178, 200, 4),
		CFrame = CFrame.new(0, 90, 118),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
end

-- ===========================================================================
-- Camp: spawn pad, smelter, forge, backpack tent, boots stand, campfire
-- ===========================================================================

local function buildSpawn(folder)
	-- Visible spawn pad.
	newPart(folder, {
		Name = "SpawnPadBase",
		Size = Vector3.new(16, 0.6, 16),
		CFrame = CFrame.new(0, 0.3, 93),
		Color = Color3.fromRGB(84, 90, 104),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "SpawnPadInset",
		Size = Vector3.new(12, 0.08, 12),
		CFrame = CFrame.new(0, 0.64, 93),
		Color = Color3.fromRGB(112, 120, 136),
		Material = Enum.Material.Slate,
		CanCollide = false,
	})
	newPart(folder, {
		Name = "SpawnPadTrim",
		Size = Vector3.new(12.8, 0.1, 12.8),
		CFrame = CFrame.new(0, 0.68, 93),
		Color = Color3.fromRGB(255, 190, 80),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		CastShadow = false,
	})

	-- Invisible SpawnLocation that points new campers at the mountain.
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "CampSpawn"
	spawnLocation.Anchored = true
	spawnLocation.Size = Vector3.new(10, 1, 10)
	spawnLocation.CFrame = CFrame.lookAt(Vector3.new(0, 1.05, 93), Vector3.new(0, 1.05, 72))
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	spawnLocation.CanQuery = false
	spawnLocation.CanTouch = false
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Enabled = true
	spawnLocation.Parent = folder

	-- Four lantern posts on the corners.
	local corners = {
		Vector3.new(-8.2, 0, 85.4),
		Vector3.new(8.2, 0, 85.4),
		Vector3.new(-8.2, 0, 100.6),
		Vector3.new(8.2, 0, 100.6),
	}
	for index, corner in ipairs(corners) do
		newPart(folder, {
			Name = "SpawnPost",
			Size = Vector3.new(0.5, 3.8, 0.5),
			CFrame = CFrame.new(corner.X, 2.5, corner.Z),
			Color = Color3.fromRGB(92, 64, 42),
			Material = Enum.Material.Wood,
		})
		local lantern = newPart(folder, {
			Name = "SpawnLantern",
			Size = Vector3.new(0.85, 0.85, 0.85),
			CFrame = CFrame.new(corner.X, 4.7, corner.Z),
			Color = Color3.fromRGB(255, 200, 110),
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
		newPart(folder, {
			Name = "SpawnLanternCap",
			Size = Vector3.new(1.05, 0.2, 1.05),
			CFrame = CFrame.new(corner.X, 5.22, corner.Z),
			Color = Color3.fromRGB(44, 44, 54),
			Material = Enum.Material.Slate,
		})
		if index <= 2 then
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 186, 110)
			light.Range = 18
			light.Brightness = 1.5
			light.Shadows = false
			light.Parent = lantern
		end
	end
end

local function buildSmelter(folder)
	local base = Shared.Locations.Smelter
	local x, z = base.X, base.Z
	local accent = Color3.fromRGB(255, 172, 64)

	newPart(folder, {
		Name = "SmelterBase",
		Size = Vector3.new(9, 0.5, 9),
		CFrame = CFrame.new(x, 0.25, z),
		Color = Color3.fromRGB(82, 84, 96),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "SmelterBody",
		Size = Vector3.new(6, 7, 6),
		CFrame = CFrame.new(x, 4.2, z),
		Color = Color3.fromRGB(112, 106, 100),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "SmelterBandLow",
		Size = Vector3.new(6.5, 0.5, 6.5),
		CFrame = CFrame.new(x, 1.3, z),
		Color = Color3.fromRGB(72, 74, 86),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "SmelterBandHigh",
		Size = Vector3.new(6.5, 0.5, 6.5),
		CFrame = CFrame.new(x, 6.9, z),
		Color = Color3.fromRGB(72, 74, 86),
		Material = Enum.Material.Slate,
	})

	-- Mouth and glowing coals face the camp (+Z).
	newPart(folder, {
		Name = "SmelterMouth",
		Size = Vector3.new(3.0, 3.4, 0.5),
		CFrame = CFrame.new(x, 3.2, z + 3.05),
		Color = Color3.fromRGB(24, 16, 12),
		Material = Enum.Material.Slate,
	})
	local fire = newPart(folder, {
		Name = "SmelterFire",
		Size = Vector3.new(2.3, 2.3, 0.4),
		CFrame = CFrame.new(x, 2.85, z + 3.28),
		Color = Color3.fromRGB(255, 140, 40),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	local fireLight = Instance.new("PointLight")
	fireLight.Color = Color3.fromRGB(255, 150, 60)
	fireLight.Range = 20
	fireLight.Brightness = 3
	fireLight.Shadows = false
	fireLight.Parent = fire

	local cap = newPart(folder, {
		Name = "SmelterCap",
		Size = Vector3.new(7, 0.7, 7),
		CFrame = CFrame.new(x, 7.9, z),
		Color = Color3.fromRGB(70, 72, 86),
		Material = Enum.Material.Slate,
	})
	cap.CastShadow = true

	newPart(folder, {
		Name = "SmelterChimney",
		Size = Vector3.new(2.2, 6, 2.2),
		CFrame = CFrame.new(x - 1.6, 10.9, z - 1.2),
		Color = Color3.fromRGB(88, 90, 104),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "SmelterChimneyCap",
		Size = Vector3.new(2.8, 0.4, 2.8),
		CFrame = CFrame.new(x - 1.6, 14.0, z - 1.2),
		Color = Color3.fromRGB(60, 62, 74),
		Material = Enum.Material.Slate,
	})

	-- Smoke puffs drifting up from the chimney.
	local smokeAnchor =
		makeAnchor(folder, Vector3.new(x - 1.6, 14.35, z - 1.2), "SmokeAnchor", Vector3.new(0.5, 0.5, 0.5))
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Rate = 7
	smoke.Lifetime = NumberRange.new(1.8, 3.2)
	smoke.Speed = NumberRange.new(2.5, 4.5)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.Acceleration = Vector3.new(0, 2.2, 0)
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.5, 1.9),
		NumberSequenceKeypoint.new(1, 3.2),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Color = ColorSequence.new(Color3.fromRGB(214, 218, 228))
	smoke.LightInfluence = 0.6
	smoke.Parent = smokeAnchor

	-- A little glowing selling grate in front of the furnace.
	newPart(folder, {
		Name = "SellGrate",
		Size = Vector3.new(5.0, 0.14, 2.2),
		CFrame = CFrame.new(x, 0.57, z + 3.3),
		Color = Color3.fromRGB(120, 104, 84),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "SellGrateTrimLeft",
		Size = Vector3.new(0.24, 0.16, 2.3),
		CFrame = CFrame.new(x - 2.5, 0.58, z + 3.3),
		Color = accent,
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	newPart(folder, {
		Name = "SellGrateTrimRight",
		Size = Vector3.new(0.24, 0.16, 2.3),
		CFrame = CFrame.new(x + 2.5, 0.58, z + 3.3),
		Color = accent,
		Material = Enum.Material.Neon,
		CastShadow = false,
	})

	-- Crates and a few raw ore lumps waiting to be smelted.
	newPart(folder, {
		Name = "SmelterCrateA",
		Size = Vector3.new(2.0, 2.0, 2.0),
		CFrame = CFrame.new(x + 3.3, 1.5, z - 1.6) * CFrame.Angles(0, math.rad(14), 0),
		Color = Color3.fromRGB(118, 88, 58),
		Material = Enum.Material.WoodPlanks,
	})
	newPart(folder, {
		Name = "SmelterCrateB",
		Size = Vector3.new(1.5, 1.5, 1.5),
		CFrame = CFrame.new(x + 3.4, 3.25, z - 1.7) * CFrame.Angles(0, math.rad(-11), 0),
		Color = Color3.fromRGB(126, 96, 64),
		Material = Enum.Material.WoodPlanks,
	})
	makeSphere(folder, Vector3.new(x - 3.4, 0.95, z + 2.6), 1.05, Color3.fromRGB(112, 238, 255), Enum.Material.Neon)
	makeSphere(folder, Vector3.new(x - 2.6, 0.85, z + 3.1), 0.8, Color3.fromRGB(186, 100, 255), Enum.Material.Neon)
	makeSphere(folder, Vector3.new(x - 3.1, 0.8, z + 1.9), 0.75, Color3.fromRGB(255, 202, 64), Enum.Material.Metal)

	local signAnchor = makeAnchor(folder, Vector3.new(x, 16.4, z), "SmelterSignAnchor")
	addBillboard(signAnchor, "ORE SMELTER", "Walk up close to sell your ore", 250, accent, 150)
	local promptAnchor = makeAnchor(folder, Vector3.new(x, 3.2, z + 4.3), "SmelterPromptAnchor")
	return makePrompt(promptAnchor, "Ore Smelter", "Sell Ore", 13)
end

local function buildForge(folder)
	local base = Shared.Locations.Forge
	local x, z = base.X, base.Z
	local accent = Color3.fromRGB(255, 166, 72)
	local darkMetal = Color3.fromRGB(58, 60, 72)

	newPart(folder, {
		Name = "ForgeBase",
		Size = Vector3.new(9, 0.5, 9),
		CFrame = CFrame.new(x, 0.25, z),
		Color = Color3.fromRGB(78, 76, 86),
		Material = Enum.Material.Slate,
	})

	-- Anvil.
	newPart(folder, {
		Name = "AnvilFoot",
		Size = Vector3.new(2.6, 1.0, 2.0),
		CFrame = CFrame.new(x, 1.1, z),
		Color = darkMetal,
		Material = Enum.Material.Metal,
	})
	newPart(folder, {
		Name = "AnvilWaist",
		Size = Vector3.new(1.3, 1.3, 1.3),
		CFrame = CFrame.new(x, 2.15, z),
		Color = darkMetal,
		Material = Enum.Material.Metal,
	})
	newPart(folder, {
		Name = "AnvilTop",
		Size = Vector3.new(4.2, 1.1, 2.3),
		CFrame = CFrame.new(x, 3.3, z),
		Color = Color3.fromRGB(70, 72, 86),
		Material = Enum.Material.Metal,
	})
	cylinder(folder, Vector3.new(x - 2.65, 3.3, z), 1.5, 0.9, Color3.fromRGB(70, 72, 86), Enum.Material.Metal)

	-- Firebox with glowing coals.
	newPart(folder, {
		Name = "ForgeFirebox",
		Size = Vector3.new(3.4, 3.2, 3.4),
		CFrame = CFrame.new(x - 2.8, 2.1, z - 2.2),
		Color = Color3.fromRGB(88, 84, 92),
		Material = Enum.Material.Slate,
	})
	local coals = newPart(folder, {
		Name = "ForgeCoals",
		Size = Vector3.new(2.8, 0.28, 2.8),
		CFrame = CFrame.new(x - 2.8, 3.82, z - 2.2),
		Color = Color3.fromRGB(255, 120, 40),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	local fireLight = Instance.new("PointLight")
	fireLight.Color = Color3.fromRGB(255, 150, 60)
	fireLight.Range = 17
	fireLight.Brightness = 2.6
	fireLight.Shadows = false
	fireLight.Parent = coals
	makeSphere(folder, Vector3.new(x - 3.3, 4.15, z - 2.0), 0.75, Color3.fromRGB(34, 32, 36), Enum.Material.Slate)
	makeSphere(folder, Vector3.new(x - 2.3, 4.12, z - 2.5), 0.65, Color3.fromRGB(34, 32, 36), Enum.Material.Slate)
	newPart(folder, {
		Name = "ForgeChimney",
		Size = Vector3.new(1.6, 4.6, 1.6),
		CFrame = CFrame.new(x - 3.2, 6.1, z - 2.8),
		Color = Color3.fromRGB(74, 72, 84),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "ForgeChimneyCap",
		Size = Vector3.new(2.0, 0.3, 2.0),
		CFrame = CFrame.new(x - 3.2, 8.55, z - 2.8),
		Color = Color3.fromRGB(58, 56, 68),
		Material = Enum.Material.Slate,
	})

	-- Rack with two display pickaxes on the back wall.
	newPart(folder, {
		Name = "PickaxeRack",
		Size = Vector3.new(4.8, 4.4, 0.4),
		CFrame = CFrame.new(x + 1.9, 3.6, z - 3.25),
		Color = Color3.fromRGB(112, 82, 56),
		Material = Enum.Material.WoodPlanks,
	})
	local rackZ = z - 2.95
	for index, headColor in ipairs({ Color3.fromRGB(198, 204, 216), Color3.fromRGB(255, 200, 62) }) do
		local rackX = x + 1.0 + (index - 1) * 1.9
		newPart(folder, {
			Name = "RackHandle",
			Size = Vector3.new(0.28, 3.3, 0.28),
			CFrame = CFrame.new(rackX, 3.5, rackZ),
			Color = Color3.fromRGB(96, 68, 44),
			Material = Enum.Material.Wood,
		})
		cylinder(folder, Vector3.new(rackX, 5.05, rackZ + 0.05), 2.3, 0.36, headColor, Enum.Material.Metal)
	end

	-- Quench barrel.
	cylinder(
		folder,
		Vector3.new(x + 3.3, 1.1, z + 1.5),
		1.6,
		1.9,
		Color3.fromRGB(96, 68, 46),
		Enum.Material.Wood,
		UPRIGHT
	)
	cylinder(
		folder,
		Vector3.new(x + 3.3, 1.93, z + 1.5),
		0.1,
		1.72,
		Color3.fromRGB(96, 190, 228),
		Enum.Material.SmoothPlastic,
		UPRIGHT,
		{ Reflectance = 0.15 }
	)

	local signAnchor = makeAnchor(folder, Vector3.new(x, 10.2, z), "ForgeSignAnchor")
	addBillboard(signAnchor, "PICKAXE FORGE", "Stronger pickaxe = faster digging", 250, accent, 150)
	local promptAnchor = makeAnchor(folder, Vector3.new(x, 3.2, z + 3.9), "ForgePromptAnchor")
	return makePrompt(promptAnchor, "Pickaxe Forge", "Upgrade Pickaxe", 12)
end

local function buildTent(folder)
	local base = Shared.Locations.Backpacks
	local x, z = base.X, base.Z
	local accent = Color3.fromRGB(98, 228, 222)
	local canvas = Color3.fromRGB(198, 92, 64)

	newPart(folder, {
		Name = "TentDeck",
		Size = Vector3.new(11, 0.4, 10),
		CFrame = CFrame.new(x, 0.2, z),
		Color = Color3.fromRGB(124, 94, 64),
		Material = Enum.Material.WoodPlanks,
	})

	-- A-frame canvas roof, ridge along Z so the open end faces the camp.
	local angle = math.rad(55.2)
	newPart(folder, {
		Name = "TentRoofRight",
		Size = Vector3.new(8.5, 0.4, 10.2),
		CFrame = CFrame.new(x + 2.4, 4.2, z) * CFrame.Angles(0, 0, -angle),
		Color = canvas,
		Material = Enum.Material.Fabric,
	})
	newPart(folder, {
		Name = "TentRoofLeft",
		Size = Vector3.new(8.5, 0.4, 10.2),
		CFrame = CFrame.new(x - 2.4, 4.2, z) * CFrame.Angles(0, 0, angle),
		Color = Color3.fromRGB(184, 82, 56),
		Material = Enum.Material.Fabric,
	})
	cylinder(
		folder,
		Vector3.new(x, 7.85, z),
		11.0,
		0.36,
		Color3.fromRGB(96, 68, 46),
		Enum.Material.Wood,
		CFrame.Angles(0, math.rad(90), 0)
	)
	for _, side in ipairs({ -1, 1 }) do
		cylinder(
			folder,
			Vector3.new(x + side * 4.8, 3.55, z + 5.05),
			6.6,
			0.32,
			Color3.fromRGB(96, 68, 46),
			Enum.Material.Wood,
			UPRIGHT
		)
	end

	-- Display table with three backpacks.
	newPart(folder, {
		Name = "TentTableTop",
		Size = Vector3.new(5.2, 0.4, 2.2),
		CFrame = CFrame.new(x, 2.2, z + 1.4),
		Color = Color3.fromRGB(134, 98, 66),
		Material = Enum.Material.WoodPlanks,
	})
	for _, lx in ipairs({ -2.3, 2.3 }) do
		for _, lz in ipairs({ -0.85, 0.85 }) do
			newPart(folder, {
				Name = "TentTableLeg",
				Size = Vector3.new(0.3, 1.8, 0.3),
				CFrame = CFrame.new(x + lx, 1.1, z + 1.4 + lz),
				Color = Color3.fromRGB(104, 76, 52),
				Material = Enum.Material.Wood,
			})
		end
	end
	newPart(folder, {
		Name = "TentTableSkirt",
		Size = Vector3.new(5.0, 1.2, 0.16),
		CFrame = CFrame.new(x, 1.5, z + 2.56),
		Color = Color3.fromRGB(56, 124, 134),
		Material = Enum.Material.Fabric,
	})

	local packColors = {
		Color3.fromRGB(46, 142, 148),
		Color3.fromRGB(190, 136, 78),
		Color3.fromRGB(190, 76, 74),
	}
	for index, packColor in ipairs(packColors) do
		local px = x + (index - 2) * 1.62
		newPart(folder, {
			Name = "DisplayBackpack",
			Size = Vector3.new(1.15, 1.35, 0.8),
			CFrame = CFrame.new(px, 3.08, z + 1.45),
			Color = packColor,
			Material = Enum.Material.Fabric,
		})
		newPart(folder, {
			Name = "DisplayBackpackFlap",
			Size = Vector3.new(1.2, 0.4, 0.86),
			CFrame = CFrame.new(px, 3.55, z + 1.45),
			Color = packColor:Lerp(Color3.new(0, 0, 0), 0.22),
			Material = Enum.Material.Fabric,
		})
		cylinder(
			folder,
			Vector3.new(px, 3.86, z + 1.45),
			0.7,
			0.16,
			Color3.fromRGB(60, 46, 36),
			Enum.Material.SmoothPlastic
		)
	end

	newPart(folder, {
		Name = "TentCrate",
		Size = Vector3.new(1.8, 1.8, 1.8),
		CFrame = CFrame.new(x + 4.2, 1.3, z + 3.4) * CFrame.Angles(0, math.rad(12), 0),
		Color = Color3.fromRGB(118, 88, 58),
		Material = Enum.Material.WoodPlanks,
	})

	local signAnchor = makeAnchor(folder, Vector3.new(x, 10.5, z), "TentSignAnchor")
	addBillboard(signAnchor, "BACKPACK TENT", "Carry more ore before selling", 250, accent, 150)
	local promptAnchor = makeAnchor(folder, Vector3.new(x, 3.0, z + 5.4), "TentPromptAnchor")
	return makePrompt(promptAnchor, "Backpack Tent", "Upgrade Backpack", 12)
end

local function buildBootsStand(folder)
	local base = Shared.Locations.Boots
	local x, z = base.X, base.Z
	local accent = Color3.fromRGB(120, 235, 160)
	local wood = Color3.fromRGB(118, 86, 58)

	newPart(folder, {
		Name = "BootsBase",
		Size = Vector3.new(9, 0.4, 9),
		CFrame = CFrame.new(x, 0.2, z),
		Color = Color3.fromRGB(88, 86, 98),
		Material = Enum.Material.Slate,
	})

	-- Stall posts and counter.
	for _, px in ipairs({ -2.9, 2.9 }) do
		for _, pz in ipairs({ -1.8, 2.4 }) do
			newPart(folder, {
				Name = "BootsPost",
				Size = Vector3.new(0.32, 6.8, 0.32),
				CFrame = CFrame.new(x + px, 3.6, z + pz),
				Color = wood,
				Material = Enum.Material.Wood,
			})
		end
	end
	newPart(folder, {
		Name = "BootsCounterTop",
		Size = Vector3.new(6.4, 0.35, 2.5),
		CFrame = CFrame.new(x, 2.25, z + 2.4),
		Color = Color3.fromRGB(138, 102, 68),
		Material = Enum.Material.WoodPlanks,
	})
	newPart(folder, {
		Name = "BootsCounterFront",
		Size = Vector3.new(6.1, 2.0, 0.25),
		CFrame = CFrame.new(x, 1.22, z + 3.6),
		Color = wood,
		Material = Enum.Material.WoodPlanks,
	})

	-- Striped awning, tilted slightly down toward the camp.
	local awningColors = {
		Color3.fromRGB(242, 228, 198),
		Color3.fromRGB(226, 112, 66),
		Color3.fromRGB(242, 228, 198),
	}
	for index, awningColor in ipairs(awningColors) do
		newPart(folder, {
			Name = "BootsAwning",
			Size = Vector3.new(2.3, 0.22, 6.0),
			CFrame = CFrame.new(x + (index - 2) * 2.33, 7.0, z + 0.3) * CFrame.Angles(math.rad(8), 0, 0),
			Color = awningColor,
			Material = Enum.Material.Fabric,
		})
	end

	-- Three pairs of boots on the counter.
	local bootColors = {
		Color3.fromRGB(112, 72, 44),
		Color3.fromRGB(160, 78, 58),
		Color3.fromRGB(60, 84, 116),
	}
	for index, bootColor in ipairs(bootColors) do
		local bx = x + (index - 2) * 1.9
		newPart(folder, {
			Name = "BootSole",
			Size = Vector3.new(0.98, 0.16, 1.62),
			CFrame = CFrame.new(bx, 2.5, z + 2.3),
			Color = Color3.fromRGB(40, 38, 46),
			Material = Enum.Material.Slate,
		})
		newPart(folder, {
			Name = "BootFoot",
			Size = Vector3.new(0.92, 0.5, 1.52),
			CFrame = CFrame.new(bx, 2.82, z + 2.3),
			Color = bootColor,
			Material = Enum.Material.Fabric,
		})
		newPart(folder, {
			Name = "BootShaft",
			Size = Vector3.new(0.88, 1.2, 0.88),
			CFrame = CFrame.new(bx, 3.55, z + 1.95),
			Color = bootColor,
			Material = Enum.Material.Fabric,
		})
	end

	local signAnchor = makeAnchor(folder, Vector3.new(x, 9.5, z), "BootsSignAnchor")
	addBillboard(signAnchor, "BOOTS STAND", "Run faster - jump higher", 240, accent, 150)
	local promptAnchor = makeAnchor(folder, Vector3.new(x, 3.0, z + 3.9), "BootsPromptAnchor")
	return makePrompt(promptAnchor, "Boots Stand", "Upgrade Boots", 12)
end

local function buildCampfire(folder)
	local fx, fz = -10.5, 71
	-- Stone ring.
	for i = 1, 7 do
		local angle = (i / 7) * math.pi * 2
		local radius = 1.95
		makeSphere(
			folder,
			Vector3.new(fx + math.cos(angle) * radius, 0.42, fz + math.sin(angle) * radius),
			i % 2 == 0 and 1.05 or 0.85,
			Color3.fromRGB(118, 120, 128),
			Enum.Material.Slate,
			{ CastShadow = true }
		)
	end
	-- Crossing logs.
	for i = 0, 2 do
		local angle = (i / 3) * math.pi
		cylinder(
			folder,
			Vector3.new(fx, 0.62, fz),
			2.7,
			0.46,
			Color3.fromRGB(98, 68, 44),
			Enum.Material.Wood,
			CFrame.Angles(0, angle, 0)
		)
	end
	local flame = makeSphere(folder, Vector3.new(fx, 1.45, fz), 1.25, Color3.fromRGB(255, 148, 42), Enum.Material.Neon)
	flame.Size = Vector3.new(1.0, 1.9, 1.0)
	flame.CastShadow = false
	local flameCore =
		makeSphere(folder, Vector3.new(fx, 1.9, fz), 0.68, Color3.fromRGB(255, 224, 96), Enum.Material.Neon)
	flameCore.Size = Vector3.new(0.62, 1.15, 0.62)
	flameCore.CastShadow = false

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 164, 80)
	light.Range = 24
	light.Brightness = 2.4
	light.Shadows = false
	light.Parent = flame

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Rate = 14
	embers.Lifetime = NumberRange.new(0.7, 1.4)
	embers.Speed = NumberRange.new(2.4, 4.4)
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Acceleration = Vector3.new(0, 2.0, 0)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.26),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 170, 70))
	embers.LightEmission = 1
	embers.Parent = flame

	-- Log benches either side of the fire.
	for _, bx in ipairs({ -14.7, -6.3 }) do
		cylinder(
			folder,
			Vector3.new(bx, 0.82, fz),
			4.2,
			0.9,
			Color3.fromRGB(104, 74, 48),
			Enum.Material.Wood,
			CFrame.Angles(0, math.rad(90), 0)
		)
	end
end

local function buildTrail(folder)
	-- Flagstones leading from camp toward the mountain foot.
	local slabs = { 82.4, 78.0, 73.6, 69.2, 64.8, 60.4, 56.2 }
	for index, sz in ipairs(slabs) do
		local tilt = (index % 2 == 0) and 0.03 or -0.028
		newPart(folder, {
			Name = "TrailSlab",
			Size = Vector3.new(7.2, 0.16, 3.4),
			CFrame = CFrame.new(0, 0.1, sz) * CFrame.Angles(0, tilt, 0),
			Color = Color3.fromRGB(136 + (index % 3) * 4, 126 + (index % 2) * 4, 112),
			Material = Enum.Material.Slate,
		})
	end

	-- Lantern pairs along the trail.
	local lanternZs = { 71.8, 64.6, 57.6 }
	for index, lz in ipairs(lanternZs) do
		for _, side in ipairs({ -1, 1 }) do
			local lx = side * 5.2
			newPart(folder, {
				Name = "TrailPost",
				Size = Vector3.new(0.45, 3.2, 0.45),
				CFrame = CFrame.new(lx, 1.75, lz),
				Color = Color3.fromRGB(92, 64, 42),
				Material = Enum.Material.Wood,
			})
			local lantern = newPart(folder, {
				Name = "TrailLantern",
				Size = Vector3.new(0.72, 0.72, 0.72),
				CFrame = CFrame.new(lx, 3.62, lz),
				Color = Color3.fromRGB(255, 200, 110),
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
			newPart(folder, {
				Name = "TrailLanternCap",
				Size = Vector3.new(0.88, 0.16, 0.88),
				CFrame = CFrame.new(lx, 4.06, lz),
				Color = Color3.fromRGB(44, 44, 54),
				Material = Enum.Material.Slate,
			})
			if index == 1 then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 186, 110)
				light.Range = 13
				light.Brightness = 1.1
				light.Shadows = false
				light.Parent = lantern
			end
		end
	end

	-- Trail signpost.
	local signX, signZ = 6.5, 67.5
	newPart(folder, {
		Name = "TrailSignPost",
		Size = Vector3.new(0.42, 4.4, 0.42),
		CFrame = CFrame.new(signX, 2.2, signZ),
		Color = Color3.fromRGB(96, 68, 46),
		Material = Enum.Material.Wood,
	})
	newPart(folder, {
		Name = "TrailSignBoard",
		Size = Vector3.new(0.35, 2.3, 4.6),
		CFrame = CFrame.new(signX, 4.2, signZ),
		Color = Color3.fromRGB(128, 96, 64),
		Material = Enum.Material.WoodPlanks,
	})
	local signAnchor = makeAnchor(folder, Vector3.new(signX, 4.35, signZ), "TrailSignAnchor")
	addBillboard(
		signAnchor,
		"THE MOUNTAIN",
		"Dig anywhere - summit flag is up top",
		250,
		Color3.fromRGB(255, 190, 80),
		110
	)
end

local function buildTree(parent, x, z, scale, rng)
	local trunkColor = Color3.fromRGB(102, 72, 46)
	cylinder(parent, Vector3.new(x, 3.15 * scale, z), 6.3 * scale, 1.3 * scale, trunkColor, Enum.Material.Wood, UPRIGHT)
	local greens = {
		Color3.fromRGB(40, 102, 64),
		Color3.fromRGB(46, 114, 72),
		Color3.fromRGB(54, 126, 80),
	}
	local tierData = {
		{ y = 6.7, h = 2.4, d = 8.8 },
		{ y = 8.6, h = 2.2, d = 6.6 },
		{ y = 10.4, h = 2.0, d = 4.4 },
	}
	for index, tier in ipairs(tierData) do
		local color = variantColor(greens[index], rng, 0.05)
		cylinder(
			parent,
			Vector3.new(x, tier.y * scale, z),
			tier.h * scale,
			tier.d * scale,
			color,
			Enum.Material.SmoothPlastic,
			UPRIGHT
		)
	end
end

local function buildFarPeak(parent, x, z, baseDiameter, height, rng)
	local baseColor = Color3.fromRGB(94, 112, 142)
	local snowColor = Color3.fromRGB(230, 238, 248)
	local tiers = {
		{ y = 0.14, h = 0.32, d = 1.0, snow = false },
		{ y = 0.38, h = 0.28, d = 0.78, snow = false },
		{ y = 0.6, h = 0.24, d = 0.56, snow = false },
		{ y = 0.8, h = 0.2, d = 0.36, snow = false },
		{ y = 0.95, h = 0.11, d = 0.22, snow = true },
	}
	for _, tier in ipairs(tiers) do
		local color = tier.snow and snowColor or variantColor(baseColor, rng, 0.05)
		cylinder(
			parent,
			Vector3.new(x, height * tier.y, z),
			height * tier.h,
			baseDiameter * tier.d,
			color,
			Enum.Material.SmoothPlastic,
			UPRIGHT,
			{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		)
	end
end

local function buildCloud(parent, x, y, z, scale)
	local color = Color3.fromRGB(250, 251, 255)
	local puffs = {
		{ dx = 0, dy = 0, dz = 0, sx = 26, sy = 9, sz = 18 },
		{ dx = -15, dy = -1.5, dz = 2, sx = 18, sy = 7, sz = 15 },
		{ dx = 16, dy = -2, dz = -2, sx = 20, sy = 7.5, sz = 16 },
	}
	for _, puff in ipairs(puffs) do
		local part = makeSphere(
			parent,
			Vector3.new(x + puff.dx * scale, y + puff.dy * scale, z + puff.dz * scale),
			1,
			color,
			Enum.Material.SmoothPlastic,
			{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 0.12 }
		)
		part.Size = Vector3.new(puff.sx * scale, puff.sy * scale, puff.sz * scale)
	end
end

local function buildScenery(parent)
	local rng = Random.new(90210)

	-- Stylised pine trees around the valley and camp edges.
	local treeSpots = {
		{ -37, 86 },
		{ 37, 87 },
		{ -39, 103 },
		{ 40, 103 },
		{ -31, 67 },
		{ 32, 68 },
		{ 49, 75 },
		{ -53, 87 },
		{ 55, 98 },
		{ -57, 105 },
		{ 61, 111 },
		{ -61, 72 },
		{ 17, 113 },
		{ -19, 114 },
		{ 69, 72 },
		{ -71, 96 },
		{ -75, 112 },
		{ 73, 113 },
		{ 47, 116 },
		{ -48, 116 },
	}
	for _, spot in ipairs(treeSpots) do
		buildTree(parent, spot[1], spot[2], rng:NextNumber(0.86, 1.22), rng)
	end

	-- Bushes.
	local bushSpots = {
		{ -28, 81, 2.8 },
		{ 30, 83, 3.0 },
		{ -17, 102, 2.4 },
		{ 16, 104, 2.6 },
		{ -45, 79, 3.2 },
		{ 45, 81, 3.0 },
		{ 9, 65, 2.4 },
		{ -9.5, 61, 2.2 },
		{ 29, 109, 2.8 },
		{ -30, 110, 3.0 },
		{ 62, 91, 3.2 },
		{ -63, 81, 3.0 },
	}
	for index, spot in ipairs(bushSpots) do
		local shade = variantColor(Color3.fromRGB(62, 120, 72), rng, 0.07)
		makeSphere(parent, Vector3.new(spot[1], spot[3] * 0.36, spot[2]), spot[3], shade, Enum.Material.Grass)
		if index % 2 == 0 then
			makeSphere(
				parent,
				Vector3.new(spot[1] + spot[3] * 0.42, spot[3] * 0.26, spot[2] + 0.6),
				spot[3] * 0.62,
				shade:Lerp(Color3.new(1, 1, 1), 0.06),
				Enum.Material.Grass
			)
		end
	end

	-- Decorative boulders (walk-through so nobody gets wedged on one).
	local rockSpots = {
		{ -14, 60, 2.2 },
		{ 15, 59, 2.6 },
		{ 27, 72, 1.8 },
		{ -27, 71, 2.0 },
		{ 39, 93, 2.2 },
		{ -41, 93, 2.4 },
		{ 53, 63, 2.8 },
		{ -55, 66, 2.4 },
		{ 8, 108, 1.6 },
		{ -10, 108, 1.8 },
	}
	for _, spot in ipairs(rockSpots) do
		makeSphere(
			parent,
			Vector3.new(spot[1], spot[3] * 0.3, spot[2]),
			spot[3],
			variantColor(Color3.fromRGB(128, 130, 140), rng, 0.06),
			Enum.Material.Slate,
			{ CanCollide = false, CanQuery = false, CanTouch = false }
		)
	end

	-- Distant mountain range for a dramatic horizon.
	local farFolder = Instance.new("Folder")
	farFolder.Name = "FarRange"
	farFolder.Parent = parent
	local farPeaks = {
		{ -168, -205, 140, 235 },
		{ 132, -235, 155, 195 },
		{ -58, -265, 130, 285 },
		{ 222, -128, 125, 175 },
		{ -238, -96, 145, 185 },
		{ 62, -295, 112, 215 },
	}
	for _, peak in ipairs(farPeaks) do
		buildFarPeak(farFolder, peak[1], peak[2], peak[3], peak[4], rng)
	end

	-- A few chunky low-poly clouds.
	local cloudFolder = Instance.new("Folder")
	cloudFolder.Name = "Clouds"
	cloudFolder.Parent = parent
	local clouds = {
		{ -128, 168, -110, 1.2 },
		{ 118, 182, -135, 1.35 },
		{ -30, 196, -190, 1.1 },
		{ 155, 152, 15, 0.95 },
		{ -150, 160, 30, 1.0 },
		{ 35, 208, -235, 1.15 },
	}
	for _, cloud in ipairs(clouds) do
		buildCloud(cloudFolder, cloud[1], cloud[2], cloud[3], cloud[4])
	end
end

local function buildSummit(folder)
	local sx, sz = CX, CZ
	local topY = Peak * B
	local accent = Color3.fromRGB(255, 200, 80)

	-- Round stone dais on the flat top of the mountain.
	cylinder(
		folder,
		Vector3.new(sx, topY + 0.25, sz),
		0.5,
		12.0,
		Color3.fromRGB(172, 174, 186),
		Enum.Material.Slate,
		UPRIGHT
	)

	-- Flag pole.
	cylinder(
		folder,
		Vector3.new(sx, topY + 8.5, sz),
		16.0,
		0.55,
		Color3.fromRGB(226, 230, 238),
		Enum.Material.Metal,
		UPRIGHT
	)

	-- Glowing finial orb that acts as the mountain's beacon.
	local orb =
		makeSphere(folder, Vector3.new(sx, topY + 17.2, sz), 2.3, accent, Enum.Material.Neon, { CastShadow = false })
	local light = Instance.new("PointLight")
	light.Color = accent
	light.Range = 28
	light.Brightness = 3
	light.Shadows = false
	light.Parent = orb

	-- Flag and emblem.
	newPart(folder, {
		Name = "SummitFlag",
		Size = Vector3.new(5.0, 3.0, 0.22),
		CFrame = CFrame.new(sx + 2.85, topY + 14.2, sz),
		Color = Color3.fromRGB(255, 150, 56),
		Material = Enum.Material.Fabric,
	})
	newPart(folder, {
		Name = "SummitFlagEmblem",
		Size = Vector3.new(1.3, 1.3, 0.28),
		CFrame = CFrame.new(sx + 2.75, topY + 14.2, sz) * CFrame.Angles(0, 0, math.rad(45)),
		Color = Color3.fromRGB(255, 246, 214),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})

	-- Warm lanterns around the dais edge.
	for i = 0, 3 do
		local angle = (i / 4) * math.pi * 2 + math.pi * 0.25
		local lx = sx + math.cos(angle) * 4.4
		local lz = sz + math.sin(angle) * 4.4
		newPart(folder, {
			Name = "SummitLanternPost",
			Size = Vector3.new(0.3, 1.5, 0.3),
			CFrame = CFrame.new(lx, topY + 1.25, lz),
			Color = Color3.fromRGB(70, 72, 86),
			Material = Enum.Material.Metal,
		})
		newPart(folder, {
			Name = "SummitLantern",
			Size = Vector3.new(0.55, 0.55, 0.55),
			CFrame = CFrame.new(lx, topY + 2.15, lz),
			Color = Color3.fromRGB(255, 210, 120),
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end

	local signAnchor = makeAnchor(folder, Vector3.new(sx, topY + 21.5, sz), "SummitSignAnchor")
	addBillboard(signAnchor, "SUMMIT", "+$150 for every miner who reaches the flag", 290, accent, 500)
end

local function buildWorld()
	local old = Workspace:FindFirstChild("MineAMountainWorld")
	if old then
		old:Destroy()
	end

	local root = Instance.new("Folder")
	root.Name = "MineAMountainWorld"
	root.Parent = Workspace

	local environment = Instance.new("Folder")
	environment.Name = "Valley"
	environment.Parent = root

	local camp = Instance.new("Folder")
	camp.Name = "Camp"
	camp.Parent = root

	local scenery = Instance.new("Folder")
	scenery.Name = "Scenery"
	scenery.Parent = root

	local summit = Instance.new("Folder")
	summit.Name = "Summit"
	summit.Parent = root

	buildLighting()
	buildEnvironment(environment)
	buildSpawn(camp)

	stationPrompts.Smelter = buildSmelter(camp)
	stationPrompts.Forge = buildForge(camp)
	stationPrompts.Backpacks = buildTent(camp)
	stationPrompts.Boots = buildBootsStand(camp)

	buildCampfire(camp)
	buildTrail(camp)
	buildScenery(scenery)
	buildSummit(summit)

	return root
end

-- ===========================================================================
-- Startup: build the world and the first mountain
-- ===========================================================================

currentRun = 1
heartFound = false
worldFolder = buildWorld()
generateMountain(makeSeed())

-- ===========================================================================
-- Prompts
-- ===========================================================================

stationPrompts.Smelter.Triggered:Connect(function(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if profile.BagCount > 0 then
		sellOre(player, profile)
	else
		notify(player, "Your backpack is empty - go dig some ore!", "info")
	end
end)

stationPrompts.Forge.Triggered:Connect(function(player)
	if profiles[player] then
		tryUpgradePickaxe(player)
	end
end)

stationPrompts.Backpacks.Triggered:Connect(function(player)
	if profiles[player] then
		tryUpgradeBackpack(player)
	end
end)

stationPrompts.Boots.Triggered:Connect(function(player)
	if profiles[player] then
		tryUpgradeBoots(player)
	end
end)

-- ===========================================================================
-- Player lifecycle
-- ===========================================================================

MineEvent.OnServerEvent:Connect(function(player, target, hitPos)
	onMine(player, target, hitPos)
end)

local function onCharacterAdded(player, character)
	local profile = profiles[player]
	if not profile then
		return
	end
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 8)
		local backpack = player:WaitForChild("Backpack", 8)
		if not humanoid or not backpack then
			return
		end
		if player.Character ~= character or not character.Parent then
			return
		end

		applyBoots(player, profile)
		givePickaxe(player, profile, true)

		local function scheduleRespawn()
			task.delay(2, function()
				if player.Parent and profiles[player] and player.Character == character then
					pcall(function()
						player:LoadCharacter()
					end)
				end
			end)
		end

		if humanoid.Health <= 0 then
			scheduleRespawn()
		else
			humanoid.Died:Connect(scheduleRespawn)
		end
	end)
end

local function onPlayerAdded(player)
	if profiles[player] or loading[player] then
		return
	end
	loading[player] = true
	local profile = loadProfile(player)
	loading[player] = nil
	if not player.Parent then
		return
	end

	profiles[player] = profile

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = profile.Coins
	coins.Parent = leaderstats

	local ore = Instance.new("IntValue")
	ore.Name = "Ore"
	ore.Value = profile.BagCount
	ore.Parent = leaderstats

	local summits = Instance.new("IntValue")
	summits.Name = "Summits"
	summits.Value = profile.Summits
	summits.Parent = leaderstats

	updateStats(player, profile)

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)

	local ok, err = pcall(function()
		player:LoadCharacter()
	end)
	if not ok then
		warn("Mine a Mountain: could not spawn " .. player.Name .. ": " .. tostring(err))
	end
end

local function onPlayerRemoving(player)
	local profile = profiles[player]
	if profile then
		saveProfile(player)
	end
	profiles[player] = nil
	loading[player] = nil
	lastMine[player] = nil
	lastWarn[player] = nil
	local tween = swingTweens[player]
	if tween then
		tween:Cancel()
		swingTweens[player] = nil
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Catch anyone who joined while the world and first mountain were building.
for _, player in ipairs(Players:GetPlayers()) do
	if not profiles[player] and not loading[player] then
		task.spawn(onPlayerAdded, player)
	end
end

game:BindToClose(function()
	for player, _ in pairs(profiles) do
		saveProfile(player)
	end
end)

-- ===========================================================================
-- Background loops
-- ===========================================================================

-- Auto-sell at the Smelter and summit claims.
task.spawn(function()
	while true do
		task.wait(0.25)
		if not rebuilding then
			local smelterPos = Shared.Locations.Smelter
			local summitLoc = Shared.Locations.Summit
			local summitTop = Peak * B

			local snapshot = {}
			for player, profile in pairs(profiles) do
				table.insert(snapshot, { player = player, profile = profile })
			end

			for _, entry in ipairs(snapshot) do
				local player = entry.player
				local profile = entry.profile
				if profiles[player] == profile then
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart")
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					if root and humanoid and humanoid.Health > 0 then
						local position = root.Position

						if profile.BagCount > 0 then
							if
								inXZRadius(position, smelterPos, Config.SellRadius)
								and math.abs(position.Y - smelterPos.Y) < 14
							then
								sellOre(player, profile)
							end
						end

						if profile.SummitRun ~= currentRun and position.Y >= summitTop - 1.5 then
							if inXZRadius(position, summitLoc, Config.SummitRadius) then
								claimSummit(player, profile)
							end
						end
					end
				end
			end
		end
	end
end)

-- Periodic save so a crash does not cost much progress.
task.spawn(function()
	while true do
		task.wait(Config.SaveInterval)
		local snapshot = {}
		for player, profile in pairs(profiles) do
			table.insert(snapshot, { player = player, profile = profile })
		end
		for _, entry in ipairs(snapshot) do
			if profiles[entry.player] == entry.profile and entry.player.Parent then
				saveProfile(entry.player)
			end
		end
	end
end)
