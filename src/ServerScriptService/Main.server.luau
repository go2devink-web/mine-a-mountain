--[[
	Mine a Mountain - server

	Builds the whole world at run time (valley, arena camp, lobby, voxel
	mountain, summit flag), then runs the round-based mining loop:

		Lobby (roll the Mystery Case, pick a difficulty pad)
		-> Starting countdown -> Running (30 / 20 / 15 minute timer)
		-> Results (cash earned + % of mountain destroyed)
		-> back to Lobby with a fresh mountain

	v14: the mountain is smooth Roblox Terrain (4-stud voxels) painted from a
	continuous heightfield. v15: there are no per-block Parts any more - every
	block lives in a pure-data grid (blockGrid) and the terrain IS the mountain.
	The server sends a compact packed copy of the grid to clients (MountainData)
	so targeting, area previews, mining, rewards and the rigs all work from the
	same data. v15.1 enlarged the mountains to roughly 21,000 blocks on Verdant
	Peak (about 38,000 on Emberforge); each is regenerated between runs with
	fresh ore veins and a new Heart.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = workspace

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Config = Shared.Config
local B = Config.BlockSize
local R = Config.GridRadius
local Peak = Config.PeakHeight
local CX = Config.CenterX
local CZ = Config.CenterZ

-- First line of the script that runs: proves the server chunk loaded at all.
print("[Mine a Mountain] Server script loaded")

-- v11 mountains. R, Peak and CZ above follow whichever mountain is being
-- built: `activeMountain` is the one currently in the workspace, and
-- `selectedMountainKey` is the lobby choice that the next run will use.
-- (These v11 names are script globals instead of locals: the server chunk
-- already sits at Luau's 200-local limit, and a script global costs none.)
activeMountain = Shared.Mountains.Verdant
activeMountainKey = "Verdant"
builtMountainKey = "Verdant"
selectedMountainKey = "Verdant"

function applyMountainLayout(key)
	local def = Shared.mountain(key) or Shared.Mountains.Verdant
	activeMountain = def
	activeMountainKey = def.Key
	R = def.GridRadius
	Peak = def.PeakHeight
	CX = Config.CenterX
	CZ = def.CenterZ
	GRID_W = 2 * R + 1
	-- Keep the drivable rigs inside the valley walls for every mountain size.
	local halfSpan = R * B + 4
	local northLimit = CZ - R * B - 20
	for _, rigDef in ipairs({ Shared.Excavator, Shared.DrillRig, Shared.MoleTank }) do
		rigDef.MinX = -halfSpan
		rigDef.MaxX = halfSpan
		rigDef.MinZ = northLimit
		rigDef.MaxZ = 110
	end
	return def
end

function summitPoint()
	return Vector3.new(CX, Peak * B, CZ)
end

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

local CaseRollEvent = Instance.new("RemoteEvent")
CaseRollEvent.Name = "CaseRoll"
CaseRollEvent.Parent = remotes

local CaseOpenEvent = Instance.new("RemoteEvent")
CaseOpenEvent.Name = "CaseOpen"
CaseOpenEvent.Parent = remotes

local CaseCloseEvent = Instance.new("RemoteEvent")
CaseCloseEvent.Name = "CaseClose"
CaseCloseEvent.Parent = remotes

local CaseResultEvent = Instance.new("RemoteEvent")
CaseResultEvent.Name = "CaseResult"
CaseResultEvent.Parent = remotes

local RunResultsEvent = Instance.new("RemoteEvent")
RunResultsEvent.Name = "RunResults"
RunResultsEvent.Parent = remotes

local ResultsCloseEvent = Instance.new("RemoteEvent")
ResultsCloseEvent.Name = "ResultsClose"
ResultsCloseEvent.Parent = remotes

local ReturnToLobbyEvent = Instance.new("RemoteEvent")
ReturnToLobbyEvent.Name = "ReturnToLobby"
ReturnToLobbyEvent.Parent = remotes

local PickaxeActionEvent = Instance.new("RemoteEvent")
PickaxeActionEvent.Name = "PickaxeAction"
PickaxeActionEvent.Parent = remotes

local OpenPickaxeMenuEvent = Instance.new("RemoteEvent")
OpenPickaxeMenuEvent.Name = "OpenPickaxeMenu"
OpenPickaxeMenuEvent.Parent = remotes

local ProgressionEvent = Instance.new("RemoteEvent")
ProgressionEvent.Name = "Progression"
ProgressionEvent.Parent = remotes

local ProgressionActionEvent = Instance.new("RemoteEvent")
ProgressionActionEvent.Name = "ProgressionAction"
ProgressionActionEvent.Parent = remotes

local ExcavatorActionEvent = Instance.new("RemoteEvent")
ExcavatorActionEvent.Name = "ExcavatorAction"
ExcavatorActionEvent.Parent = remotes

local DrillRigActionEvent = Instance.new("RemoteEvent")
DrillRigActionEvent.Name = "DrillRigAction"
DrillRigActionEvent.Parent = remotes

local MoleTankActionEvent = Instance.new("RemoteEvent")
MoleTankActionEvent.Name = "MoleTankAction"
MoleTankActionEvent.Parent = remotes

local SkillActionEvent = Instance.new("RemoteEvent")
SkillActionEvent.Name = "SkillAction"
SkillActionEvent.Parent = remotes

local OpenSkillMenuEvent = Instance.new("RemoteEvent")
OpenSkillMenuEvent.Name = "OpenSkillMenu"
OpenSkillMenuEvent.Parent = remotes

-- v13.3 shop + menu remotes. Globals on purpose: the server chunk is already at
-- Luau's 200-local limit, so new top-level state must not add `local`s.
OpenVehicleMenuEvent = Instance.new("RemoteEvent")
OpenVehicleMenuEvent.Name = "OpenVehicleMenu"
OpenVehicleMenuEvent.Parent = remotes

VehicleActionEvent = Instance.new("RemoteEvent")
VehicleActionEvent.Name = "VehicleAction"
VehicleActionEvent.Parent = remotes

MountainActionEvent = Instance.new("RemoteEvent")
MountainActionEvent.Name = "MountainAction"
MountainActionEvent.Parent = remotes

-- v13.4: fired at the "How to play" kiosk in the lobby so the client opens the
-- how-to-play card when E is pressed there.
OpenHelpEvent = Instance.new("RemoteEvent")
OpenHelpEvent.Name = "OpenHelp"
OpenHelpEvent.Parent = remotes

-- v15: the mountain is pure data + terrain. Clients fetch the packed block grid
-- once with MountainDataRequest and receive a fresh copy on MountainDataEvent
-- whenever a new mountain is generated. ReturnToCampEvent is the HUD "Return to
-- camp" / "unstuck" button (server checks a cooldown and teleports the player).
MountainDataEvent = Instance.new("RemoteEvent")
MountainDataEvent.Name = "MountainData"
MountainDataEvent.Parent = remotes

MountainDataRequest = Instance.new("RemoteFunction")
MountainDataRequest.Name = "GetMountainData"
MountainDataRequest.Parent = remotes
MountainDataRequest.OnServerInvoke = function()
	-- Always pack the live grid so a player joining mid-run sees the current
	-- blocks and HP. During the very first build blockGrid is empty or partial;
	-- publishMountainData fires a fresh copy to everyone when the build ends.
	return buildMountainPayload()
end

ReturnToCampEvent = Instance.new("RemoteEvent")
ReturnToCampEvent.Name = "ReturnToCamp"
ReturnToCampEvent.Parent = remotes

-- Early marker for the client: proves the server chunk is alive right after
-- the remotes exist, before the (potentially slow) world build starts. The
-- client's BUILDING label reads this to show "GETTING READY..." vs a real %.
ReplicatedStorage:SetAttribute("BuildProgress", -1)
ReplicatedStorage:SetAttribute("WorldBuilding", true)

-- ===========================================================================
-- State
-- ===========================================================================

local profiles = {} -- [Player] = profile
local loading = {} -- [Player] = true while a DataStore load is in flight
local lastMine = {} -- [Player] = os.clock() of the last accepted swing
local lastWarn = {} -- [Player] = os.clock() of the last throttled warning
local swingTweens = {} -- [Player] = active pickaxe swing tween
-- v15: every live block is a plain table { Ore, Hp, MaxHp, Ix, Iz, K } keyed by
-- its numeric cell key (see cellKey below). No Parts, no attributes, no child
-- nuggets or lights - the terrain itself is the visible, collidable mountain.
-- (Script globals: the server chunk sits at Luau's 200-local limit.)
GRID_W = 2 * R + 1
blockGrid = {}
mountainPayload = nil -- last packed terrain + block payload sent to clients
mountainTerrainOk = false -- true when the smooth terrain holds the mountain
mountainVersion = 0 -- bumps on every generateMountain (stale FX guard)
returnCampAt = {} -- [Player] = os.clock() of the last Return to Camp warp

local worldFolder
local stationPrompts = {}
local difficultyPrompts = {}
mountainPedestals = {} -- [mountainKey] = { prompt, orb, light, def } (v11/v13.3 global; no floating labels)
lobbyWorkshopPrompt = nil
lobbyHelpPrompt = nil -- v13.4 "How to play" kiosk prompt (global; rebuilt with the lobby)
skillShrinePrompt = nil
lobbyBoardSubtitle = nil
rebuildWorldFor = nil -- assigned after buildWorld (v11 mountain switch, global)
bindWorldEvents = nil -- assigned after the prompt handlers exist (v11, global)
refreshMountainPedestals = nil -- assigned after buildLobby (v11, global)
setSelectedMountain = nil -- assigned after buildLobby (v11, global)
local caseLid = nil
local caseLidClosed = nil
local caseLidOpen = nil
local caseLidIsOpen = false
local smelterFx = nil
local excavator = nil -- drivable camp Excavator rig (built in buildWorld)
local drillRig = nil -- drivable Giant Drill truck (built in buildWorld)
local moleTank = nil -- drivable Mole Tank trench tank (built in buildWorld)
rigsByKey = {} -- [vehicleKey] = rig (global; refilled by buildWorld on every rebuild)

-- v13 random run events (script globals, like the other v11+ top-level state:
-- the server chunk sits at Luau's 200-local limit).
activeEventKey = nil -- Shared.RandomEvents key while one event is live, nil between events
activeEventEndsAt = 0
nextEventAt = 0

local store = nil
local currentRun = 1
local heartFound = false
local blocksRemaining = 0
local blocksTotal = 0

-- Run / lobby state machine: "Lobby" -> "Starting" -> "Running" -> "Results" -> "Lobby"
local phase = "Lobby"
local selectedDifficulty = nil
local runDuration = 0
local runTimeBonus = 0
local startEndsAt = 0
local runEndsAt = 0
local resultsEndsAt = 0
local lastBoardText = ""
local lastBoardUpdate = 0

local caseInside = {} -- [Player] = true while standing in the lobby case circle
local lastRoll = {} -- [Player] = os.clock() of the last case roll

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
		Cash = 0, -- persistent lobby money: Pickaxe Workshop grades + Mystery Case
		RunCoins = 0, -- mountain-only money for this run: Forge/camp upgrades; banked as Cash at Results
		PickTier = 1, -- temporary tier during a run (1 Wooden .. 6 Diamond); resets to 1 in the lobby
		PickGrades = { 1, 1, 1, 1, 1, 1 }, -- permanent per-tier grade: 1 Regular, 2 Reinforced, 3 Military Grade
		OwnsExcavator = false, -- endgame power tools, bought with lobby Cash, kept in the hotbar
		OwnsDrill = false,
		OwnsQuakeHammer = false, -- v11: awarded by breaking the Crimson Mesa Heart
		OwnsFrostLaser = false, -- v11: awarded by breaking the Frostspire Heart
		OwnsEmberCore = false, -- v11: passive +12% Coins, awarded by breaking the Emberforge Heart
		OwnsRockBlaster = false, -- v12: 5x5 blast launcher, bought with lobby Cash
		Vehicles = {}, -- v13.3: [vehicleKey] = true for owned drivable camp rigs (bought at the rig with lobby Cash)
		Mountains = {}, -- [mountainKey] = { Summit, Heart, Cleared, Best, Relics } (v11 progression)
		SelectedMountain = "Verdant", -- lobby mountain choice remembered between visits
		BagTier = 1,
		BootsTier = 1,
		Summits = 0,
		OresMined = 0,
		BlocksMined = 0,
		Trips = 0,
		Charms = 0,
		TimeBoosts = 0,
		Crystals = 0, -- rare skill currency found in the mountain; never resets
		Skills = {}, -- [skillKey] = level 0..SkillMaxLevel (permanent crystal upgrades)
		PassXp = 0, -- Miner Pass XP (2,376 total finishes all 24 tiers)
		PassClaimed = {}, -- [tier] = true once its reward was claimed
		DailyClaimedDay = 0, -- UTC day number of the last claimed login reward
		DailyStreak = 0, -- consecutive days claimed
		QuestDay = 0, -- UTC day number the contract progress belongs to
		QuestProgress = {}, -- [contractId] = progress today
		QuestClaimed = {}, -- [contractId] = true once claimed today
		Bag = {},
		BagCount = 0,
		SummitRun = 0,
		-- Per-run fields (never saved)
		RunCash = 0,
		RunBlocks = 0,
		RunOres = 0,
		RunCharm = 0,
		InRun = false,
		Returned = false,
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

-- Current crystal-skill level for a profile (0..SkillMaxLevel, missing = 0).
local function skillLevel(profile, key)
	if not profile then
		return 0
	end
	local skills = profile.Skills or {}
	local value = skills[key]
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return clampInt(value, 0, Shared.SkillMaxLevel, 0)
end

-- Per-mountain progress record for a profile (created on first use). Older
-- saves simply have no entry yet, so everything starts locked/unvisited.
function mountainRecord(profile, key)
	if type(profile.Mountains) ~= "table" then
		profile.Mountains = {}
	end
	local rec = profile.Mountains[key]
	if type(rec) ~= "table" then
		rec = { Summit = false, Heart = false, Cleared = false, Best = 0, Relics = {} }
		profile.Mountains[key] = rec
	end
	if type(rec.Relics) ~= "table" then
		rec.Relics = {}
	end
	return rec
end

function ownsTool(profile, key)
	return profile ~= nil and profile["Owns" .. key] == true
end

local function profileFromSave(data)
	local profile = defaultProfile()
	if type(data) ~= "table" then
		return profile
	end
	-- Older saves stored the wallet as "coins"; it becomes lobby Cash. Regular
	-- pickaxe tiers are now temporary per-run upgrades, so only permanent
	-- grades are saved.
	profile.Cash = clampInt(data.cash or data.coins, 0, 1000000000, 0)
	profile.PickGrades = {}
	local savedGrades = type(data.pickGrades) == "table" and data.pickGrades or {}
	for tier = 1, #Shared.Pickaxes do
		profile.PickGrades[tier] = clampInt(savedGrades[tier], 1, #Shared.PickaxeGrades, 1)
	end
	profile.OwnsExcavator = data.ownsExcavator == true
	profile.OwnsDrill = data.ownsDrill == true
	profile.OwnsQuakeHammer = data.ownsQuakeHammer == true
	profile.OwnsFrostLaser = data.ownsFrostLaser == true
	profile.OwnsEmberCore = data.ownsEmberCore == true
	profile.OwnsRockBlaster = data.ownsRockBlaster == true
	profile.Vehicles = {}
	if type(data.vehicles) == "table" then
		for _, vkey in ipairs(Shared.VehicleOrder) do
			if data.vehicles[vkey] == true then
				profile.Vehicles[vkey] = true
			end
		end
	end
	profile.Mountains = {}
	if type(data.mountains) == "table" then
		for _, mkey in ipairs(Shared.MountainOrder) do
			local raw = data.mountains[mkey]
			if type(raw) == "table" then
				local mdef = Shared.Mountains[mkey]
				local rec = {
					Summit = raw.summit == true,
					Heart = raw.heart == true,
					Cleared = raw.cleared == true,
					Best = clampInt(raw.best, 0, 100, 0),
					Relics = {},
				}
				if mdef.Relic and type(raw.relics) == "table" and raw.relics[mdef.Relic.Key] == true then
					rec.Relics[mdef.Relic.Key] = true
				end
				profile.Mountains[mkey] = rec
			end
		end
	end
	profile.SelectedMountain = (type(data.selectedMountain) == "string" and Shared.Mountains[data.selectedMountain])
			and data.selectedMountain
		or "Verdant"
	profile.BagTier = clampInt(data.bagTier, 1, #Shared.Backpacks, 1)
	profile.BootsTier = clampInt(data.bootsTier, 1, #Shared.Boots, 1)
	profile.Summits = clampInt(data.summits, 0, 1000000, 0)
	profile.OresMined = clampInt(data.oresMined, 0, 1000000000, 0)
	profile.BlocksMined = clampInt(data.blocksMined, 0, 1000000000, 0)
	profile.Trips = clampInt(data.trips, 0, 1000000, 0)
	profile.Charms = clampInt(data.charms, 0, 99, 0)
	profile.TimeBoosts = clampInt(data.timeBoosts, 0, 99, 0)
	profile.Crystals = clampInt(data.crystals, 0, 1000000, 0)
	profile.Skills = {}
	local savedSkills = type(data.skills) == "table" and data.skills or {}
	for _, def in ipairs(Shared.Skills) do
		profile.Skills[def.Key] = clampInt(savedSkills[def.Key], 0, Shared.SkillMaxLevel, 0)
	end
	profile.PassXp = clampInt(data.passXp, 0, 1000000000, 0)
	profile.PassClaimed = {}
	if type(data.passClaimed) == "table" then
		for tier = 1, Shared.Pass.TierCount do
			if data.passClaimed[tier] == true or data.passClaimed[tostring(tier)] == true then
				profile.PassClaimed[tier] = true
			end
		end
	end
	profile.DailyClaimedDay = clampInt(data.dailyClaimedDay, 0, 100000000, 0)
	profile.DailyStreak = clampInt(data.dailyStreak, 0, 1000000, 0)
	profile.QuestDay = clampInt(data.questDay, 0, 100000000, 0)
	profile.QuestProgress = {}
	if type(data.questProgress) == "table" then
		for id, value in pairs(data.questProgress) do
			if type(id) == "string" and type(value) == "number" and value == value then
				profile.QuestProgress[id] = clampInt(value, 0, 1000000, 0)
			end
		end
	end
	profile.QuestClaimed = {}
	if type(data.questClaimed) == "table" then
		for id, value in pairs(data.questClaimed) do
			if type(id) == "string" and value == true then
				profile.QuestClaimed[id] = true
			end
		end
	end
	return profile
end

local function savePayload(profile)
	return {
		v = 1,
		cash = profile.Cash,
		pickGrades = table.clone(profile.PickGrades),
		ownsExcavator = profile.OwnsExcavator == true,
		ownsDrill = profile.OwnsDrill == true,
		ownsQuakeHammer = profile.OwnsQuakeHammer == true,
		ownsFrostLaser = profile.OwnsFrostLaser == true,
		ownsEmberCore = profile.OwnsEmberCore == true,
		ownsRockBlaster = profile.OwnsRockBlaster == true,
		vehicles = table.clone(profile.Vehicles or {}),
		mountains = profile.Mountains or {},
		selectedMountain = profile.SelectedMountain or "Verdant",
		bagTier = profile.BagTier,
		bootsTier = profile.BootsTier,
		summits = profile.Summits,
		oresMined = profile.OresMined,
		blocksMined = profile.BlocksMined,
		trips = profile.Trips,
		charms = profile.Charms,
		timeBoosts = profile.TimeBoosts,
		crystals = profile.Crystals or 0,
		skills = table.clone(profile.Skills or {}),
		passXp = profile.PassXp or 0,
		passClaimed = table.clone(profile.PassClaimed or {}),
		dailyClaimedDay = profile.DailyClaimedDay or 0,
		dailyStreak = profile.DailyStreak or 0,
		questDay = profile.QuestDay or 0,
		questProgress = table.clone(profile.QuestProgress or {}),
		questClaimed = table.clone(profile.QuestClaimed or {}),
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
	local pockets = skillLevel(profile, "DeepPockets")
	return Shared.Backpacks[profile.BagTier].Capacity + pockets * Shared.skill("DeepPockets").Effect
end

local function updateStats(player, profile)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local cash = stats:FindFirstChild("Cash")
		local coins = stats:FindFirstChild("Coins")
		local ore = stats:FindFirstChild("Ore")
		local summits = stats:FindFirstChild("Summits")
		if cash and cash:IsA("IntValue") then
			cash.Value = profile.Cash
		end
		if coins and coins:IsA("IntValue") then
			coins.Value = profile.RunCoins
		end
		if ore and ore:IsA("IntValue") then
			ore.Value = profile.BagCount
		end
		if summits and summits:IsA("IntValue") then
			summits.Value = profile.Summits
		end
		local crystals = stats:FindFirstChild("Crystals")
		if crystals and crystals:IsA("IntValue") then
			crystals.Value = profile.Crystals or 0
		end
	end
	player:SetAttribute("PickTier", profile.PickTier)
	player:SetAttribute("PickGrade", profile.PickGrades[profile.PickTier] or 1)
	for tier = 1, #Shared.Pickaxes do
		player:SetAttribute("Tier" .. tier .. "Grade", profile.PickGrades[tier] or 1)
	end
	player:SetAttribute("RunCoins", profile.RunCoins)
	player:SetAttribute("OwnsExcavator", profile.OwnsExcavator == true)
	player:SetAttribute("OwnsDrill", profile.OwnsDrill == true)
	player:SetAttribute("OwnsQuakeHammer", profile.OwnsQuakeHammer == true)
	player:SetAttribute("OwnsFrostLaser", profile.OwnsFrostLaser == true)
	player:SetAttribute("OwnsEmberCore", profile.OwnsEmberCore == true)
	player:SetAttribute("OwnsRockBlaster", profile.OwnsRockBlaster == true)
	for _, vkey in ipairs(Shared.VehicleOrder) do
		player:SetAttribute("OwnsVehicle_" .. vkey, profile.Vehicles ~= nil and profile.Vehicles[vkey] == true)
	end
	for _, mkey in ipairs(Shared.MountainOrder) do
		local rec = profile.Mountains and profile.Mountains[mkey]
		local mdef = Shared.Mountains[mkey]
		local relicKey = mdef.Relic and mdef.Relic.Key or ""
		player:SetAttribute("Mountain_" .. mkey .. "_Summit", rec ~= nil and rec.Summit == true)
		player:SetAttribute("Mountain_" .. mkey .. "_Heart", rec ~= nil and rec.Heart == true)
		player:SetAttribute(
			"Mountain_" .. mkey .. "_Relic",
			relicKey ~= "" and rec ~= nil and rec.Relics[relicKey] == true
		)
	end
	player:SetAttribute("BagTier", profile.BagTier)
	player:SetAttribute("BootsTier", profile.BootsTier)
	player:SetAttribute("BagValue", Shared.bagValue(profile.Bag))
	player:SetAttribute("Charms", profile.Charms)
	player:SetAttribute("TimeBoosts", profile.TimeBoosts)
	player:SetAttribute("RunCharm", profile.RunCharm)
	player:SetAttribute("Crystals", profile.Crystals or 0)
	player:SetAttribute("BagCapacity", bagCapacity(profile))
	for _, def in ipairs(Shared.Skills) do
		player:SetAttribute("Skill" .. def.Key, skillLevel(profile, def.Key))
	end
end

local function updateMountainAttributes()
	ReplicatedStorage:SetAttribute("BlocksLeft", blocksRemaining)
	ReplicatedStorage:SetAttribute("BlocksTotal", blocksTotal)
	ReplicatedStorage:SetAttribute("Generation", currentRun)
	ReplicatedStorage:SetAttribute("HeartFound", heartFound)
	ReplicatedStorage:SetAttribute("ActiveMountain", activeMountainKey)
	ReplicatedStorage:SetAttribute("SelectedMountain", selectedMountainKey)
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function formatNumber(value)
	local text = tostring(math.floor(math.abs(value or 0)))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	formatted = formatted:gsub("^,", "")
	if (value or 0) < 0 then
		formatted = "-" .. formatted
	end
	return formatted
end

local function updatePhaseAttributes()
	ReplicatedStorage:SetAttribute("Phase", phase)
	ReplicatedStorage:SetAttribute("RunDifficulty", selectedDifficulty and selectedDifficulty.Key or "")
	ReplicatedStorage:SetAttribute("RunDuration", runDuration)
	ReplicatedStorage:SetAttribute("TimeBonus", runTimeBonus)
	if phase == "Lobby" or phase == "Results" then
		ReplicatedStorage:SetAttribute("TimeLeft", 0)
	end
end

local ARENA_SPAWN_CF = CFrame.lookAt(Shared.Locations.Spawn, Shared.Locations.Spawn + Vector3.new(0, 0, -23))
local LOBBY_SPAWN_CF = CFrame.lookAt(Shared.Lobby.Spawn, Shared.Lobby.Spawn + Vector3.new(0, 0, -16))

local function teleportCharacter(player, cf)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		pcall(function()
			player:LoadCharacter()
		end)
		character = player.Character
		root = character and character:FindFirstChild("HumanoidRootPart")
	end
	if character and root then
		character:PivotTo(cf)
	end
end

local function teleportToArena(player)
	teleportCharacter(player, ARENA_SPAWN_CF)
end

local function teleportToLobby(player)
	teleportCharacter(player, LOBBY_SPAWN_CF)
end

local function setCaseLid(open)
	if not caseLid or not caseLidClosed or not caseLidOpen then
		return
	end
	if caseLidIsOpen == open then
		return
	end
	caseLidIsOpen = open
	local target = open and caseLidOpen or caseLidClosed
	local tween = TweenService:Create(
		caseLid,
		TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ CFrame = target }
	)
	tween:Play()
end

local function updateCaseLid()
	local anyInside = false
	for _, inside in pairs(caseInside) do
		if inside then
			anyInside = true
			break
		end
	end
	setCaseLid(anyInside)
end

local function closeAllCases()
	for player in pairs(caseInside) do
		CaseCloseEvent:FireClient(player)
	end
	caseInside = {}
	updateCaseLid()
end

local function triggerSmelt()
	if not smelterFx then
		return
	end
	smelterFx.smeltUntil = os.clock() + 2.5
	smelterFx.smoke.Rate = 42
	smelterFx.fireLight.Brightness = 6
	smelterFx.fireLight.Range = 26
	FXEvent:FireAllClients({ Kind = "Smelt", Position = smelterFx.chimneyPos })
end

local function updateLobbyBoard(force)
	if not lobbyBoardSubtitle then
		return
	end
	local now = os.clock()
	if not force and now - lastBoardUpdate < 0.25 then
		return
	end
	lastBoardUpdate = now
	local text
	if phase == "Lobby" then
		local chosen = Shared.Mountains[selectedMountainKey] or activeMountain
		text = string.format("%s selected - pick a difficulty pad to start a run", chosen.Name)
	elseif phase == "Starting" then
		local diff = selectedDifficulty
		if startEndsAt <= 0 then
			text = "Preparing the run..."
		else
			text = string.format(
				"%s run starting in %ds...",
				diff and diff.Name or "RUN",
				math.max(0, math.ceil(startEndsAt - now))
			)
		end
	elseif phase == "Running" then
		local diff = selectedDifficulty
		text = string.format("%s run - %s left", diff and diff.Name or "RUN", formatTime(math.max(0, runEndsAt - now)))
	else
		text = "Run over - returning to the lobby soon"
	end
	if text ~= lastBoardText then
		lastBoardText = text
		lobbyBoardSubtitle.Text = text
	end
end

local function allReturned()
	for _, profile in pairs(profiles) do
		if profile.InRun and not profile.Returned then
			return false
		end
	end
	return true
end

local function orePayout(profile, baseValue)
	local mult = selectedDifficulty and selectedDifficulty.Multiplier or 1
	local charm = 1 + (profile.RunCharm or 0)
	local favor = 1 + skillLevel(profile, "SmeltersFavor") * Shared.skill("SmeltersFavor").Effect
	-- Later mountains pay more per ore (v11); Verdant Peak's multiplier is 1.
	local mountain = (activeMountain and activeMountain.PayoutMultiplier) or 1
	return math.floor(baseValue * mult * charm * favor * mountain + 0.5)
end

local function pickCaseReward()
	local total = 0
	for _, reward in ipairs(Shared.Case.Rewards) do
		total += reward.Weight
	end
	local roll = math.random(1, total)
	local acc = 0
	for _, reward in ipairs(Shared.Case.Rewards) do
		acc += reward.Weight
		if roll <= acc then
			return reward
		end
	end
	return Shared.Case.Rewards[1]
end

local function preparePlayerForRun(player, profile)
	returnCampAt[player] = nil
	profile.InRun = true
	profile.Returned = false
	profile.RunCash = 0
	profile.RunCoins = 0 -- every run starts with 0 mountain Coins
	profile.PickTier = 1 -- every run starts with the Wooden tier (using its permanent grade)
	profile.RunBlocks = 0
	profile.RunOres = 0
	local charms = profile.Charms or 0
	profile.RunCharm = charms * 0.25
	if charms > 0 then
		profile.Charms = 0
		saveProfile(player)
	end
	updateStats(player, profile)
end

local function clearRunFields(profile)
	profile.InRun = false
	profile.Returned = false
	profile.RunCash = 0
	profile.RunCoins = 0
	profile.PickTier = 1 -- temporary run tiers reset to Wooden back in the lobby
	profile.RunBlocks = 0
	profile.RunOres = 0
	profile.RunCharm = 0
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
	local swift = skillLevel(profile, "SwiftBoots")
	local legs = skillLevel(profile, "MountainLegs")
	humanoid.UseJumpPower = true
	humanoid.WalkSpeed = boots.Speed + swift * Shared.skill("SwiftBoots").Effect
	humanoid.JumpPower = boots.Jump + legs * Shared.skill("MountainLegs").Effect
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

-- A soft ribbon between two points on a tool. It only shows while the tool
-- moves, so every swing leaves a short coloured swoosh behind the head.
local function addToolTrail(tool, partA, offsetA, partB, offsetB, color, lifetime)
	local attachA = Instance.new("Attachment")
	attachA.Name = "TrailA"
	attachA.Position = offsetA
	attachA.Parent = partA
	local attachB = Instance.new("Attachment")
	attachB.Name = "TrailB"
	attachB.Position = offsetB
	attachB.Parent = partB

	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = attachA
	trail.Attachment1 = attachB
	trail.Lifetime = lifetime or 0.16
	trail.MinLength = 0.05
	trail.MaxLength = 7
	trail.FaceCamera = true
	trail.LightEmission = 0.7
	trail.LightInfluence = 0.2
	trail.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	trail.Parent = tool
	return trail
end

local function makePickaxe(tierIndex, gradeIndex)
	tierIndex = tierIndex or 1
	gradeIndex = gradeIndex or 1
	local visual = Shared.pickaxeVisual(tierIndex, gradeIndex)
	local displayName = Shared.pickaxeName(tierIndex, gradeIndex)
	local damage, cooldown = Shared.pickaxeStats(tierIndex, gradeIndex)

	local tool = Instance.new("Tool")
	tool.Name = "Pickaxe"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = string.format("%s - %d damage, %.2fs swing", displayName, damage, cooldown)
	tool.Grip = CFrame.new(0, -0.45, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(-16))
	tool:SetAttribute("ToolKind", "Pickaxe")
	tool:SetAttribute("DisplayName", displayName)
	tool:SetAttribute("SwingCooldown", cooldown)
	tool:SetAttribute("ToolDamage", damage)
	tool:SetAttribute("ToolTier", tierIndex)
	tool:SetAttribute("ToolGrade", gradeIndex)

	-- The Handle is the part Roblox grips. Every other part is Motor6D-welded
	-- to it at explicit offsets, so the pickaxe looks the same on every rig.
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.42, 3.4, 0.42)
	handle.Material = visual.HandleMaterial
	handle.Color = visual.HandleColor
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
		visual.BandColor,
		CFrame.new(0, -0.55, 0)
	)

	attachPickaxePart(
		tool,
		handle,
		"HeadCenter",
		Vector3.new(2.2, 0.64, 0.64),
		Enum.PartType.Cylinder,
		visual.HeadMaterial,
		visual.HeadColor,
		CFrame.new(0, 1.12, 0)
	)

	attachPickaxePart(
		tool,
		handle,
		"HeadLeftTip",
		Vector3.new(1.7, 0.5, 0.5),
		Enum.PartType.Cylinder,
		visual.HeadMaterial,
		visual.HeadColor,
		CFrame.new(-1.05, -0.3, 0) * CFrame.Angles(0, 0, math.rad(35))
	)

	attachPickaxePart(
		tool,
		handle,
		"HeadRightTip",
		Vector3.new(1.7, 0.5, 0.5),
		Enum.PartType.Cylinder,
		visual.HeadMaterial,
		visual.HeadColor,
		CFrame.new(1.05, -0.3, 0) * CFrame.Angles(0, 0, math.rad(-35))
	)

	if gradeIndex == 2 then
		-- Reinforced: a steel collar braces the pickaxe head onto the handle.
		attachPickaxePart(
			tool,
			handle,
			"ReinforceCollar",
			Vector3.new(0.55, 0.62, 0.62),
			Enum.PartType.Cylinder,
			Enum.Material.Metal,
			Color3.fromRGB(196, 202, 214),
			CFrame.new(0, 0.68, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
	elseif gradeIndex >= 3 then
		-- Military Grade: dark tactical handle, olive brace, gold rank stripe,
		-- and a top-mounted sight module with a glowing lens.
		attachPickaxePart(
			tool,
			handle,
			"MilitaryBrace",
			Vector3.new(0.68, 0.3, 0.68),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(62, 74, 52),
			CFrame.new(0, 0.68, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"MilitarySight",
			Vector3.new(0.62, 0.24, 0.34),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(58, 66, 50),
			CFrame.new(0, 1.55, 0.02)
		)
		attachPickaxePart(
			tool,
			handle,
			"MilitarySightLens",
			Vector3.new(0.26, 0.12, 0.12),
			nil,
			Enum.Material.Neon,
			Color3.fromRGB(110, 225, 255),
			CFrame.new(0, 1.55, -0.18)
		)
		attachPickaxePart(
			tool,
			handle,
			"RankStripe",
			Vector3.new(0.52, 0.14, 0.52),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(255, 196, 70),
			CFrame.new(0, -0.25, 0)
		)
	end

	-- Shared detailing: pommel, grip wraps, head socket, top cap, rounded
	-- pick points and a swing trail that follows the head.
	local darkWrap = Color3.fromRGB(58, 44, 36)
	attachPickaxePart(
		tool,
		handle,
		"Pommel",
		Vector3.new(0.24, 0.6, 0.6),
		Enum.PartType.Cylinder,
		Enum.Material.Metal,
		visual.BandColor,
		CFrame.new(0, -1.78, 0) * CFrame.Angles(0, 0, math.rad(90))
	)
	for index, wrapY in ipairs({ -1.25, -0.95 }) do
		attachPickaxePart(
			tool,
			handle,
			"GripWrap" .. index,
			Vector3.new(0.47, 0.14, 0.47),
			nil,
			Enum.Material.Fabric,
			darkWrap,
			CFrame.new(0, wrapY, 0)
		)
	end
	attachPickaxePart(
		tool,
		handle,
		"HeadSocket",
		Vector3.new(0.5, 0.74, 0.74),
		Enum.PartType.Cylinder,
		visual.HandleMaterial,
		visual.HandleColor:Lerp(Color3.new(0, 0, 0), 0.25),
		CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.rad(90))
	)
	attachPickaxePart(
		tool,
		handle,
		"TopCap",
		Vector3.new(0.48, 0.16, 0.48),
		nil,
		Enum.Material.Metal,
		visual.BandColor,
		CFrame.new(0, 1.52, 0)
	)
	local leftPoint = attachPickaxePart(
		tool,
		handle,
		"HeadLeftPoint",
		Vector3.new(0.95, 0.5, 0.5),
		Enum.PartType.Ball,
		visual.HeadMaterial,
		visual.HeadColor,
		CFrame.new(-1.05, -0.3, 0) * CFrame.Angles(0, 0, math.rad(35)) * CFrame.new(-0.85, 0, 0)
	)
	local rightPoint = attachPickaxePart(
		tool,
		handle,
		"HeadRightPoint",
		Vector3.new(0.95, 0.5, 0.5),
		Enum.PartType.Ball,
		visual.HeadMaterial,
		visual.HeadColor,
		CFrame.new(1.05, -0.3, 0) * CFrame.Angles(0, 0, math.rad(-35)) * CFrame.new(0.85, 0, 0)
	)
	addToolTrail(tool, leftPoint, Vector3.new(0, 0, 0), rightPoint, Vector3.new(0, 0, 0), visual.HeadColor)

	return tool
end

local function makePowerTool(key)
	local def = Shared.PowerTools[key]
	if not def then
		return nil
	end

	local tool = Instance.new("Tool")
	tool.Name = def.Name
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = string.format("%s - %s", def.Name, def.StatsLine)
	tool.Grip = CFrame.new(0, -0.45, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(-16))
	tool:SetAttribute("ToolKind", key)
	tool:SetAttribute("DisplayName", def.Name)
	tool:SetAttribute("SwingCooldown", def.Cooldown)
	tool:SetAttribute("ToolDamage", def.Damage)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 3.2, 0.5)
	handle.Material = Enum.Material.Metal
	handle.Color = Color3.fromRGB(62, 66, 80)
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CanCollide = false
	handle.CFrame = CFrame.new(0, 0, 0)
	handle.Parent = tool

	if key == "Excavator" then
		-- A handheld digger: yellow motor + cab on the grip, boom reaching
		-- forward into a wide steel bucket with a hazard lip.
		attachPickaxePart(
			tool,
			handle,
			"ExGrip",
			Vector3.new(0.6, 0.36, 0.6),
			nil,
			Enum.Material.Metal,
			def.Color,
			CFrame.new(0, -0.55, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"ExMotor",
			Vector3.new(1.5, 1.15, 1.3),
			nil,
			Enum.Material.Metal,
			def.Color,
			CFrame.new(0, 1.15, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"ExCab",
			Vector3.new(1.05, 0.65, 0.8),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(48, 52, 64),
			CFrame.new(0, 2.0, 0.1)
		)
		attachPickaxePart(
			tool,
			handle,
			"ExCabGlass",
			Vector3.new(0.8, 0.32, 0.1),
			nil,
			Enum.Material.Neon,
			Color3.fromRGB(110, 225, 255),
			CFrame.new(0, 2.04, -0.32)
		)
		attachPickaxePart(
			tool,
			handle,
			"ExArm",
			Vector3.new(0.5, 0.5, 2.0),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(70, 74, 88),
			CFrame.new(0, 1.25, -1.2)
		)
		attachPickaxePart(
			tool,
			handle,
			"ExBucket",
			Vector3.new(2.2, 1.0, 0.9),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(240, 150, 40),
			CFrame.new(0, 0.82, -2.5) * CFrame.Angles(math.rad(18), 0, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"ExBucketLip",
			Vector3.new(2.3, 0.24, 0.36),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(96, 102, 118),
			CFrame.new(0, 0.36, -2.94)
		)
		attachPickaxePart(
			tool,
			handle,
			"ExStripe",
			Vector3.new(1.2, 0.2, 0.1),
			nil,
			Enum.Material.Neon,
			Color3.fromRGB(255, 214, 90),
			CFrame.new(0, 1.15, 0.67)
		)
	elseif key == "Drill" then
		-- A heavy powered drill: yellow motor, side warning stripes and a
		-- glowing multi-stage bit pointing forward.
		attachPickaxePart(
			tool,
			handle,
			"DrillGripBand",
			Vector3.new(0.58, 0.36, 0.58),
			nil,
			Enum.Material.Metal,
			def.Accent,
			CFrame.new(0, -0.55, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillMotor",
			Vector3.new(1.1, 1.2, 1.7),
			nil,
			Enum.Material.Metal,
			def.Color,
			CFrame.new(0, 1.2, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillBack",
			Vector3.new(0.9, 0.9, 0.5),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(56, 60, 74),
			CFrame.new(0, 1.2, 1.05)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillChuck",
			Vector3.new(0.8, 0.58, 0.58),
			Enum.PartType.Cylinder,
			Enum.Material.Metal,
			Color3.fromRGB(104, 110, 126),
			CFrame.new(0, 1.2, -1.15) * CFrame.Angles(0, math.rad(90), 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillBit",
			Vector3.new(1.6, 0.42, 0.42),
			Enum.PartType.Cylinder,
			Enum.Material.Neon,
			Color3.fromRGB(150, 235, 255),
			CFrame.new(0, 1.2, -2.35) * CFrame.Angles(0, math.rad(90), 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillTip",
			Vector3.new(0.9, 0.22, 0.22),
			Enum.PartType.Cylinder,
			Enum.Material.Neon,
			Color3.fromRGB(200, 248, 255),
			CFrame.new(0, 1.2, -3.6) * CFrame.Angles(0, math.rad(90), 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillStripeLeft",
			Vector3.new(0.08, 0.34, 1.1),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(-0.57, 1.2, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillStripeRight",
			Vector3.new(0.08, 0.34, 1.1),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0.57, 1.2, 0)
		)
		local lightPart = attachPickaxePart(
			tool,
			handle,
			"DrillLight",
			Vector3.new(0.36, 0.22, 0.22),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0, 1.86, -0.45)
		)
		local light = Instance.new("PointLight")
		light.Color = def.Accent
		light.Range = 8
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = lightPart
	end

	if key == "Excavator" then
		-- Tracked base, hazard stripes, an exhaust stack and steel bucket teeth.
		for _, side in ipairs({ -1, 1 }) do
			attachPickaxePart(
				tool,
				handle,
				"ExTrack",
				Vector3.new(0.5, 0.5, 2.6),
				nil,
				Enum.Material.Slate,
				Color3.fromRGB(40, 42, 52),
				CFrame.new(side * 0.95, 0.55, 0)
			)
			attachPickaxePart(
				tool,
				handle,
				"ExHazard",
				Vector3.new(0.08, 0.26, 1.2),
				nil,
				Enum.Material.SmoothPlastic,
				Color3.fromRGB(30, 30, 36),
				CFrame.new(side * 0.77, 1.15, 0)
			)
		end
		attachPickaxePart(
			tool,
			handle,
			"ExExhaust",
			Vector3.new(0.9, 0.3, 0.3),
			Enum.PartType.Cylinder,
			Enum.Material.Metal,
			Color3.fromRGB(52, 54, 66),
			CFrame.new(0.62, 2.0, -0.35) * CFrame.Angles(0, 0, math.rad(90))
		)
		for tooth = -1, 1 do
			attachPickaxePart(
				tool,
				handle,
				"ExTooth",
				Vector3.new(0.3, 0.2, 0.5),
				nil,
				Enum.Material.Metal,
				Color3.fromRGB(220, 224, 232),
				CFrame.new(tooth * 0.8, 0.36, -3.2)
			)
		end
		local lip = tool:FindFirstChild("ExBucketLip")
		if lip then
			addToolTrail(tool, lip, Vector3.new(-1.1, 0, 0), lip, Vector3.new(1.1, 0, 0), def.Color, 0.2)
		end
	elseif key == "Drill" then
		-- Side handle, battery pack and cooling vents.
		attachPickaxePart(
			tool,
			handle,
			"DrillSideHandle",
			Vector3.new(0.9, 0.26, 0.26),
			Enum.PartType.Cylinder,
			Enum.Material.SmoothPlastic,
			Color3.fromRGB(36, 38, 46),
			CFrame.new(-0.95, 1.2, -0.35)
		)
		attachPickaxePart(
			tool,
			handle,
			"DrillBattery",
			Vector3.new(0.9, 0.5, 0.7),
			nil,
			Enum.Material.SmoothPlastic,
			Color3.fromRGB(36, 38, 46),
			CFrame.new(0, -0.95, 0.1)
		)
		for vent = 0, 2 do
			attachPickaxePart(
				tool,
				handle,
				"DrillVent",
				Vector3.new(1.14, 0.1, 0.5),
				nil,
				Enum.Material.SmoothPlastic,
				Color3.fromRGB(36, 38, 46),
				CFrame.new(0, 1.0 + vent * 0.2, 0.55)
			)
		end
		local tip = tool:FindFirstChild("DrillTip")
		local back = tool:FindFirstChild("DrillBack")
		if tip and back then
			addToolTrail(tool, tip, Vector3.new(0, 0, 0), back, Vector3.new(0, 0.3, 0), def.Accent, 0.12)
		end
	elseif key == "QuakeHammer" then
		-- v11: a massive double-faced stone-and-steel maul with glowing quake plates.
		attachPickaxePart(
			tool,
			handle,
			"QuakeCollar",
			Vector3.new(0.85, 0.5, 0.85),
			Enum.PartType.Cylinder,
			Enum.Material.Metal,
			Color3.fromRGB(64, 62, 74),
			CFrame.new(0, 0.95, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
		attachPickaxePart(
			tool,
			handle,
			"QuakeHead",
			Vector3.new(2.9, 1.35, 1.5),
			nil,
			Enum.Material.Slate,
			Color3.fromRGB(86, 78, 92),
			CFrame.new(0, 1.55, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"QuakeFaceA",
			Vector3.new(1.7, 1.05, 0.22),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0, 1.55, -0.82)
		)
		attachPickaxePart(
			tool,
			handle,
			"QuakeFaceB",
			Vector3.new(1.7, 1.05, 0.22),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0, 1.55, 0.82)
		)
		attachPickaxePart(
			tool,
			handle,
			"QuakeCrack",
			Vector3.new(0.24, 0.5, 1.62),
			nil,
			Enum.Material.Neon,
			def.Color,
			CFrame.new(0, 2.05, 0)
		)
		for _, side in ipairs({ -1, 1 }) do
			attachPickaxePart(
				tool,
				handle,
				"QuakeSpike",
				Vector3.new(0.9, 0.36, 0.36),
				Enum.PartType.Cylinder,
				Enum.Material.Metal,
				Color3.fromRGB(52, 50, 62),
				CFrame.new(side * 1.75, 1.55, 0)
			)
		end
		local faceA = tool:FindFirstChild("QuakeFaceA")
		local faceB = tool:FindFirstChild("QuakeFaceB")
		if faceA and faceB then
			addToolTrail(tool, faceA, Vector3.new(0, 0, 0), faceB, Vector3.new(0, 0, 0), def.Color, 0.14)
		end
	elseif key == "FrostLaser" then
		-- v11: a sleek icy beam rifle with a glowing barrel core and scope.
		attachPickaxePart(
			tool,
			handle,
			"FrostBody",
			Vector3.new(0.78, 0.92, 2.5),
			nil,
			Enum.Material.Ice,
			def.Color,
			CFrame.new(0, 1.25, -0.55)
		)
		attachPickaxePart(
			tool,
			handle,
			"FrostGrip",
			Vector3.new(0.56, 0.9, 0.7),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(58, 66, 84),
			CFrame.new(0, 0.55, 0.1)
		)
		attachPickaxePart(
			tool,
			handle,
			"FrostBarrel",
			Vector3.new(0.46, 1.5, 0.46),
			Enum.PartType.Cylinder,
			Enum.Material.Metal,
			Color3.fromRGB(196, 204, 222),
			CFrame.new(0, 1.28, -2.2) * CFrame.Angles(0, math.rad(90), 0)
		)
		local muzzle = attachPickaxePart(
			tool,
			handle,
			"FrostMuzzle",
			Vector3.new(0.62, 0.34, 0.62),
			Enum.PartType.Cylinder,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0, 1.28, -2.95) * CFrame.Angles(0, math.rad(90), 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"FrostCore",
			Vector3.new(0.22, 0.2, 1.5),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0, 1.76, -0.7)
		)
		attachPickaxePart(
			tool,
			handle,
			"FrostScope",
			Vector3.new(0.3, 0.3, 0.9),
			Enum.PartType.Cylinder,
			Enum.Material.Metal,
			Color3.fromRGB(72, 82, 104),
			CFrame.new(0.42, 1.82, -0.4) * CFrame.Angles(0, math.rad(90), 0)
		)
		local light = Instance.new("PointLight")
		light.Color = def.Color
		light.Range = 9
		light.Brightness = 1.4
		light.Shadows = false
		light.Parent = muzzle
		local body = tool:FindFirstChild("FrostBody")
		if muzzle and body then
			addToolTrail(tool, muzzle, Vector3.new(0, 0, 0), body, Vector3.new(0, 0.2, 0), def.Accent, 0.09)
		end
	elseif key == "RockBlaster" then
		-- v12: a heavy shoulder-mounted blaster with a glowing fuse and a wide
		-- blast barrel, for clearing a 5x5 area in one slow shot.
		attachPickaxePart(
			tool,
			handle,
			"BlastGrip",
			Vector3.new(0.58, 0.36, 0.58),
			nil,
			Enum.Material.Metal,
			Color3.fromRGB(58, 66, 84),
			CFrame.new(0, -0.55, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"BlastTank",
			Vector3.new(1.3, 1.4, 1.6),
			nil,
			Enum.Material.Metal,
			def.Color,
			CFrame.new(0, 1.4, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"BlastBarrel",
			Vector3.new(0.9, 2.2, 0.9),
			Enum.PartType.Cylinder,
			Enum.Material.Metal,
			Color3.fromRGB(72, 78, 94),
			CFrame.new(0, 2.1, -1.5) * CFrame.Angles(0, math.rad(90), 0)
		)
		local fuse = attachPickaxePart(
			tool,
			handle,
			"BlastFuse",
			Vector3.new(0.26, 0.9, 0.26),
			Enum.PartType.Cylinder,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0, 3.3, -1.5) * CFrame.Angles(0, math.rad(90), 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"BlastStripeLeft",
			Vector3.new(0.08, 0.4, 1.4),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(-0.67, 2.1, 0)
		)
		attachPickaxePart(
			tool,
			handle,
			"BlastStripeRight",
			Vector3.new(0.08, 0.4, 1.4),
			nil,
			Enum.Material.Neon,
			def.Accent,
			CFrame.new(0.67, 2.1, 0)
		)
		if fuse then
			addToolTrail(tool, fuse, Vector3.new(0, 0, 0), fuse, Vector3.new(0, 0.4, 0), def.Color, 0.14)
		end
	end

	return tool
end

local function firstEquippedTool(character)
	if not character then
		return nil
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("ToolKind") ~= nil then
			return child
		end
	end
	return nil
end

-- Applies the crystal skills that touch a pickaxe (Miner's Rhythm swing speed,
-- Strong Arm damage) to the tool's attributes, so the client-side swing rate
-- and the HUD match what the server will actually use.
local function applySkillToPickaxe(tool, profile)
	if not tool then
		return
	end
	local rhythm = skillLevel(profile, "MinersRhythm")
	local arm = skillLevel(profile, "StrongArm")
	local baseCooldown = tonumber(tool:GetAttribute("SwingCooldown")) or 0.42
	local baseDamage = tonumber(tool:GetAttribute("ToolDamage")) or 1
	local cooldown = math.max(0.06, baseCooldown * (1 - rhythm * Shared.skill("MinersRhythm").Effect))
	local damage = math.max(1, math.floor(baseDamage * (1 + arm * Shared.skill("StrongArm").Effect) + 0.5))
	tool:SetAttribute("SwingCooldown", math.floor(cooldown * 100 + 0.5) / 100)
	tool:SetAttribute("ToolDamage", damage)
end

local function givePickaxe(player, profile, equip)
	local character = player.Character
	local wasEquipped = character ~= nil and character:FindFirstChild("Pickaxe") ~= nil
	destroyOldPickaxes(player)

	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local tool = makePickaxe(profile.PickTier, profile.PickGrades[profile.PickTier] or 1)
	applySkillToPickaxe(tool, profile)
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

local function destroyAllTools(player)
	local character = player.Character
	if character then
		for _, child in ipairs(character:GetChildren()) do
			if
				child:IsA("Tool")
				and (
					child:GetAttribute("ToolKind") ~= nil
					or child.Name == "Pickaxe"
					or child.Name == "Excavator"
					or child.Name == "Drill"
				)
			then
				child:Destroy()
			end
		end
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in ipairs(backpack:GetChildren()) do
			if
				child:IsA("Tool")
				and (
					child:GetAttribute("ToolKind") ~= nil
					or child.Name == "Pickaxe"
					or child.Name == "Excavator"
					or child.Name == "Drill"
				)
			then
				child:Destroy()
			end
		end
	end
end

-- Full loadout for a fresh character: Pickaxe (equipped) plus every owned
-- power tool in the Backpack, in hotbar order Pickaxe, Excavator, Drill.
local function giveAllTools(player, profile, equipPickaxe)
	local character = player.Character
	destroyAllTools(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end

	local pickaxe = makePickaxe(profile.PickTier, profile.PickGrades[profile.PickTier] or 1)
	applySkillToPickaxe(pickaxe, profile)
	pickaxe.Parent = backpack
	for _, toolKey in ipairs(Shared.PowerToolOrder) do
		if ownsTool(profile, toolKey) then
			local powerTool = makePowerTool(toolKey)
			if powerTool then
				powerTool.Parent = backpack
			end
		end
	end

	if equipPickaxe then
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			pcall(function()
				humanoid:EquipTool(pickaxe)
			end)
		end
	end
end

-- Adds a newly bought power tool to the Backpack and equips it right away.
local function addPowerTool(player, key)
	local tool = makePowerTool(key)
	if not tool then
		return nil
	end
	local character = player.Character
	if character then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and child.Name == tool.Name then
				child:Destroy()
			end
		end
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		tool:Destroy()
		return nil
	end
	for _, child in ipairs(backpack:GetChildren()) do
		if child:IsA("Tool") and child.Name == tool.Name then
			child:Destroy()
		end
	end
	tool.Parent = backpack
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		pcall(function()
			humanoid:EquipTool(tool)
		end)
	end
	return tool
end

local function swingPickaxe(player, cooldown)
	local character = player.Character
	if not character then
		return
	end
	local tool = firstEquippedTool(character)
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
	local duration = math.max(0.12, cooldown * 0.72)
	local tween = TweenService:Create(
		weld,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ C0 = base }
	)
	swingTweens[player] = tween
	tween:Play()
end

-- ===========================================================================
-- Economy: selling ore, camp upgrades and the lobby Pickaxe Workshop
-- ===========================================================================

-- ===========================================================================
-- Retention: Miner Pass, daily streak rewards and daily contracts
-- ===========================================================================

local function rewardSummary(reward)
	local bits = {}
	if (reward.Cash or 0) > 0 then
		table.insert(bits, "+$" .. formatNumber(reward.Cash) .. " Cash")
	end
	if (reward.Charms or 0) > 0 then
		table.insert(bits, "+" .. tostring(reward.Charms) .. " Lucky Charm" .. (reward.Charms == 1 and "" or "s"))
	end
	if (reward.TimeBoosts or 0) > 0 then
		table.insert(
			bits,
			"+" .. tostring(reward.TimeBoosts) .. " Time Boost" .. (reward.TimeBoosts == 1 and "" or "s")
		)
	end
	if (reward.PassXp or 0) > 0 then
		table.insert(bits, "+" .. tostring(reward.PassXp) .. " Pass XP")
	end
	return table.concat(bits, ", ")
end

local function ensureQuestDay(profile)
	local today = Shared.utcDay()
	if profile.QuestDay ~= today then
		profile.QuestDay = today
		profile.QuestProgress = {}
		profile.QuestClaimed = {}
	end
	return today
end

local function passTier(profile)
	return Shared.passTierForXp(profile.PassXp or 0)
end

local function passClaimable(profile)
	local tier = passTier(profile)
	local count = 0
	for index = 1, tier do
		if not profile.PassClaimed[index] then
			count += 1
		end
	end
	return count
end

local function questSummary(profile)
	ensureQuestDay(profile)
	local contracts = Shared.dailyContracts(profile.QuestDay)
	local list = {}
	local claimable = 0
	for _, def in ipairs(contracts) do
		local progress = math.min(def.Goal, math.max(0, profile.QuestProgress[def.Id] or 0))
		local claimed = profile.QuestClaimed[def.Id] == true
		if not claimed and progress >= def.Goal then
			claimable += 1
		end
		table.insert(list, {
			Id = def.Id,
			Metric = def.Metric,
			Name = def.Name,
			Goal = def.Goal,
			Cash = def.Cash,
			PassXp = def.PassXp,
			Progress = progress,
			Claimed = claimed,
		})
	end
	return list, claimable
end

local function dailyPreview(profile)
	local today = Shared.utcDay()
	local streak
	if profile.DailyClaimedDay == today then
		streak = profile.DailyStreak or 0
	elseif profile.DailyClaimedDay == today - 1 then
		streak = (profile.DailyStreak or 0) + 1
	else
		streak = 1
	end
	return streak, Shared.dailyCycleDay(streak)
end

-- Writes the small summary attributes the HUD reads every frame.
local function syncProgressionStats(player, profile)
	if not (player and profile) then
		return
	end
	local today = Shared.utcDay()
	ensureQuestDay(profile)
	local _, questReady = questSummary(profile)
	local tier = passTier(profile)
	player:SetAttribute("PassXp", profile.PassXp or 0)
	player:SetAttribute("PassTier", tier)
	player:SetAttribute("PassClaimable", passClaimable(profile))
	player:SetAttribute("PassXpNext", tier < Shared.Pass.TierCount and Shared.passXpForTier(tier + 1) or 0)
	player:SetAttribute("DailyReady", profile.DailyClaimedDay ~= today)
	player:SetAttribute("DailyStreak", profile.DailyStreak or 0)
	player:SetAttribute("QuestClaimable", questReady)
end

local function pushProgression(player, profile, justDaily)
	if not (player and player.Parent and profile) then
		return
	end
	local today = Shared.utcDay()
	ensureQuestDay(profile)
	local tier = passTier(profile)
	local contracts, questReady = questSummary(profile)
	local predictedStreak, predictedCycle = dailyPreview(profile)
	local claimed = {}
	for index = 1, Shared.Pass.TierCount do
		if profile.PassClaimed[index] then
			claimed[index] = true
		end
	end
	syncProgressionStats(player, profile)
	ProgressionEvent:FireClient(player, {
		Today = today,
		PassXp = profile.PassXp or 0,
		PassTier = tier,
		PassClaimed = claimed,
		PassClaimable = passClaimable(profile),
		Contracts = contracts,
		QuestClaimable = questReady,
		DailyReady = profile.DailyClaimedDay ~= today,
		DailyClaimedDay = profile.DailyClaimedDay or 0,
		DailyClaimedToday = profile.DailyClaimedDay == today,
		DailyStreak = profile.DailyStreak or 0,
		DailyPreviewStreak = predictedStreak,
		DailyPreviewDay = predictedCycle,
		JustClaimedDaily = justDaily == true,
		Cash = profile.Cash,
		Charms = profile.Charms,
		TimeBoosts = profile.TimeBoosts,
	})
end

local function addPassXp(player, profile, amount)
	if not profile or not amount or amount <= 0 then
		return false
	end
	local before = passTier(profile)
	profile.PassXp = (profile.PassXp or 0) + amount
	return passTier(profile) > before
end

-- Adds progress to whichever of today's three contracts uses this metric.
-- Returns the contracts that just reached their goal.
local function addContractProgress(profile, metric, amount)
	if not profile or not metric then
		return {}
	end
	ensureQuestDay(profile)
	local completed = {}
	for _, def in ipairs(Shared.dailyContracts(profile.QuestDay)) do
		if def.Metric == metric and not profile.QuestClaimed[def.Id] then
			local current = math.min(def.Goal, math.max(0, profile.QuestProgress[def.Id] or 0))
			local updated = math.min(def.Goal, current + (amount or 1))
			if updated ~= current then
				profile.QuestProgress[def.Id] = updated
				if current < def.Goal and updated >= def.Goal then
					table.insert(completed, def)
				end
			end
		end
	end
	return completed
end

local function grantReward(profile, reward)
	if not profile or not reward then
		return
	end
	profile.Cash += reward.Cash or 0
	if (reward.Charms or 0) > 0 then
		profile.Charms = math.min(99, (profile.Charms or 0) + reward.Charms)
	end
	if (reward.TimeBoosts or 0) > 0 then
		profile.TimeBoosts = math.min(99, (profile.TimeBoosts or 0) + reward.TimeBoosts)
	end
	if (reward.PassXp or 0) > 0 then
		addPassXp(nil, profile, reward.PassXp)
	end
end

local function celebrate(player, color, text)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = root and (root.Position + Vector3.new(0, 4, 0)) or (Shared.Lobby.Center + Vector3.new(0, 7, 0))
	FXEvent:FireAllClients({
		Kind = "Celebrate",
		Position = position,
		Color = color or Color3.fromRGB(255, 190, 80),
		Text = text,
	})
end

local function claimDaily(player, profile)
	local today = Shared.utcDay()
	if profile.DailyClaimedDay == today then
		notify(player, "Daily reward already claimed today - come back tomorrow!", "info")
		return
	end
	local streak = (profile.DailyClaimedDay == today - 1) and ((profile.DailyStreak or 0) + 1) or 1
	local cycleDay = Shared.dailyCycleDay(streak)
	local reward = Shared.dailyReward(cycleDay)
	profile.DailyClaimedDay = today
	profile.DailyStreak = streak
	grantReward(profile, reward)
	updateStats(player, profile)
	saveProfile(player)
	notify(
		player,
		string.format("Daily reward Day %d (streak %d): %s!", cycleDay, streak, rewardSummary(reward)),
		"daily"
	)
	pushProgression(player, profile, true)
	celebrate(player, Color3.fromRGB(255, 190, 80), string.format("DAILY DAY %d!", cycleDay))
end

local function applyPassReward(profile, tier)
	local reward = Shared.PassRewards[tier]
	if not reward then
		return nil
	end
	profile.PassClaimed[tier] = true
	grantReward(profile, reward)
	return reward
end

local function claimPassTier(player, profile, tier)
	tier = tonumber(tier)
	if not tier or tier ~= math.floor(tier) or tier < 1 or tier > Shared.Pass.TierCount then
		return
	end
	if profile.PassClaimed[tier] then
		notify(player, string.format("Miner Pass Tier %d reward is already claimed.", tier), "info")
		return
	end
	if passTier(profile) < tier then
		notify(
			player,
			string.format(
				"Reach Miner Pass Tier %d to claim this reward (%s / %s XP).",
				tier,
				formatNumber(profile.PassXp or 0),
				formatNumber(Shared.passXpForTier(tier))
			),
			"warn"
		)
		return
	end
	local reward = applyPassReward(profile, tier)
	updateStats(player, profile)
	saveProfile(player)
	notify(player, string.format("Miner Pass Tier %d claimed: %s!", tier, rewardSummary(reward)), "upgrade")
	pushProgression(player, profile)
	celebrate(player, Color3.fromRGB(204, 146, 255), string.format("TIER %d CLAIMED!", tier))
end

local function claimAllPass(player, profile)
	local tier = passTier(profile)
	local count = 0
	local cash = 0
	local charms = 0
	local boosts = 0
	for index = 1, tier do
		if not profile.PassClaimed[index] then
			local reward = applyPassReward(profile, index)
			if reward then
				count += 1
				cash += reward.Cash or 0
				charms += reward.Charms or 0
				boosts += reward.TimeBoosts or 0
			end
		end
	end
	if count == 0 then
		notify(player, "No Miner Pass rewards are ready to claim yet - keep mining to earn XP!", "info")
		return
	end
	updateStats(player, profile)
	saveProfile(player)
	local bits = { string.format("+$%s Cash", formatNumber(cash)) }
	if charms > 0 then
		table.insert(bits, "+" .. tostring(charms) .. " Lucky Charm" .. (charms == 1 and "" or "s"))
	end
	if boosts > 0 then
		table.insert(bits, "+" .. tostring(boosts) .. " Time Boost" .. (boosts == 1 and "" or "s"))
	end
	notify(
		player,
		string.format("Claimed %d Miner Pass reward%s: %s!", count, count == 1 and "" or "s", table.concat(bits, ", ")),
		"upgrade"
	)
	pushProgression(player, profile)
	celebrate(
		player,
		Color3.fromRGB(204, 146, 255),
		count == 1 and "1 REWARD CLAIMED!" or string.format("%d REWARDS CLAIMED!", count)
	)
end

local function claimContract(player, profile, questId)
	if type(questId) ~= "string" then
		return
	end
	ensureQuestDay(profile)
	local active = nil
	for _, def in ipairs(Shared.dailyContracts(profile.QuestDay)) do
		if def.Id == questId then
			active = def
			break
		end
	end
	if not active then
		return
	end
	if profile.QuestClaimed[active.Id] then
		notify(player, string.format("Contract already claimed today: %s.", active.Name), "info")
		return
	end
	local progress = profile.QuestProgress[active.Id] or 0
	if progress < active.Goal then
		notify(
			player,
			string.format("Contract not finished yet: %s (%d / %d).", active.Name, math.floor(progress), active.Goal),
			"warn"
		)
		return
	end
	profile.QuestClaimed[active.Id] = true
	grantReward(profile, { Cash = active.Cash, PassXp = active.PassXp })
	updateStats(player, profile)
	saveProfile(player)
	notify(
		player,
		string.format(
			"Contract complete: %s - +$%s Cash, +%d Pass XP!",
			active.Name,
			formatNumber(active.Cash),
			active.PassXp
		),
		"upgrade"
	)
	pushProgression(player, profile)
	celebrate(player, Color3.fromRGB(110, 225, 255), "CONTRACT DONE!")
end

local function sellOre(player, profile)
	if phase ~= "Running" or not profile or not profile.InRun or profile.BagCount <= 0 then
		return false
	end
	local count = profile.BagCount
	local baseValue = Shared.bagValue(profile.Bag)
	local payout = orePayout(profile, baseValue)

	profile.Bag = {}
	profile.BagCount = 0
	profile.RunCoins += payout -- mountain Coins; banked as lobby Cash at Results
	profile.RunCash += payout -- gross Coins earned this run (for the results breakdown)
	profile.Trips += 1
	addContractProgress(profile, "coins", payout)
	addContractProgress(profile, "sales", 1)
	syncProgressionStats(player, profile)
	updateStats(player, profile)

	-- The Smelter puffs smoke and flares up whenever ore is sold.
	triggerSmelt()

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		FXEvent:FireAllClients({
			Kind = "Sell",
			Position = root.Position + Vector3.new(0, 7, 0),
			Amount = payout,
		})
	end

	if payout > 0 then
		notify(player, string.format("Sold %d ore for %s Coins!", count, formatNumber(payout)), "sale")
	end
	saveProfile(player)
	return true
end

-- Permanent grade upgrades (Reinforced / Military Grade) are bought with lobby
-- Cash at the Pickaxe Workshop. They only work while in the lobby.
local function playerInLobby(player)
	if phase ~= "Lobby" and phase ~= "Results" then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root.Position.Z >= 150
end

local function handlePickaxeAction(player, action, tierIndex)
	local profile = profiles[player]
	if not profile then
		return
	end
	if not playerInLobby(player) then
		notify(player, "The Pickaxe Workshop is in the lobby - spend Cash there between runs.", "warn")
		return
	end

	-- Endgame power tools: buy once with Cash, then kept in the hotbar.
	-- v11 progression tools (Quake Hammer, Frost Laser) are not sold - they
	-- are awarded by their mountain's Mountain Heart.
	if action == "buy_tool" then
		local def = type(tierIndex) == "string" and Shared.PowerTools[tierIndex] or nil
		if not def then
			return
		end
		if (def.Cost or 0) <= 0 then
			local from = def.RequiredMountain and Shared.Mountains[def.RequiredMountain]
			notify(
				player,
				string.format(
					"%s is a progression reward - break the Mountain Heart on %s to earn it!",
					def.Name,
					from and from.Name or "a later mountain"
				),
				"info"
			)
			return
		end
		if ownsTool(profile, tierIndex) then
			notify(player, string.format("%s is already owned!", def.Name), "info")
			return
		end
		if profile.Cash < def.Cost then
			notify(
				player,
				string.format(
					"Need $%s Cash for the %s (you have $%s Cash).",
					formatNumber(def.Cost),
					def.Name,
					formatNumber(profile.Cash)
				),
				"warn"
			)
			return
		end
		profile.Cash -= def.Cost
		profile["Owns" .. tierIndex] = true
		updateStats(player, profile)
		saveProfile(player)
		addPowerTool(player, tierIndex)
		notify(
			player,
			string.format(
				"%s bought for $%s Cash! It's in your hotbar - switch tools from the hotbar.",
				def.Name,
				formatNumber(def.Cost)
			),
			"upgrade"
		)
		FXEvent:FireAllClients({
			Kind = "Upgrade",
			Position = Shared.Lobby.Workshop + Vector3.new(0, 5, 0),
			Color = def.Color,
		})
		return
	end

	if action ~= "upgrade" and action ~= nil then
		return
	end
	if
		type(tierIndex) ~= "number"
		or tierIndex ~= math.floor(tierIndex)
		or tierIndex < 1
		or tierIndex > #Shared.Pickaxes
	then
		return
	end

	local base = Shared.Pickaxes[tierIndex]
	local grade = profile.PickGrades[tierIndex] or 1
	local cost = Shared.pickaxeUpgradeCost(tierIndex, grade)
	if not cost then
		notify(player, string.format("%s is already Military Grade!", base.Name), "info")
		return
	end

	local nextGrade = grade + 1
	local nextName = Shared.pickaxeName(tierIndex, nextGrade)
	if profile.Cash < cost then
		notify(
			player,
			string.format(
				"Need $%s Cash for the %s (you have $%s Cash).",
				formatNumber(cost),
				nextName,
				formatNumber(profile.Cash)
			),
			"warn"
		)
		return
	end

	profile.Cash -= cost
	profile.PickGrades[tierIndex] = nextGrade
	updateStats(player, profile)
	if profile.PickTier == tierIndex then
		givePickaxe(player, profile, false)
	end
	saveProfile(player)

	local damage, cooldown = Shared.pickaxeStats(tierIndex, nextGrade)
	notify(player, string.format("%s forged! Damage %d, swing %.2fs.", nextName, damage, cooldown), "upgrade")
	local visual = Shared.pickaxeVisual(tierIndex, nextGrade)
	FXEvent:FireAllClients({
		Kind = "Upgrade",
		Position = Shared.Lobby.Workshop + Vector3.new(0, 5, 0),
		Color = visual.HeadColor,
	})
end

-- Temporary regular tier upgrades (Wooden -> Stone -> ... -> Diamond) are
-- bought with mountain Coins at the Pickaxe Forge during a run. They use the
-- permanent grade of whichever tier you reach and reset at the end of the run.
local function tryUpgradePickaxe(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if phase ~= "Running" or not profile.InRun then
		notify(player, "The Pickaxe Forge only works during a mining run.", "warn")
		return
	end
	local nextTier = Shared.Pickaxes[profile.PickTier + 1]
	if not nextTier then
		notify(player, "Your pickaxe is already Diamond for this run!", "info")
		return
	end
	local cost = nextTier.Cost or 0
	if profile.RunCoins < cost then
		notify(
			player,
			string.format(
				"Need %s Coins for the %s (you have %s Coins).",
				formatNumber(cost),
				nextTier.Name,
				formatNumber(profile.RunCoins)
			),
			"warn"
		)
		return
	end

	profile.RunCoins -= cost
	profile.PickTier += 1
	updateStats(player, profile)
	givePickaxe(player, profile, false)

	local grade = profile.PickGrades[profile.PickTier] or 1
	local displayName = Shared.pickaxeName(profile.PickTier, grade)
	local damage, cooldown = Shared.pickaxeStats(profile.PickTier, grade)
	notify(
		player,
		string.format(
			"%s equipped for this run! Damage %d, swing %.2fs. Resets after the run.",
			displayName,
			damage,
			cooldown
		),
		"upgrade"
	)
	local visual = Shared.pickaxeVisual(profile.PickTier, grade)
	FXEvent:FireAllClients({
		Kind = "Upgrade",
		Position = Shared.Locations.Forge + Vector3.new(0, 5, 0),
		Color = visual.HeadColor,
	})
end

local function tryUpgradeBackpack(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if phase ~= "Running" or not profile.InRun then
		notify(player, "Upgrades only work during a mining run.", "warn")
		return
	end
	local nextTier = Shared.Backpacks[profile.BagTier + 1]
	if not nextTier then
		notify(player, "Your backpack is already maxed out!", "info")
		return
	end
	if profile.RunCoins < nextTier.Cost then
		notify(
			player,
			string.format(
				"Need %s Coins for the %s (you have %s Coins).",
				formatNumber(nextTier.Cost),
				nextTier.Name,
				formatNumber(profile.RunCoins)
			),
			"warn"
		)
		return
	end

	profile.RunCoins -= nextTier.Cost
	profile.BagTier += 1
	updateStats(player, profile)
	saveProfile(player)

	notify(
		player,
		string.format(
			"%s bought for %s Coins! Backpack now holds %d ore.",
			nextTier.Name,
			formatNumber(nextTier.Cost),
			nextTier.Capacity
		),
		"upgrade"
	)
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
	if phase ~= "Running" or not profile.InRun then
		notify(player, "Upgrades only work during a mining run.", "warn")
		return
	end
	local nextTier = Shared.Boots[profile.BootsTier + 1]
	if not nextTier then
		notify(player, "Your boots are already maxed out!", "info")
		return
	end
	if profile.RunCoins < nextTier.Cost then
		notify(
			player,
			string.format(
				"Need %s Coins for the %s (you have %s Coins).",
				formatNumber(nextTier.Cost),
				nextTier.Name,
				formatNumber(profile.RunCoins)
			),
			"warn"
		)
		return
	end

	profile.RunCoins -= nextTier.Cost
	profile.BootsTier += 1
	updateStats(player, profile)
	applyBoots(player, profile)
	saveProfile(player)

	notify(
		player,
		string.format(
			"%s laced up for %s Coins! Speed %d, jump power %d.",
			nextTier.Name,
			formatNumber(nextTier.Cost),
			nextTier.Speed,
			nextTier.Jump
		),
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
	Crystal = true,
	Copper = true, -- v11 mountain ores also form small veins
	Silver = true,
	Obsidian = true,
}

-- v15: the mountain is a pure-data grid. Every live block is a plain table
-- { Ore, Hp, MaxHp, Ix, Iz, K } stored in blockGrid under its numeric cell key
-- (globals: the server chunk sits at Luau's 200-local limit).
function cellKey(ix, iz, k)
	return (ix + R) + GRID_W * ((iz + R) + GRID_W * k)
end

function cellCenter(ix, iz, k)
	return Vector3.new(CX + ix * B, k * B + B * 0.5, CZ + iz * B)
end

function gridAt(ix, iz, k)
	if ix < -R or ix > R or iz < -R or iz > R or k < 0 or k >= Peak then
		return nil
	end
	return blockGrid[cellKey(ix, iz, k)]
end

local function variantColor(color, rng, spread)
	local factor = 1 + rng:NextNumber(-(spread or 0.05), spread or 0.05)
	return Color3.new(
		math.clamp(color.R * factor, 0, 1),
		math.clamp(color.G * factor, 0, 1),
		math.clamp(color.B * factor, 0, 1)
	)
end

-- Rolls the ore (or Stone) for one block. Every mountain brings its own ore
-- table (Shared.Mountains[key].Ores); Verdant Peak's table is identical to
-- the pre-v11 hardcoded probabilities, so its layouts have not changed.
local function rollOre(rng, depth, elevation, depthNorm, radial)
	local mdef = activeMountain
	-- Surface: Verdant keeps its grass on the lower slopes and dirt pockets.
	-- The three later mountains are bare rock / sand / ice to the top.
	if mdef.Key == "Verdant" then
		if depth == 0 then
			if elevation < 0.5 and rng:NextNumber() < ((elevation < 0.32) and 0.82 or 0.08) then
				return "Dirt"
			end
		elseif depth <= 1 and elevation < 0.22 and rng:NextNumber() < 0.7 then
			return "Dirt"
		end
	end

	local roll = rng:NextNumber()
	local acc = 0
	for _, rule in ipairs(mdef.Ores) do
		if not rule.MinDepth or depth >= rule.MinDepth then
			acc += (rule.Base or 0) + (rule.Elev or 0) * elevation + (rule.Depth or 0) * depthNorm + (rule.RadialDepth or 0) * radial * depthNorm + (rule.RadialElev or 0) * radial * depthNorm * elevation
			if roll < acc then
				return rule.Key
			end
		end
	end
	return "Stone"
end

-- ===========================================================================
-- v14 smooth terrain helpers (script globals: the file is at Luau's 200-local limit)
--
-- The mountain's shape and colour are painted into Roblox Terrain using 4-stud
-- voxels, while every logical block stays as an invisible, non-colliding Part
-- carrying Mineable/Ore/Hp, its ore nuggets and glow lights. Players walk on
-- the smooth terrain; raycasts hit the invisible part box first, so targeting,
-- mining, rewards and the rigs all keep using the same block grid.
-- ===========================================================================

TERRAIN_SLOT_FIRST = 23 -- slots 23-63 are free custom material slots
TERRAIN_SLOT_LIMIT = 41 -- 63 - 23 + 1
TERRAIN_CARVE_WARNED = false

-- Every Enum.Material that is valid as a terrain base material (Air/Water excluded).
TERRAIN_BASE_MATERIALS = {
	[Enum.Material.Asphalt] = true,
	[Enum.Material.Basalt] = true,
	[Enum.Material.Brick] = true,
	[Enum.Material.Cobblestone] = true,
	[Enum.Material.Concrete] = true,
	[Enum.Material.CrackedLava] = true,
	[Enum.Material.Glacier] = true,
	[Enum.Material.Grass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Ice] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Limestone] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Pavement] = true,
	[Enum.Material.Rock] = true,
	[Enum.Material.Salt] = true,
	[Enum.Material.Sand] = true,
	[Enum.Material.Sandstone] = true,
	[Enum.Material.Slate] = true,
	[Enum.Material.Snow] = true,
	[Enum.Material.WoodPlanks] = true,
}

function terrainSafeMaterial(material, fallback)
	if material and TERRAIN_BASE_MATERIALS[material] then
		return material
	end
	return fallback
end

function terrainShade(color, factor)
	return Color3.new(
		math.clamp(color.R * factor, 0, 1),
		math.clamp(color.G * factor, 0, 1),
		math.clamp(color.B * factor, 0, 1)
	)
end

-- Builds one mountain's colour palette. Each entry becomes one custom terrain
-- material slot: a valid base material plus a tint colour.
function buildMountainPalette(mdef)
	local slots = {}
	local colors = {}
	local materials = {}
	local used = 0

	local function addSlot(material, color)
		if used >= TERRAIN_SLOT_LIMIT then
			return TERRAIN_SLOT_FIRST
		end
		used += 1
		local index = TERRAIN_SLOT_FIRST + used - 1
		slots[used] = { index = index, material = material, color = color }
		colors[index] = color
		materials[index] = material
		return index
	end

	local rockMat = terrainSafeMaterial(mdef.RockMaterial, Enum.Material.Rock)
	local palette = {
		slots = slots,
		colors = colors,
		materials = materials,
		stone = { shallow = {}, deep = {} },
		ores = {},
	}

	-- Stone: four strata bands at two depth shades, like the old block shading.
	local bandFactors = { 0.952, 0.985, 1.02, 1.056 }
	for band = 1, 4 do
		palette.stone.shallow[band] = addSlot(rockMat, terrainShade(mdef.StoneColor, bandFactors[band] + 0.02))
		palette.stone.deep[band] = addSlot(rockMat, terrainShade(mdef.StoneColor, bandFactors[band] * 0.8))
	end

	-- Summit cap (snow, sun-baked sandstone, lava crust). Skipped when the
	-- mountain's cap never shows (Emberforge CapElevation 2.0).
	if (mdef.CapElevation or 2) <= 1 then
		palette.cap = addSlot(
			terrainSafeMaterial(mdef.CapMaterial, Enum.Material.Snow),
			mdef.CapColor or Color3.fromRGB(236, 242, 250)
		)
	end

	local dirtColor = mdef.DirtColor or Color3.fromRGB(112, 82, 54)
	local dirtMat = terrainSafeMaterial(mdef.DirtMaterial, Enum.Material.Ground)
	palette.dirtShallow = addSlot(dirtMat, dirtColor)
	palette.dirtDeep = addSlot(dirtMat, terrainShade(dirtColor, 0.78))
	palette.dirtTop = addSlot(
		terrainSafeMaterial(mdef.DirtTopMaterial, Enum.Material.Grass),
		mdef.DirtTopColor or Color3.fromRGB(88, 140, 70)
	)

	if mdef.LavaVeins then
		palette.lava = addSlot(Enum.Material.CrackedLava, Color3.fromRGB(255, 108, 48))
	end

	-- One slot per ore that can appear on this mountain (the Heart always can).
	local oreKeys = { "Heart" }
	local function addOreKey(key)
		if key and key ~= "Heart" and not palette.ores[key] and table.find(oreKeys, key) == nil then
			table.insert(oreKeys, key)
		end
	end
	for _, rule in ipairs(mdef.Ores or {}) do
		addOreKey(rule.Key)
	end
	if mdef.Relic then
		addOreKey(mdef.Relic.Key)
	end
	for _, key in ipairs(oreKeys) do
		local def = Shared.Blocks[key]
		if def then
			local baseMat = def.Material
			if baseMat == Enum.Material.Slate or not TERRAIN_BASE_MATERIALS[baseMat] then
				baseMat = rockMat
			end
			-- v15: no more ore nugget Parts, so the voxel itself carries more
			-- of the ore's accent colour to stay easy to spot on the wall.
			local tint = def.Color
			if def.Glow or def.Relic then
				tint = def.Color:Lerp(def.Accent, 0.55)
			else
				tint = def.Color:Lerp(def.Accent, 0.34)
			end
			palette.ores[key] = addSlot(baseMat, tint)
		end
	end

	return palette
end

function applyMountainSlots(terrain, palette)
	for _, slot in ipairs(palette.slots) do
		terrain:SetMaterialSlot(slot.index, slot.material, "", slot.color)
	end
end

-- v15: broken blocks are queued by breakBlock and carved out of the terrain in
-- one batch per layer at the end of a swing / rig bite, instead of one
-- FillBlock per block. Only SolidOccupancy is written back, so every surviving
-- voxel keeps its custom material slot. Per-block FillBlock is the fallback.
carveQueue = {}

local function carveVoxelsBatched(cells)
	local terrain = Workspace.Terrain
	local byLayer = {}
	local order = {}
	for _, c in ipairs(cells) do
		local ix, iz, k = c[1], c[2], c[3]
		local bucket = byLayer[k]
		if not bucket then
			bucket = { minIx = ix, maxIx = ix, minIz = iz, maxIz = iz, cells = {} }
			byLayer[k] = bucket
			table.insert(order, k)
		else
			if ix < bucket.minIx then
				bucket.minIx = ix
			elseif ix > bucket.maxIx then
				bucket.maxIx = ix
			end
			if iz < bucket.minIz then
				bucket.minIz = iz
			elseif iz > bucket.maxIz then
				bucket.maxIz = iz
			end
		end
		table.insert(bucket.cells, { ix, iz })
	end
	for _, k in ipairs(order) do
		local b = byLayer[k]
		-- Region3 covering this layer's column span, snapped to the 4-stud
		-- voxel grid so array indices are exactly (ix - minIx + 1, 1, iz - minIz + 1).
		local minCorner = Vector3.new(CX - 2 + b.minIx * B, k * B, CZ - 2 + b.minIz * B)
		local maxCorner = Vector3.new(CX - 2 + (b.maxIx + 1) * B, (k + 1) * B, CZ - 2 + (b.maxIz + 1) * B)
		local region = Region3.new(minCorner, maxCorner)
		local _, occupancies = terrain:ReadVoxels(region, 4)
		for _, cell in ipairs(b.cells) do
			local column = occupancies[cell[1] - b.minIx + 1]
			local plane = column and column[1]
			local zi = cell[2] - b.minIz + 1
			if plane and plane[zi] ~= nil then
				plane[zi] = 0
			end
		end
		terrain:WriteVoxelChannels(region, 4, { SolidOccupancy = occupancies })
	end
end

-- Removes one block's voxel from the smooth terrain (single-block fallback).
function carveMountainVoxel(ix, k, iz)
	local ok, err = pcall(function()
		Workspace.Terrain:FillBlock(CFrame.new(cellCenter(ix, iz, k)), Vector3.new(B, B, B), Enum.Material.Air)
	end)
	if not ok and not TERRAIN_CARVE_WARNED then
		TERRAIN_CARVE_WARNED = true
		warn("[Mine a Mountain] Terrain carve failed: " .. tostring(err))
	end
end

-- Carves every block queued by breakBlock since the last flush.
function flushCarveQueue()
	local cells = carveQueue
	if #cells == 0 then
		return
	end
	carveQueue = {}
	if not mountainTerrainOk then
		return -- the mountain is made of fallback cubes, nothing to carve
	end
	local ok, err = pcall(carveVoxelsBatched, cells)
	if not ok then
		if not TERRAIN_CARVE_WARNED then
			TERRAIN_CARVE_WARNED = true
			warn("[Mine a Mountain] Batch terrain carve failed, falling back: " .. tostring(err))
		end
		for _, c in ipairs(cells) do
			carveMountainVoxel(c[1], c[3], c[2])
		end
	end
end

-- v15: packs the whole block grid for clients into byte strings indexed by
-- cellKey (Ore: 0 = empty, otherwise an index into Ores; Hp / MaxHp: 0-255).
-- The payload is small (~44 KB per string on Verdant Peak) and lets the client
-- target blocks, preview swing areas and show HP without any Parts.
function buildMountainPayload()
	local size = GRID_W * GRID_W * Peak
	local oreBuf = buffer.create(size)
	local hpBuf = buffer.create(size)
	local maxBuf = buffer.create(size)
	local oreList = {}
	local oreIndex = {}
	for _, info in pairs(blockGrid) do
		local idx = oreIndex[info.Ore]
		if not idx then
			table.insert(oreList, info.Ore)
			idx = #oreList
			oreIndex[info.Ore] = idx
		end
		local key = cellKey(info.Ix, info.Iz, info.K)
		buffer.writeu8(oreBuf, key, idx)
		buffer.writeu8(hpBuf, key, math.clamp(math.floor(info.Hp + 0.5), 0, 255))
		buffer.writeu8(maxBuf, key, math.clamp(info.MaxHp, 1, 255))
	end
	return {
		W = GRID_W,
		R = R,
		Peak = Peak,
		CX = CX,
		CZ = CZ,
		B = B,
		Ores = oreList,
		Ore = buffer.tostring(oreBuf),
		Hp = buffer.tostring(hpBuf),
		MaxHp = buffer.tostring(maxBuf),
		Version = mountainVersion,
	}
end

-- Bumps the mountain version, stores the fresh payload and pushes it to every
-- client. Joining players fetch the same data through the GetMountainData
-- RemoteFunction (see its OnServerInvoke near the top of this file).
function publishMountainData()
	mountainVersion += 1
	mountainPayload = buildMountainPayload()
	MountainDataEvent:FireAllClients(mountainPayload)
end

-- v15 fallback: only used when writing the smooth terrain fails. Rebuilds the
-- old visible solid cubes from blockGrid so the mountain is still playable.
function buildFallbackBlocks(mountain)
	for _, info in pairs(blockGrid) do
		local def = Shared.Blocks[info.Ore]
		local block = Instance.new("Part")
		block.Name = "Block_" .. info.Ore
		block.Anchored = true
		block.CanCollide = true
		block.CanQuery = true
		block.CanTouch = false
		block.CastShadow = true
		block.TopSurface = Enum.SurfaceType.Smooth
		block.BottomSurface = Enum.SurfaceType.Smooth
		block.Material = def and def.Material or Enum.Material.Slate
		block.Color = def and def.Color or Color3.fromRGB(126, 132, 142)
		if def and def.Relic then
			block.Material = def.AccentMaterial
			block.Color = def.Accent
		end
		block.Size = Vector3.new(B, B, B)
		block.CFrame = CFrame.new(cellCenter(info.Ix, info.Iz, info.K))
		block:SetAttribute("MineBlock", true)
		block.Parent = mountain
		info.Part = block
	end
end

local function generateMountain(seed)
	local existing = worldFolder:FindFirstChild("Mountain")
	if existing then
		existing:Destroy()
	end
	blockGrid = {}
	carveQueue = {}
	heartFound = false
	mountainTerrainOk = false
	mountainVersion += 1 -- any old mountain's FX / payload is now stale

	local mountain = Instance.new("Folder")
	mountain.Name = "Mountain"
	mountain.Parent = worldFolder

	-- TEMPORARY TEST: while Shared.Config.SkipMountain is true, build only a
	-- tiny 4-block pile instead of the full mountain. Everything else (lobby,
	-- camp, rigs, HUD) runs unchanged, so this isolates whether the mountain
	-- itself is the slow part. Flip the flag back to false to restore it.
	if Config.SkipMountain then
		local terrain = Workspace.Terrain
		pcall(function()
			terrain:Clear()
		end)
		blocksTotal = 4
		blocksRemaining = 4
		for ix = -1, 0 do
			for iz = -1, 0 do
				blockGrid[cellKey(ix, iz, 0)] = { Ore = "Stone", Hp = 4, MaxHp = 4, Ix = ix, Iz = iz, K = 0 }
				pcall(function()
					terrain:FillBlock(CFrame.new(cellCenter(ix, iz, 0)), Vector3.new(B, B, B), Enum.Material.Slate)
				end)
			end
		end
		mountainTerrainOk = true
		ReplicatedStorage:SetAttribute("BuildProgress", 100)
		publishMountainData()
		updateMountainAttributes()
		return
	end

	local mdef = activeMountain
	local rng = Random.new(seed)
	local visRng = Random.new(seed + 9173) -- cosmetic jitter only; never touches ore rolls
	local ridgePhase = rng:NextNumber(0, math.pi * 2)

	-- One Relic per later mountain: buried a few layers under the slope, away
	-- from the central Heart column so you have to explore to find it.
	local relicKey = mdef.Relic and mdef.Relic.Key or nil
	local relicIx = -math.floor(R * 0.5)
	local relicIz = math.floor(R * 0.35)
	local relicK = math.floor(Peak * 0.22 + 0.5)

	-- Pass 1: work out how tall every column is. v14: the height is a smooth
	-- heightfield (measured in blocks, so it has a fractional part). The top
	-- logical block gets that fractional part as its terrain occupancy, which
	-- is what makes the surface flow down the mountain instead of stepping.
	local heights = {} -- [ix + R] = { [iz + R] = block count or false }
	local smoothTops = {} -- [ix + R][iz + R] = exact continuous height in blocks
	local estTotal = 0
	for ix = -R, R do
		heights[ix + R] = {}
		smoothTops[ix + R] = {}
		for iz = -R, R do
			local dx = ix / R
			local dz = iz / R
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= 1.0 then
				local ridge = 1
					+ 0.07 * math.sin(ix * 0.85 + ridgePhase) * math.cos(iz * 0.75 + 0.4)
					+ 0.035 * math.sin((ix + iz) * 0.6 + 2.1)
				local shape = math.max(0, 1 - d ^ 1.35)
				local hf = Peak * shape * ridge
				if d < 0.12 then
					hf = Peak -- flat plateau for the summit flag
				end
				hf = math.clamp(hf, 0.3, Peak)
				local h = math.clamp(math.ceil(hf), 1, Peak)
				heights[ix + R][iz + R] = h
				smoothTops[ix + R][iz + R] = hf
				estTotal += h
			else
				heights[ix + R][iz + R] = false
			end
		end
	end

	-- v14: paint the mountain into Roblox Terrain. Custom material slots
	-- (23-63) give every rock band, dirt layer and ore its own tinted material.
	-- If slots are unavailable we fall back to built-in materials; if terrain
	-- itself fails, the blocks stay as ordinary solid cubes like before.
	local terrain = Workspace.Terrain
	local voxNX = 2 * R + 1
	local voxNY = Peak
	local palette = buildMountainPalette(mdef)
	local terrainOk = pcall(function()
		terrain:Clear()
	end)
	local useSlots = false
	if terrainOk then
		useSlots = pcall(applyMountainSlots, terrain, palette)
		if not useSlots then
			terrainOk = pcall(function()
				terrain:Clear()
			end)
		end
	end
	local matArr, occArr
	if terrainOk then
		matArr = {}
		occArr = {}
		-- [x][y][z], 1-based: x = ix + R + 1, y = k + 1, z = iz + R + 1.
		for x = 1, voxNX do
			local matX, occX = {}, {}
			for y = 1, voxNY do
				local matY, occY = {}, {}
				for z = 1, voxNX do
					matY[z] = 0
					occY[z] = 0
				end
				matX[y] = matY
				occX[y] = occY
			end
			matArr[x] = matX
			occArr[x] = occX
		end
	end

	-- Pass 2: roll the blocks, spread veins, build the Parts and fill the
	-- terrain voxel arrays.
	local placed = {} -- [ix + R][iz + R][layer] = ore key
	local total = 0
	local lastPct = 0

	for ix = -R, R do
		placed[ix + R] = {}
		for iz = -R, R do
			local h = heights[ix + R][iz + R]
			if h then
				local d = math.sqrt((ix / R) ^ 2 + (iz / R) ^ 2)
				local radial = math.max(0, 1 - d)
				local columnOres = {}
				placed[ix + R][iz + R] = columnOres
				-- v14 terrain bookkeeping for this column.
				local topHeight = smoothTops[ix + R][iz + R]
				local topOcc = math.clamp(topHeight - (h - 1), 0.02, 1)
				local arrX = ix + R + 1
				local arrZ = iz + R + 1

				for k = 0, h - 1 do
					local ore
					if ix == 0 and iz == 0 and k == mdef.HeartLayer and k < h then
						ore = "Heart"
					elseif relicKey and ix == relicIx and iz == relicIz and k == relicK and k < h - 2 then
						ore = relicKey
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
					local isTop = k == h - 1
					local depth = h - 1 - k
					local elevation = k / (Peak - 1)

					-- v15: which terrain palette slot paints this voxel. With no
					-- per-block Parts left, the slot colour IS the block's look.
					-- (visRng is still rolled for lava veins, so every seed keeps
					-- the exact same terrain pattern as v14.)
					local slotIndex
					if ore == "Stone" then
						if isTop and elevation >= mdef.CapElevation and palette.cap then
							slotIndex = palette.cap
						elseif depth == 0 and mdef.LavaVeins and palette.lava and visRng:NextNumber() < 0.16 then
							slotIndex = palette.lava
						else
							local band = (k % 4) + 1
							slotIndex = (depth >= 6) and palette.stone.deep[band] or palette.stone.shallow[band]
						end
					elseif ore == "Dirt" then
						if isTop then
							slotIndex = palette.dirtTop
						else
							slotIndex = (depth >= 3) and palette.dirtDeep or palette.dirtShallow
						end
					else
						slotIndex = palette.ores[ore] or palette.stone.shallow[1]
					end
					if matArr then
						matArr[arrX][k + 1][arrZ] = slotIndex
						occArr[arrX][k + 1][arrZ] = isTop and topOcc or 1
					end

					-- Hardness climbs the higher up the mountain or the deeper inside
					-- the column you go; low foot-surface Stone is the baseline 4 HP.
					local maxHp = Shared.blockHardness(ore, elevation, depth, mdef.HardnessMultiplier)
					blockGrid[cellKey(ix, iz, k)] = { Ore = ore, Hp = maxHp, MaxHp = maxHp, Ix = ix, Iz = iz, K = k }
					total += 1

					-- Yield every 400 blocks so Studio never freezes during the
					-- build and the client can show real progress ("42%") instead
					-- of a stuck screen.
					if total % 400 == 0 then
						local pct = math.floor(total / math.max(1, estTotal) * 100 + 0.5)
						ReplicatedStorage:SetAttribute("BuildProgress", pct)
						if pct >= lastPct + 10 then
							lastPct = pct
							print(string.format("[Mine a Mountain] Mountain %d%% built...", pct))
						end
						task.wait()
					end
				end
			end
		end
	end

	-- v14: write the whole voxel grid to Roblox Terrain in one call.
	if terrainOk then
		local minCorner = Vector3.new(CX - 2 - R * B, 0, CZ - 2 - R * B)
		local maxCorner = Vector3.new(CX - 2 + (R + 1) * B, Peak * B, CZ - 2 + (R + 1) * B)
		local region = Region3.new(minCorner, maxCorner)
		if not useSlots then
			-- Fallback: no custom slots, so refer to voxels by built-in material.
			for x = 1, voxNX do
				for y = 1, voxNY do
					local colMat = matArr[x][y]
					for z = 1, voxNX do
						local idx = colMat[z]
						colMat[z] = if idx == 0 then Enum.Material.Air else palette.materials[idx]
					end
				end
			end
		end
		local writeOk, writeErr = pcall(function()
			if useSlots then
				terrain:WriteVoxelChannels(region, 4, { SolidMaterialIndex = matArr, SolidOccupancy = occArr })
			else
				terrain:WriteVoxelChannels(region, 4, { SolidMaterial = matArr, SolidOccupancy = occArr })
			end
		end)
		if not writeOk then
			-- Last resort: visible solid cubes rebuilt from blockGrid so the
			-- game still plays (see buildFallbackBlocks).
			terrainOk = false
			warn("[Mine a Mountain] Smooth terrain write failed - using block visuals: " .. tostring(writeErr))
			pcall(function()
				terrain:Clear()
			end)
		end
	end
	mountainTerrainOk = terrainOk
	if not terrainOk then
		buildFallbackBlocks(mountain)
	end

	blocksTotal = total
	blocksRemaining = total
	ReplicatedStorage:SetAttribute("BuildProgress", 100)
	print(string.format("[Mine a Mountain] Mountain built: %d blocks, smooth terrain=%s", total, tostring(terrainOk)))
	publishMountainData()
	updateMountainAttributes()
end

-- Forward declarations: breakBlock can finish the run, and the run state
-- machine calls back into world helpers defined later.
local endRun
local finishResults
local startRun
local beginRunning
local ejectExcavator
local resetExcavator
local ejectDrillRig
local resetDrillRig

-- Keeps a client-reported hit point near the block that actually broke (the
-- client only uses it to place hit sparks).
local function clampHitPos(center, hitPos)
	local localPos = hitPos - center
	local limit = B * 0.5 + 0.35
	localPos = Vector3.new(
		math.clamp(localPos.X, -limit, limit),
		math.clamp(localPos.Y, -limit, limit),
		math.clamp(localPos.Z, -limit, limit)
	)
	return center + localPos
end

-- v11: breaking a mountain's Mountain Heart records it and hands out that
-- mountain's permanent rewards (the next mountain unlock, progression tool,
-- passive equipment). Runs once per run, when the Heart first breaks.
local function grantHeartRewards(player, profile)
	local mdef = activeMountain
	local rec = mountainRecord(profile, mdef.Key)
	rec.Heart = true
	local rewardText = {}

	-- Unlock the next mountain in the chain once this Heart is broken (it also
	-- needs this mountain's summit, so an unlock line only shows when both are done).
	for _, key in ipairs(Shared.MountainOrder) do
		local other = Shared.Mountains[key]
		if other.UnlockAfter == mdef.Key and Shared.isMountainUnlocked(profile, key) then
			table.insert(rewardText, other.Name .. " unlocked")
		end
	end

	if mdef.UnlockTool then
		local tdef = Shared.PowerTools[mdef.UnlockTool]
		if tdef and not ownsTool(profile, mdef.UnlockTool) then
			profile["Owns" .. mdef.UnlockTool] = true
			addPowerTool(player, mdef.UnlockTool)
			table.insert(rewardText, tdef.Name .. " added to hotbar")
			announce(
				"NEW TOOL: " .. string.upper(tdef.Name) .. "!",
				string.format("%s earned the %s for breaking the %s Heart!", player.DisplayName, tdef.Name, mdef.Name),
				"tool"
			)
		end
	end

	if mdef.UnlockEquipment then
		local edef = Shared.Equipment[mdef.UnlockEquipment]
		if edef and not ownsTool(profile, mdef.UnlockEquipment) then
			profile["Owns" .. mdef.UnlockEquipment] = true
			local pct = math.floor(edef.CoinBonus * 100 + 0.5)
			table.insert(rewardText, string.format("%s equipped (+%d%% Coins forever)", edef.Name, pct))
			announce(
				"NEW EQUIPMENT: " .. string.upper(edef.Name) .. "!",
				string.format("%s earned the %s - +%d%% Coins on every future run!", player.DisplayName, edef.Name, pct),
				"tool"
			)
		end
	end

	if #rewardText > 0 then
		notify(player, table.concat(rewardText, "  |  "), "upgrade")
	end
	updateStats(player, profile)
	return rec
end

local function breakBlock(info, player, profile)
	local ix, iz, k = info.Ix, info.Iz, info.K
	local center = cellCenter(ix, iz, k)
	blockGrid[cellKey(ix, iz, k)] = nil
	-- v15: queue the voxel for the batched terrain carve at the end of the swing.
	table.insert(carveQueue, { ix, iz, k })
	if info.Part then
		info.Part:Destroy()
		info.Part = nil
	end
	blocksRemaining = math.max(0, blocksRemaining - 1)

	local oreKey = info.Ore
	local def = Shared.Blocks[oreKey]
	local mdef = activeMountain
	local baseColor = (def and def.Color) or Color3.fromRGB(140, 140, 150)
	if oreKey == "Crystal" then
		-- Crystals never enter the backpack: they fly straight to the wallet.
		-- Prospector's Eye makes every crystal found pay more crystals.
		local gained = 1 + skillLevel(profile, "ProspectorsEye") * Shared.skill("ProspectorsEye").Effect
		profile.Crystals = (profile.Crystals or 0) + gained
		FXEvent:FireAllClients({ Kind = "CrystalBurst", Position = center, Amount = gained })
	elseif def and def.Relic then
		-- v11 Relics never enter the backpack either: they pay Coins + Crystals
		-- straight to the wallet and are recorded in this mountain's Relic collection.
		local crystals = def.Crystals or 0
		local coins = def.Coins or 0
		profile.Crystals = (profile.Crystals or 0) + crystals
		profile.RunCoins += coins
		profile.RunCash += coins
		local rec = mountainRecord(profile, mdef.Key)
		local firstFind = rec.Relics[oreKey] ~= true
		rec.Relics[oreKey] = true
		addContractProgress(profile, "coins", coins)
		FXEvent:FireAllClients({ Kind = "RelicBurst", Position = center, Color = def.Accent, Name = def.Name })
		announce(
			firstFind and "RELIC DISCOVERED!" or "RELIC FOUND AGAIN!",
			string.format(
				"%s unearthed the %s on %s - +%d Coins and +%d Crystals!",
				player.DisplayName,
				def.Name,
				mdef.Name,
				coins,
				crystals
			),
			"relic"
		)
		notify(player, string.format("%s! +%d Coins, +%d Crystals.", def.Name, coins, crystals), "relic")
	else
		-- v13 random events can change what lands in the backpack.
		local add = 1
		if activeEventKey == "OreFrenzy" then
			add = 2 -- 2x ores: every broken block drops two instead of one
		end
		local free = bagCapacity(profile) - profile.BagCount
		if free > 0 then
			local n = math.min(add, free)
			profile.Bag[oreKey] = (profile.Bag[oreKey] or 0) + n
			profile.BagCount += n
		end
		if
			activeEventKey == "GoldRush"
			and oreKey ~= "Gold"
			and math.random() < 0.35
			and profile.BagCount < bagCapacity(profile)
		then
			-- Gold Rush: a bonus Gold Ore pops into the backpack.
			profile.Bag["Gold"] = (profile.Bag["Gold"] or 0) + 1
			profile.BagCount += 1
			FXEvent:FireAllClients({
				Kind = "EventDrop",
				Position = center + Vector3.new(0, 2.5, 0),
				Name = "Gold Ore",
				Color = Shared.Blocks.Gold.Accent,
			})
		end
		if activeEventKey == "CrystalShower" and math.random() < 0.08 then
			-- Crystal Shower: a bonus Crystal straight to the wallet.
			profile.Crystals = (profile.Crystals or 0) + 1
			FXEvent:FireAllClients({ Kind = "CrystalBurst", Position = center, Amount = 1 })
		end
	end
	profile.OresMined += 1
	profile.BlocksMined += 1
	profile.RunBlocks += 1
	profile.RunOres += 1

	-- Miner Pass XP + daily contract progress (silent; the client celebrates
	-- when it sees PassClaimable / QuestClaimable rise).
	profile.PassXp = (profile.PassXp or 0) + Shared.Pass.XpPerBlock
	if oreKey == "Heart" then
		profile.PassXp += Shared.Pass.XpPerHeart
	end
	addContractProgress(profile, "blocks", 1)
	if oreKey == "Gold" then
		addContractProgress(profile, "gold", 1)
	elseif oreKey == "Diamond" then
		addContractProgress(profile, "diamond", 1)
	elseif oreKey == "Heart" then
		addContractProgress(profile, "heart", 1)
	end
	syncProgressionStats(player, profile)

	FXEvent:FireAllClients({
		Kind = "Break",
		Position = center,
		Color = baseColor,
		Ore = oreKey,
		Ix = ix,
		Iz = iz,
		K = k,
		V = mountainVersion,
	})

	updateStats(player, profile)
	updateMountainAttributes()

	if oreKey == "Heart" and not heartFound then
		heartFound = true
		ReplicatedStorage:SetAttribute("HeartFound", true)
		FXEvent:FireAllClients({ Kind = "HeartBurst", Position = center })
		announce(
			"MOUNTAIN HEART FOUND!",
			string.format("%s uncovered the heart of %s - worth $%d!", player.DisplayName, mdef.Name, mdef.HeartValue),
			"heart"
		)
		grantHeartRewards(player, profile)
	end

	if blocksRemaining <= 0 then
		task.spawn(function()
			if endRun then
				endRun("cleared")
			end
		end)
	end
end

local function onMine(player, ix, iz, k, hitPos)
	if phase ~= "Running" then
		return
	end
	-- v15: the client sends the cell it is aiming at (from a terrain raycast),
	-- never a Part. The server checks the cell really holds a live block and
	-- that it is within reach of the player before trusting it.
	if
		type(ix) ~= "number"
		or type(iz) ~= "number"
		or type(k) ~= "number"
		or not (ix >= -R and ix <= R and iz >= -R and iz <= R and k >= 0 and k < Peak)
	then
		return
	end
	ix = math.floor(ix)
	iz = math.floor(iz)
	k = math.floor(k)
	local info = gridAt(ix, iz, k)
	if not info then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.InRun then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local tool = firstEquippedTool(character)
	if not tool then
		return
	end
	local kind = tool:GetAttribute("ToolKind")
	local damage, cooldown
	local toolDef = Shared.PowerTools[kind]
	if kind == "Pickaxe" then
		local grade = profile.PickGrades[profile.PickTier] or 1
		damage, cooldown = Shared.pickaxeStats(profile.PickTier, grade)
		local rhythm = skillLevel(profile, "MinersRhythm")
		local arm = skillLevel(profile, "StrongArm")
		cooldown = math.max(0.06, cooldown * (1 - rhythm * Shared.skill("MinersRhythm").Effect))
		damage = math.max(1, math.floor(damage * (1 + arm * Shared.skill("StrongArm").Effect) + 0.5))
	elseif toolDef then
		-- Every owned power tool (Excavator, Drill, Quake Hammer, Frost Laser)
		-- uses its own shared definition for damage and swing rate.
		if not ownsTool(profile, kind) then
			return
		end
		damage, cooldown = toolDef.Damage, toolDef.Cooldown
	else
		return
	end

	-- v13 random events: Deep Charge doubles damage, Swift Swing halves the
	-- swing cooldown. (The drivable rigs read the same events in updateRig.)
	if activeEventKey == "DeepCharge" then
		damage = damage * 2
	elseif activeEventKey == "SwiftSwing" then
		cooldown = cooldown * 0.5
	end

	local now = os.clock()
	local last = lastMine[player]
	if last and now - last < cooldown * 0.75 then
		return
	end

	-- The block centre can be at most half a block diagonal further than the
	-- point the client hit, so allow Reach + a little slack (never trust the
	-- client's claimed target for range).
	local targetCenter = cellCenter(info.Ix, info.Iz, info.K)
	if (root.Position - targetCenter).Magnitude > Config.Reach + 5.0 then
		return
	end

	if typeof(hitPos) ~= "Vector3" then
		hitPos = targetCenter + Vector3.new(0, 0, B * 0.5)
	end

	if profile.BagCount >= bagCapacity(profile) then
		lastMine[player] = now
		swingPickaxe(player, cooldown)
		warnThrottled(player, "Backpack full! Sell your ore at the Smelter.", "warn", 1.6)
		return
	end

	lastMine[player] = now
	swingPickaxe(player, cooldown)

	-- v14 area mining. Pickaxes break a disc of blocks on the target's layer:
	-- bigger for better tiers, smaller the higher up the mountain you are (even
	-- a Diamond Pickaxe is down to a small plus at the summit). Power tools
	-- keep their fixed square patches (Excavator and Quake Hammer 5x5).
	local offsets = nil
	if toolDef then
		local radius = toolDef.AreaRadius or 0
		if radius > 0 then
			offsets = Shared.squareAreaOffsets(radius)
		end
	else
		local radius = Shared.pickaxeAreaRadius(profile.PickTier, info.K / math.max(1, Peak - 1))
		offsets = Shared.discAreaOffsets(radius)
	end

	if offsets and #offsets > 0 then
		-- Every block in the patch, nearest to the target first. A neighbour
		-- that would break is skipped if the backpack has just filled up.
		for _, off in ipairs(offsets) do
			local binfo = gridAt(info.Ix + off.dx, info.Iz + off.dz, info.K)
			if binfo then
				local wouldBreak = (binfo.Hp - damage) <= 0
				local free = bagCapacity(profile) - profile.BagCount
				if not (wouldBreak and free <= 0) then
					binfo.Hp -= damage
					if binfo.Hp <= 0 then
						breakBlock(binfo, player, profile)
						if blocksRemaining <= 0 then
							break
						end
					else
						FXEvent:FireAllClients({
							Kind = "Hit",
							Position = cellCenter(binfo.Ix, binfo.Iz, binfo.K),
							Ore = binfo.Ore,
							Attacker = player,
							Ix = binfo.Ix,
							Iz = binfo.Iz,
							K = binfo.K,
							Hp = math.max(0, binfo.Hp),
							V = mountainVersion,
						})
					end
				end
			end
		end
		-- v15: carve every block broken by this swing in one terrain batch.
		flushCarveQueue()
		return
	end

	info.Hp -= damage
	if info.Hp <= 0 then
		breakBlock(info, player, profile)
	else
		FXEvent:FireAllClients({
			Kind = "Hit",
			Position = clampHitPos(targetCenter, hitPos),
			Ore = info.Ore,
			Attacker = player,
			Ix = info.Ix,
			Iz = info.Iz,
			K = info.K,
			Hp = math.max(0, info.Hp),
			V = mountainVersion,
		})
	end
	flushCarveQueue()
end

-- Ends the current run (timer hit zero or the mountain was cleared). Bags are
-- auto-sold so nothing is lost, the clear bonus is paid when relevant, and
-- every participant gets a RunResults payload for the results screen.
endRun = function(reason)
	if phase ~= "Running" then
		return
	end
	phase = "Results"
	resultsEndsAt = os.clock() + Config.ResultsDuration

	-- Anyone still in a rig cab hops out (and the rigs return to their bays).
	ejectExcavator()
	ejectDrillRig()
	ejectMoleTank()

	-- Any live random event ends with the run.
	clearRandomEvent()

	local diff = selectedDifficulty or Shared.Difficulties.Easy
	local mdef = activeMountain
	local percent = 0
	if blocksTotal > 0 then
		percent = math.clamp((blocksTotal - blocksRemaining) / blocksTotal, 0, 1)
	end
	local clearBonus = (reason == "cleared") and (mdef.ClearBonus or Config.ClearBonus) or 0
	local anyAutoSold = false
	local coreBonus = 0

	local snapshot = {}
	for player, profile in pairs(profiles) do
		table.insert(snapshot, { player = player, profile = profile })
	end

	for _, entry in ipairs(snapshot) do
		local player = entry.player
		local profile = entry.profile
		if profiles[player] == profile and profile.InRun then
			local autoSold = 0
			if profile.BagCount > 0 then
				local baseValue = Shared.bagValue(profile.Bag)
				if baseValue > 0 then
					autoSold = orePayout(profile, baseValue)
					profile.RunCoins += autoSold
					profile.RunCash += autoSold
					profile.Trips += 1
					anyAutoSold = true
				end
				profile.Bag = {}
				profile.BagCount = 0
			end

			-- Unspent mountain Coins are banked 1:1 as lobby Cash. Coins spent on
			-- temporary tiers or camp upgrades stay spent; the clear bonus is extra.
			local coinsBanked = profile.RunCoins
			local coinsEarned = profile.RunCash
			local coinsSpent = math.max(0, coinsEarned - coinsBanked)
			profile.Cash += coinsBanked
			if clearBonus > 0 then
				profile.Cash += clearBonus
			end
			profile.RunCoins = 0

			-- v11 Ember Core (passive equipment): +12% of the Coins banked from
			-- this run, added on top of everything else, forever.
			coreBonus = 0
			if ownsTool(profile, "EmberCore") then
				coreBonus = math.floor(coinsBanked * Shared.Equipment.EmberCore.CoinBonus + 0.5)
				profile.Cash += coreBonus
			end

			-- v11 mountain progress: best destruction %, cleared flag, and the
			-- record used to unlock the next mountain.
			local mrec = mountainRecord(profile, mdef.Key)
			local bestPct = math.min(100, math.floor(percent * 100 + 0.5))
			if bestPct > (mrec.Best or 0) then
				mrec.Best = bestPct
			end
			if reason == "cleared" then
				mrec.Cleared = true
			end

			-- Miner Pass XP and daily contract progress for finishing the run.
			local xpGained = Shared.Pass.XpPerRun
			profile.PassXp = (profile.PassXp or 0) + xpGained
			addContractProgress(profile, "runs", 1)
			if autoSold > 0 then
				addContractProgress(profile, "coins", autoSold)
				addContractProgress(profile, "sales", 1)
			end
			syncProgressionStats(player, profile)

			updateStats(player, profile)
			saveProfile(player)

			RunResultsEvent:FireClient(player, {
				Reason = reason,
				Difficulty = diff.Name,
				DifficultyKey = diff.Key,
				Multiplier = diff.Multiplier,
				Mountain = mdef.Name,
				MountainKey = mdef.Key,
				Cash = coinsBanked + clearBonus + coreBonus,
				CoreBonus = coreBonus,
				CoinsEarned = coinsEarned,
				CoinsSpent = coinsSpent,
				CoinsBanked = coinsBanked,
				Percent = percent * 100,
				BlocksMined = profile.RunBlocks,
				BlocksTotal = blocksTotal,
				CharmBonus = profile.RunCharm or 0,
				TimeBonus = runTimeBonus,
				ClearBonus = clearBonus,
				AutoSold = autoSold,
				Duration = runDuration,
				PassXp = xpGained,
				PassTier = passTier(profile),
			})
		end
	end

	if anyAutoSold then
		triggerSmelt()
	end

	resetExcavator()
	resetDrillRig()
	resetMoleTank()
	updatePhaseAttributes()
	updateLobbyBoard(true)

	if reason == "cleared" then
		announce(
			"MOUNTAIN CLEARED!",
			string.format("%s cleared! Every miner earned a $%d clear bonus in Cash.", mdef.Name, clearBonus),
			"cleared"
		)
	else
		announce(
			"TIME'S UP!",
			string.format("%s run on %s over - %.1f%% destroyed!", diff.Name, mdef.Name, percent * 100),
			"timeup"
		)
	end
end

-- Called when the results screen is done (everyone returned or the timer ran
-- out). Sends everyone to the lobby and grows a fresh mountain for the next run.
finishResults = function()
	if phase ~= "Results" then
		return
	end
	phase = "Lobby"
	selectedDifficulty = nil
	runDuration = 0
	runTimeBonus = 0
	closeAllCases()
	resetExcavator()
	resetDrillRig()
	resetMoleTank()

	local snapshot = {}
	for player, profile in pairs(profiles) do
		table.insert(snapshot, { player = player, profile = profile })
	end
	for _, entry in ipairs(snapshot) do
		local player = entry.player
		local profile = entry.profile
		if profiles[player] == profile then
			clearRunFields(profile)
			returnCampAt[player] = nil
			updateStats(player, profile)
			-- Temporary run tiers reset: swap back to the permanent Wooden grade.
			givePickaxe(player, profile, false)
			ResultsCloseEvent:FireClient(player)
			teleportToLobby(player)
		end
	end

	currentRun += 1
	heartFound = false
	generateMountain(makeSeed())
	updatePhaseAttributes()
	updateLobbyBoard(true)
	announce("LOBBY OPEN", "Roll the Mystery Case or pick a difficulty pad for the next run!", "new")
end

-- Starts a run from the lobby. The player who triggered the pad is the starter;
-- their Time Boosts are consumed and added to this run's timer.
startRun = function(player, difficultyKey)
	if phase ~= "Lobby" then
		notify(player, "Wait for the current run to finish.", "warn")
		return
	end
	local diff = Shared.Difficulties[difficultyKey]
	local starterProfile = profiles[player]
	if not diff or not starterProfile then
		return
	end

	-- v11: every run uses the lobby's selected mountain. It must be unlocked
	-- for the player starting the run; otherwise Verdant Peak is used instead.
	local chosenKey = selectedMountainKey
	local chosenDef = Shared.mountain(chosenKey) or Shared.Mountains.Verdant
	if not Shared.isMountainUnlocked(starterProfile, chosenKey) then
		chosenKey = "Verdant"
		chosenDef = Shared.Mountains.Verdant
		selectedMountainKey = "Verdant"
		notify(player, "That mountain is still locked for you - starting on Verdant Peak instead.", "warn")
	end

	local boosts = starterProfile.TimeBoosts or 0
	local skillSeconds = skillLevel(starterProfile, "TimeKeeper") * Shared.skill("TimeKeeper").Effect
	runTimeBonus = boosts * 60 + skillSeconds
	if boosts > 0 then
		starterProfile.TimeBoosts = 0
		updateStats(player, starterProfile)
		saveProfile(player)
	end

	selectedDifficulty = diff
	runDuration = diff.Seconds + runTimeBonus
	phase = "Starting"
	startEndsAt = 0 -- set after everyone is prepped and teleported (no countdown race)
	closeAllCases()

	-- Choosing a mountain in the lobby already rebuilds the valley, so this is
	-- only a safety net (and the place where the layout dimensions are set).
	if chosenKey ~= builtMountainKey then
		rebuildWorldFor(chosenKey)
	else
		applyMountainLayout(chosenKey)
		generateMountain(makeSeed())
		updateMountainAttributes()
	end
	resetExcavator() -- both rigs are always waiting in their bays at the start of a run
	resetDrillRig()
	resetMoleTank()

	local snapshot = {}
	for p, prof in pairs(profiles) do
		table.insert(snapshot, { player = p, profile = prof })
	end
	for _, entry in ipairs(snapshot) do
		local p = entry.player
		local prof = entry.profile
		if profiles[p] == prof then
			preparePlayerForRun(p, prof)
			teleportToArena(p)
		end
	end

	startEndsAt = os.clock() + Config.StartCountdown
	updatePhaseAttributes()
	ReplicatedStorage:SetAttribute("TimeLeft", Config.StartCountdown)
	updateLobbyBoard(true)

	local boostText = runTimeBonus > 0 and string.format(" (+%s time boost)", formatTime(runTimeBonus)) or ""
	announce(
		chosenDef.Name:upper() .. " - " .. diff.Name .. " RUN STARTING",
		string.format(
			"%d minutes%s on %s - %s Get ready to dig!",
			diff.Minutes,
			boostText,
			chosenDef.Name,
			chosenDef.Tagline
		),
		"start"
	)
end

beginRunning = function()
	if phase ~= "Starting" then
		return
	end
	phase = "Running"
	runEndsAt = os.clock() + runDuration
	updatePhaseAttributes()
	ReplicatedStorage:SetAttribute("TimeLeft", math.ceil(runDuration))
	updateLobbyBoard(true)

	-- v13: the first random event of the run arrives 1-2 minutes in.
	activeEventKey = nil
	activeEventEndsAt = 0
	nextEventAt = os.clock() + math.random(Shared.EventIntervalMin, Shared.EventIntervalMax)
	updateEventAttributes()

	local diff = selectedDifficulty or Shared.Difficulties.Easy
	announce(
		"RUN STARTED!",
		string.format("%s run - %s on the clock. Mine, sell, upgrade!", diff.Name, formatTime(runDuration)),
		"start"
	)
end

-- ===========================================================================
-- Random run events (v13): a short bonus burst fires every 1-2 minutes while
-- a run is going. One event at a time; the effects are read in breakBlock,
-- onMine and updateRig, so every tool and vehicle benefits. (Script globals,
-- like the other v11+ top-level state.)
-- ===========================================================================

-- Keeps the ReplicatedStorage attributes the client timer pill reads fresh.
function updateEventAttributes()
	if activeEventKey then
		local def = Shared.RandomEvents[activeEventKey]
		ReplicatedStorage:SetAttribute("EventName", def and def.Name or "")
		ReplicatedStorage:SetAttribute("EventColor", def and def.Color or nil)
		ReplicatedStorage:SetAttribute("EventLeft", math.max(0, math.ceil(activeEventEndsAt - os.clock())))
		ReplicatedStorage:SetAttribute("NextEventIn", 0)
	else
		ReplicatedStorage:SetAttribute("EventName", "")
		ReplicatedStorage:SetAttribute("EventColor", nil)
		ReplicatedStorage:SetAttribute("EventLeft", 0)
		ReplicatedStorage:SetAttribute(
			"NextEventIn",
			nextEventAt > 0 and math.max(0, math.ceil(nextEventAt - os.clock())) or 0
		)
	end
end

function startRandomEvent()
	local key = Shared.RandomEventOrder[math.random(1, #Shared.RandomEventOrder)]
	local def = Shared.RandomEvents[key]
	activeEventKey = key
	activeEventEndsAt = os.clock() + def.Duration
	announce(def.Name:upper() .. "!", def.Blurb, "event")
	updateEventAttributes()
end

function endRandomEvent()
	local def = activeEventKey and Shared.RandomEvents[activeEventKey]
	activeEventKey = nil
	activeEventEndsAt = 0
	nextEventAt = os.clock() + math.random(Shared.EventIntervalMin, Shared.EventIntervalMax)
	if def then
		announce("EVENT OVER", def.Name .. " is over - the next random event is on its way!", "info")
	end
	updateEventAttributes()
end

function clearRandomEvent()
	activeEventKey = nil
	activeEventEndsAt = 0
	nextEventAt = 0
	updateEventAttributes()
end

local function claimSummit(player, profile)
	if phase ~= "Running" or not profile.InRun then
		return
	end
	if profile.SummitRun == currentRun then
		return
	end
	local mdef = activeMountain
	local reward = mdef.SummitReward or Config.SummitReward
	local rec = mountainRecord(profile, mdef.Key)
	local firstSummit = rec.Summit ~= true
	rec.Summit = true
	profile.SummitRun = currentRun
	profile.Summits += 1
	profile.RunCoins += reward
	profile.RunCash += reward
	profile.PassXp = (profile.PassXp or 0) + Shared.Pass.XpPerSummit
	addContractProgress(profile, "summit", 1)
	syncProgressionStats(player, profile)
	updateStats(player, profile)
	saveProfile(player)

	-- If this mountain's Heart was already broken, reaching the summit for the
	-- first time completes its unlock pair and opens the next mountain.
	if firstSummit and rec.Heart then
		for _, key in ipairs(Shared.MountainOrder) do
			local other = Shared.Mountains[key]
			if other.UnlockAfter == mdef.Key and Shared.isMountainUnlocked(profile, key) then
				notify(
					player,
					string.format("%s is now unlocked! Pick it at the Mountain Stones in the lobby.", other.Name),
					"upgrade"
				)
			end
		end
	end

	local summit = summitPoint()
	FXEvent:FireAllClients({ Kind = "SummitBurst", Position = summit + Vector3.new(0, 4, 0) })
	notify(player, string.format("Summit bonus +%d Coins!", reward), "summit")
	announce(
		"SUMMIT REACHED!",
		string.format("%s climbed to the top of %s - +%d Coins!", player.DisplayName, mdef.Name, reward),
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

-- A round beam (cylinder) stretched between two points: ropes, rails, legs.
local function beamBetween(parent, a, b, thickness, color, material, extra)
	local delta = b - a
	local length = delta.Magnitude
	if length < 0.01 then
		return nil
	end
	local dir = delta.Unit
	local up = math.abs(dir.Y) > 0.99 and Vector3.new(1, 0, 0) or Vector3.new(0, 1, 0)
	local back = dir:Cross(up).Unit
	local trueUp = back:Cross(dir).Unit
	local rotation = CFrame.fromMatrix(Vector3.new(0, 0, 0), dir, trueUp, back)
	return cylinder(parent, (a + b) * 0.5, length, thickness, color, material, rotation, extra)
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

-- v13.3: the old hovering info-card billboards are gone for now - they kept a
-- fixed pixel size while the sign shrank into the distance, so they looked
-- huge and annoying the farther you walked away. This replacement is a plain
-- name-only label: no card, no description, no subtitle. It is used only on
-- the Boots Stand and the three drivable camp vehicles; every detail lives in
-- the menus instead.
local function addTitleBillboard(adornee, title, color, maxDistance, textSize, glow)
	local gui = Instance.new("BillboardGui")
	gui.Name = "TitleBillboard"
	gui.Adornee = adornee
	gui.Size = UDim2.new(0, 240, 0, 40)
	gui.AlwaysOnTop = false
	gui.MaxDistance = maxDistance or 110
	gui.LightInfluence = 0
	gui.Parent = adornee

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = textSize or 22
	label.TextColor3 = color or Color3.fromRGB(255, 190, 80)
	label.TextStrokeColor3 = Color3.fromRGB(10, 8, 16)
	label.TextStrokeTransparency = 0.15
	label.Text = title
	label.Parent = gui

	if glow then
		-- Coloured outline around the letters = the soft glow effect.
		local outline = Instance.new("UIStroke")
		outline.Color = color or Color3.fromRGB(255, 190, 80)
		outline.Thickness = 2.5
		outline.Transparency = 0.2
		outline.Parent = label
	end

	return gui
end

-- Paints text straight onto a physical part face (SurfaceGui), so the letters
-- shrink with the board as you walk away instead of hovering above it.
local function addSurfaceText(part, face, text, color, textSize)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PaintedText"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(255, 214, 140)
	label.TextStrokeColor3 = Color3.fromRGB(10, 8, 16)
	label.TextStrokeTransparency = 0.25
	label.Text = text
	label.Parent = gui
	return label
end

-- ===========================================================================
-- Lighting and valley
-- ===========================================================================

local function buildLighting()
	-- Each mountain brings its own sky: Verdant's late-afternoon warmth,
	-- Crimson's red sunset, Frostspire's pale aurora morning and Emberforge's
	-- smoky volcanic dusk. Old effects are removed first so rebuilding the
	-- world for another mountain never stacks colour grades.
	for _, name in ipairs({ "MountainAtmosphere", "MountainBloom", "MountainGrade", "MountainSunRays" }) do
		local old = Lighting:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local theme = (activeMountain or Shared.Mountains.Verdant).Lighting
	Lighting.ClockTime = theme.ClockTime
	Lighting.GeographicLatitude = theme.Latitude
	Lighting.Brightness = theme.Brightness
	Lighting.Ambient = theme.Ambient
	Lighting.OutdoorAmbient = theme.OutdoorAmbient
	Lighting.EnvironmentDiffuseScale = theme.DiffuseScale
	Lighting.EnvironmentSpecularScale = theme.SpecularScale
	Lighting.ShadowSoftness = theme.ShadowSoftness
	Lighting.ShadowColor = theme.ShadowColor
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = theme.Exposure
	Lighting.AmbientOcclusionIntensity = 1

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "MountainAtmosphere"
	atmosphere.Density = theme.AtmoDensity
	atmosphere.Offset = theme.AtmoOffset
	atmosphere.Color = theme.AtmoColor
	atmosphere.Decay = theme.AtmoDecay
	atmosphere.Glare = theme.AtmoGlare
	atmosphere.Haze = theme.AtmoHaze
	atmosphere.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "MountainBloom"
	bloom.Intensity = theme.BloomIntensity
	bloom.Size = theme.BloomSize
	bloom.Threshold = theme.BloomThreshold
	bloom.Parent = Lighting

	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "MountainGrade"
	correction.Brightness = theme.GradeBrightness
	correction.Contrast = theme.GradeContrast
	correction.Saturation = theme.GradeSaturation
	correction.TintColor = theme.GradeTint
	correction.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Name = "MountainSunRays"
	rays.Intensity = theme.RaysIntensity
	rays.Spread = theme.RaysSpread
	rays.Parent = Lighting
end

local function buildEnvironment(parent)
	local env = activeMountain.Environment
	-- One very large ground plane so the horizon is always ground, never sky.
	newPart(parent, {
		Name = "ValleyFloor",
		Size = Vector3.new(4000, 2, 4000),
		CFrame = CFrame.new(0, -1, 0),
		Color = env.FloorColor,
		Material = env.FloorMaterial,
		CastShadow = false,
	})

	-- Ground under the arena, the camp and the lobby, painted in the mountain's colours.
	cylinder(parent, Vector3.new(0, 0.04, -20), 0.1, 236, env.ArenaColor, env.ArenaMaterial, UPRIGHT, {
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	cylinder(parent, Vector3.new(0, 0.06, 88), 0.12, 74, env.CampColor, Enum.Material.Ground, UPRIGHT, {
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	cylinder(parent, Vector3.new(0, 0.06, 196), 0.12, 96, Color3.fromRGB(118, 108, 88), Enum.Material.Ground, UPRIGHT, {
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	-- A shallow stream in the no-go strip between the arena and the lobby:
	-- water on Verdant/Crimson/Frostspire (ice), molten lava on Emberforge.
	newPart(parent, {
		Name = "StreamWater",
		Size = Vector3.new(280, 0.14, 9),
		CFrame = CFrame.new(0, 0.12, 138),
		Color = env.StreamColor,
		Material = env.StreamMaterial,
		Transparency = env.StreamTransparency,
		Reflectance = 0.1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(parent, {
			Name = "StreamBank",
			Size = Vector3.new(282, 0.5, 1.7),
			CFrame = CFrame.new(0, 0.22, 138 + side * 5.3),
			Color = env.BankColor,
			Material = env.BankMaterial,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	local streamRng = Random.new(5150)
	for i = 1, 16 do
		local sx = -120 + (i - 1) * 16 + streamRng:NextNumber(-4, 4)
		local stone = makeSphere(
			parent,
			Vector3.new(sx, 0.2, 138 + streamRng:NextNumber(-2.6, 2.6)),
			1,
			variantColor(env.StreamStoneColor, streamRng, 0.08),
			Enum.Material.Rock,
			{ CanCollide = false, CanQuery = false, CanTouch = false }
		)
		stone.Size = Vector3.new(streamRng:NextNumber(1.6, 2.8), 0.7, streamRng:NextNumber(1.3, 2.2))
	end
	if env.ReedColor then
		for i = 1, 22 do
			local side = (i % 2 == 0) and 1 or -1
			cylinder(
				parent,
				Vector3.new(-125 + i * 11 + streamRng:NextNumber(-2, 2), 1.1, 138 + side * 4.5),
				2.2,
				0.14,
				env.ReedColor,
				Enum.Material.SmoothPlastic,
				UPRIGHT,
				{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
			)
		end
	end

	-- Rolling hills outside the playable walls: they turn the flat plane into a valley.
	local hillRng = Random.new(7711)
	-- Each hill sits fully outside the arena walls and lobby walls, so nothing
	-- pokes into a playable area whatever the mountain size.
	local hillSpots = {
		{ -267, 70, 140, 40 },
		{ -285, -70, 158, 50 },
		{ -270, -200, 144, 44 },
		{ 267, 75, 142, 42 },
		{ 290, -75, 160, 52 },
		{ 272, -205, 146, 46 },
		{ -125, -340, 152, 38 },
		{ 125, -345, 150, 42 },
		{ -105, 412, 150, 36 },
		{ 110, 418, 156, 40 },
	}
	for _, spot in ipairs(hillSpots) do
		local mound = makeSphere(
			parent,
			Vector3.new(spot[1], -spot[4] * 0.25, spot[2]),
			1,
			variantColor(env.HillColor, hillRng, 0.06),
			env.HillMaterial,
			{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		)
		mound.Size = Vector3.new(spot[3] * 2, spot[4] * 2, spot[3] * 2 * hillRng:NextNumber(0.8, 1.2))
	end

	-- Invisible walls keep everyone in the playable arena valley. They grow with
	-- the mountain (v11): wider for larger grids and deeper behind taller peaks.
	local wallColor = Color3.fromRGB(1, 1, 1)
	local halfW = R * B + 12
	local northZ = CZ - R * B - 30
	local southEdge = 135
	local wallLenZ = southEdge - northZ
	local wallCenterZ = (southEdge + northZ) * 0.5
	local wallWidth = halfW * 2 + 4
	local wallProps = {
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	}
	newPart(parent, {
		Name = "BoundaryWest",
		Size = Vector3.new(4, 220, wallLenZ),
		CFrame = CFrame.new(-halfW, 100, wallCenterZ),
		Color = wallProps.Color,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(parent, {
		Name = "BoundaryEast",
		Size = Vector3.new(4, 220, wallLenZ),
		CFrame = CFrame.new(halfW, 100, wallCenterZ),
		Color = wallProps.Color,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(parent, {
		Name = "BoundaryNorth",
		Size = Vector3.new(wallWidth, 220, 4),
		CFrame = CFrame.new(0, 100, northZ),
		Color = wallProps.Color,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(parent, {
		Name = "BoundarySouth",
		Size = Vector3.new(wallWidth, 220, 4),
		CFrame = CFrame.new(0, 100, 118),
		Color = wallProps.Color,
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

	-- Stone footings under the posts, a crisp gold edge and a compass rose.
	for _, corner in ipairs(corners) do
		newPart(folder, {
			Name = "SpawnPostFoot",
			Size = Vector3.new(1.1, 0.5, 1.1),
			CFrame = CFrame.new(corner.X, 0.85, corner.Z),
			Color = Color3.fromRGB(70, 72, 84),
			Material = Enum.Material.Slate,
		})
	end
	for _, bar in ipairs({
		{ Vector3.new(0, 0.77, 93 - 6.3), Vector3.new(13.2, 0.08, 0.3) },
		{ Vector3.new(0, 0.77, 93 + 6.3), Vector3.new(13.2, 0.08, 0.3) },
		{ Vector3.new(-6.3, 0.77, 93), Vector3.new(0.3, 0.08, 13.2) },
		{ Vector3.new(6.3, 0.77, 93), Vector3.new(0.3, 0.08, 13.2) },
	}) do
		newPart(folder, {
			Name = "SpawnPadEdge",
			Size = bar[2],
			CFrame = CFrame.new(bar[1]),
			Color = Color3.fromRGB(255, 196, 70),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
		})
	end
	cylinder(folder, Vector3.new(0, 0.77, 93), 0.06, 3.4, Color3.fromRGB(255, 196, 70), Enum.Material.Metal, UPRIGHT, {
		CanCollide = false,
		CastShadow = false,
	})
	cylinder(folder, Vector3.new(0, 0.79, 93), 0.06, 2.4, Color3.fromRGB(84, 90, 104), Enum.Material.Slate, UPRIGHT, {
		CanCollide = false,
		CastShadow = false,
	})
	for i = 0, 7 do
		local long = (i % 2 == 0)
		newPart(folder, {
			Name = "SpawnCompassBar",
			Size = Vector3.new(0.26, 0.06, long and 3.4 or 2.2),
			CFrame = CFrame.new(0, 0.78, 93)
				* CFrame.Angles(0, (i / 8) * math.pi * 2, 0)
				* CFrame.new(0, 0, -(long and 3.9 or 3.0)),
			Color = long and Color3.fromRGB(255, 196, 70) or Color3.fromRGB(150, 156, 172),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
		})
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
	smoke.Rate = 2 -- idle wisp; triggerSmelt() cranks this up when ore is sold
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

	smelterFx = {
		smoke = smoke,
		fireLight = fireLight,
		fire = fire,
		chimneyPos = Vector3.new(x - 1.6, 14.4, z - 1.2),
		smeltUntil = 0,
	}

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

	-- Brick furnace skin, arch, grate bars, buttresses, chimney band, flames,
	-- sparks, glitter on the ore samples and a little ore cart beside it.
	local body = folder:FindFirstChild("SmelterBody")
	if body then
		body.Material = Enum.Material.Brick
		body.Color = Color3.fromRGB(134, 98, 80)
	end
	newPart(folder, {
		Name = "SmelterArch",
		Size = Vector3.new(4.2, 0.7, 0.9),
		CFrame = CFrame.new(x, 5.2, z + 3.1),
		Color = Color3.fromRGB(58, 60, 72),
		Material = Enum.Material.Metal,
	})
	for _, gx in ipairs({ -0.9, 0, 0.9 }) do
		newPart(folder, {
			Name = "SmelterGrateBar",
			Size = Vector3.new(0.16, 3.2, 0.2),
			CFrame = CFrame.new(x + gx, 3.2, z + 3.42),
			Color = Color3.fromRGB(40, 40, 48),
			Material = Enum.Material.Metal,
			CastShadow = false,
		})
	end
	for _, side in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "SmelterButtress",
			Size = Vector3.new(1.2, 5.6, 4.6),
			CFrame = CFrame.new(x + side * 3.5, 3.3, z),
			Color = Color3.fromRGB(88, 84, 88),
			Material = Enum.Material.Slate,
		})
	end
	cylinder(
		folder,
		Vector3.new(x - 1.6, 12.2, z - 1.2),
		0.4,
		2.7,
		Color3.fromRGB(52, 54, 66),
		Enum.Material.Metal,
		UPRIGHT
	)
	local flames = Instance.new("Fire")
	flames.Name = "SmelterFlames"
	flames.Size = 3
	flames.Heat = 6
	flames.Parent = fire
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "SmelterSparks"
	sparks.Rate = 5
	sparks.Lifetime = NumberRange.new(0.5, 1.0)
	sparks.Speed = NumberRange.new(2, 4)
	sparks.SpreadAngle = Vector2.new(30, 30)
	sparks.Acceleration = Vector3.new(0, 1.5, 0)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90))
	sparks.LightEmission = 1
	sparks.Parent = fire
	for _, lump in ipairs(folder:GetChildren()) do
		if lump.Name == "Sphere" and lump:IsA("BasePart") and lump.Material == Enum.Material.Neon then
			local glitter = Instance.new("Sparkles")
			glitter.Name = "OreGlitter"
			glitter.SparkleColor = lump.Color
			glitter.Parent = lump
		end
	end
	local cartX, cartZ = x - 6.6, z - 0.8
	newPart(folder, {
		Name = "OreCartBody",
		Size = Vector3.new(2.6, 1.3, 3.6),
		CFrame = CFrame.new(cartX, 1.35, cartZ),
		Color = Color3.fromRGB(70, 74, 88),
		Material = Enum.Material.Metal,
	})
	newPart(folder, {
		Name = "OreCartRim",
		Size = Vector3.new(2.9, 0.22, 3.9),
		CFrame = CFrame.new(cartX, 2.05, cartZ),
		Color = Color3.fromRGB(48, 50, 62),
		Material = Enum.Material.Metal,
	})
	for _, wheelX in ipairs({ -1.25, 1.25 }) do
		for _, wheelZ in ipairs({ -1.1, 1.1 }) do
			cylinder(
				folder,
				Vector3.new(cartX + wheelX, 0.55, cartZ + wheelZ),
				0.3,
				1.1,
				Color3.fromRGB(36, 36, 44),
				Enum.Material.Metal
			)
		end
	end
	makeSphere(
		folder,
		Vector3.new(cartX - 0.4, 2.25, cartZ + 0.5),
		1.0,
		Color3.fromRGB(126, 132, 142),
		Enum.Material.Slate
	)
	makeSphere(
		folder,
		Vector3.new(cartX + 0.5, 2.2, cartZ - 0.6),
		0.9,
		Color3.fromRGB(255, 202, 64),
		Enum.Material.Metal
	)
	makeSphere(
		folder,
		Vector3.new(cartX + 0.2, 2.3, cartZ + 0.9),
		0.8,
		Color3.fromRGB(186, 100, 255),
		Enum.Material.Neon
	)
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

	-- Temporary regular-tier upgrades (Wooden -> Stone -> ... -> Diamond) are
	-- bought here with mountain Coins; they reset when the run ends. Permanent
	-- grades (Reinforced / Military Grade) are bought in the lobby Workshop.

	-- Hammer on the anvil, bellows, a third display pickaxe, barrel hoops,
	-- a log pile, real flames and sparks over the coals.
	newPart(folder, {
		Name = "ForgeHammerHandle",
		Size = Vector3.new(0.2, 0.2, 2.0),
		CFrame = CFrame.new(x + 0.4, 3.98, z + 0.2) * CFrame.Angles(0, math.rad(28), 0),
		Color = Color3.fromRGB(104, 74, 48),
		Material = Enum.Material.Wood,
	})
	newPart(folder, {
		Name = "ForgeHammerHead",
		Size = Vector3.new(0.9, 0.5, 0.5),
		CFrame = CFrame.new(x + 0.4, 4.0, z + 0.2) * CFrame.Angles(0, math.rad(28), 0) * CFrame.new(0, 0, -0.95),
		Color = Color3.fromRGB(60, 62, 74),
		Material = Enum.Material.Metal,
	})
	newPart(folder, {
		Name = "ForgeBellows",
		Size = Vector3.new(1.8, 0.5, 2.6),
		CFrame = CFrame.new(x - 3.3, 0.8, z + 1.5) * CFrame.Angles(0, math.rad(-24), 0),
		Color = Color3.fromRGB(120, 84, 56),
		Material = Enum.Material.WoodPlanks,
	})
	newPart(folder, {
		Name = "ForgeBellowsNozzle",
		Size = Vector3.new(0.3, 0.3, 1.2),
		CFrame = CFrame.new(x - 2.9, 0.95, z + 0.2) * CFrame.Angles(0, math.rad(-10), 0),
		Color = Color3.fromRGB(52, 54, 66),
		Material = Enum.Material.Metal,
	})
	local extraX = x + 3.9
	newPart(folder, {
		Name = "RackHandle",
		Size = Vector3.new(0.28, 3.3, 0.28),
		CFrame = CFrame.new(extraX, 3.5, z - 2.95),
		Color = Color3.fromRGB(96, 68, 44),
		Material = Enum.Material.Wood,
	})
	cylinder(folder, Vector3.new(extraX, 5.05, z - 2.9), 2.3, 0.36, Color3.fromRGB(188, 104, 255), Enum.Material.Neon)
	for _, hoopY in ipairs({ 0.7, 1.5 }) do
		cylinder(folder, Vector3.new(x + 3.3, hoopY, z + 1.5), 0.12, 1.98, darkMetal, Enum.Material.Metal, UPRIGHT)
	end
	for index, logOffset in ipairs({ { 0, 0 }, { 0.7, 0 }, { 0.35, 0.6 } }) do
		cylinder(
			folder,
			Vector3.new(x + 3.2 + logOffset[1], 0.82 + (index == 3 and 0.5 or 0), z - 1.4 + logOffset[2]),
			3.0,
			0.66,
			Color3.fromRGB(98, 68, 44),
			Enum.Material.Wood,
			CFrame.Angles(0, math.rad(90), 0)
		)
	end
	local forgeFlames = Instance.new("Fire")
	forgeFlames.Name = "ForgeFlames"
	forgeFlames.Size = 2.6
	forgeFlames.Heat = 5
	forgeFlames.Parent = coals
	local forgeSparks = Instance.new("ParticleEmitter")
	forgeSparks.Name = "ForgeSparks"
	forgeSparks.Rate = 4
	forgeSparks.Lifetime = NumberRange.new(0.5, 1.1)
	forgeSparks.Speed = NumberRange.new(2, 4.5)
	forgeSparks.SpreadAngle = Vector2.new(30, 30)
	forgeSparks.Acceleration = Vector3.new(0, 1.5, 0)
	forgeSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	forgeSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	forgeSparks.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90))
	forgeSparks.LightEmission = 1
	forgeSparks.Parent = coals
	local promptAnchor = makeAnchor(folder, Vector3.new(x, 3.2, z + 3.9), "ForgePromptAnchor")
	return makePrompt(promptAnchor, "Pickaxe Forge", "Upgrade Tier (Coins)", 12)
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

	-- Roof stripes, a back wall, guy ropes, a hanging lantern, a bedroll and a pennant.
	local stripeColor = Color3.fromRGB(236, 222, 196)
	for _, stripeZ in ipairs({ -3.3, 0, 3.3 }) do
		for _, side in ipairs({ -1, 1 }) do
			newPart(folder, {
				Name = "TentStripe",
				Size = Vector3.new(8.6, 0.12, 1.1),
				CFrame = CFrame.new(x + side * 2.61, 4.35, z + stripeZ) * CFrame.Angles(0, 0, -side * angle),
				Color = stripeColor,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
	end
	newPart(folder, {
		Name = "TentBackWall",
		Size = Vector3.new(6.4, 4.2, 0.2),
		CFrame = CFrame.new(x, 2.5, z - 5.0),
		Color = Color3.fromRGB(170, 74, 50),
		Material = Enum.Material.Fabric,
	})
	local ropeColor = Color3.fromRGB(196, 178, 140)
	for _, ropeX in ipairs({ -1, 1 }) do
		for _, ropeZ in ipairs({ -1, 1 }) do
			beamBetween(
				folder,
				Vector3.new(x + ropeX * 4.7, 4.7, z + ropeZ * 5.0),
				Vector3.new(x + ropeX * 7.0, 0.3, z + ropeZ * 6.6),
				0.1,
				ropeColor,
				Enum.Material.SmoothPlastic,
				{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
			)
		end
	end
	local tentLantern = newPart(folder, {
		Name = "TentLantern",
		Size = Vector3.new(0.6, 0.7, 0.6),
		CFrame = CFrame.new(x, 6.5, z + 4.6),
		Color = Color3.fromRGB(255, 206, 120),
		Material = Enum.Material.Neon,
		CastShadow = false,
		CanCollide = false,
	})
	local tentLight = Instance.new("PointLight")
	tentLight.Color = Color3.fromRGB(255, 190, 110)
	tentLight.Range = 16
	tentLight.Brightness = 1.4
	tentLight.Shadows = false
	tentLight.Parent = tentLantern
	cylinder(
		folder,
		Vector3.new(x + 2.6, 0.85, z - 2.6),
		2.6,
		0.9,
		Color3.fromRGB(70, 110, 120),
		Enum.Material.Fabric,
		CFrame.Angles(0, math.rad(90), 0)
	)
	cylinder(folder, Vector3.new(x, 8.9, z), 2.0, 0.14, Color3.fromRGB(96, 68, 46), Enum.Material.Wood, UPRIGHT)
	newPart(folder, {
		Name = "TentPennant",
		Size = Vector3.new(0.08, 0.8, 1.5),
		CFrame = CFrame.new(x, 9.5, z + 0.8),
		Color = Color3.fromRGB(98, 228, 222),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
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

	-- Awning scallops, a hanging lantern, a back shelf with boxes and side clutter.
	local scallopColors = { Color3.fromRGB(226, 112, 66), Color3.fromRGB(242, 228, 198) }
	for i = 0, 8 do
		newPart(folder, {
			Name = "BootsAwningScallop",
			Size = Vector3.new(0.78, 0.5, 0.12),
			CFrame = CFrame.new(x - 3.5 + i * 0.875, 6.34, z + 3.3),
			Color = scallopColors[(i % 2) + 1],
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
	end
	local bootsLantern = newPart(folder, {
		Name = "BootsLantern",
		Size = Vector3.new(0.55, 0.65, 0.55),
		CFrame = CFrame.new(x - 2.4, 5.4, z + 2.2),
		Color = Color3.fromRGB(255, 206, 120),
		Material = Enum.Material.Neon,
		CastShadow = false,
		CanCollide = false,
	})
	local bootsLight = Instance.new("PointLight")
	bootsLight.Color = Color3.fromRGB(255, 190, 110)
	bootsLight.Range = 14
	bootsLight.Brightness = 1.2
	bootsLight.Shadows = false
	bootsLight.Parent = bootsLantern
	newPart(folder, {
		Name = "BootsShelf",
		Size = Vector3.new(5.6, 0.2, 1.2),
		CFrame = CFrame.new(x, 3.4, z - 1.5),
		Color = Color3.fromRGB(138, 102, 68),
		Material = Enum.Material.WoodPlanks,
	})
	for index, boxColor in ipairs({
		Color3.fromRGB(196, 150, 96),
		Color3.fromRGB(120, 150, 170),
		Color3.fromRGB(170, 110, 100),
	}) do
		newPart(folder, {
			Name = "BootsShelfBox",
			Size = Vector3.new(1.2, 0.7, 0.9),
			CFrame = CFrame.new(x - 1.8 + (index - 1) * 1.8, 3.85, z - 1.5)
				* CFrame.Angles(0, math.rad(-8 + index * 7), 0),
			Color = boxColor,
			Material = Enum.Material.Cardboard,
		})
	end
	newPart(folder, {
		Name = "BootsCrate",
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = CFrame.new(x - 4.0, 1.2, z + 1.0) * CFrame.Angles(0, math.rad(-16), 0),
		Color = Color3.fromRGB(118, 88, 58),
		Material = Enum.Material.WoodPlanks,
	})
	cylinder(
		folder,
		Vector3.new(x + 4.0, 1.2, z - 0.8),
		1.6,
		1.4,
		Color3.fromRGB(96, 68, 46),
		Enum.Material.Wood,
		UPRIGHT
	)
	-- Boots Stand: just its name glowing in green on top - no card, no description.
	local signAnchor = makeAnchor(folder, Vector3.new(x, 9.5, z), "BootsSignAnchor")
	addTitleBillboard(signAnchor, "Boots Stand", accent, 110, 24, true)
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

	-- Ash bed, real flames and a cooking tripod with a hanging pot.
	cylinder(folder, Vector3.new(fx, 0.08, fz), 0.12, 5.4, Color3.fromRGB(46, 42, 40), Enum.Material.Slate, UPRIGHT, {
		CanCollide = false,
		CastShadow = false,
	})
	local campFlames = Instance.new("Fire")
	campFlames.Name = "CampfireFlames"
	campFlames.Size = 3.4
	campFlames.Heat = 8
	campFlames.Parent = flame
	local campCore = Instance.new("Fire")
	campCore.Name = "CampfireCore"
	campCore.Size = 1.8
	campCore.Heat = 6
	campCore.Color = Color3.fromRGB(255, 214, 96)
	campCore.SecondaryColor = Color3.fromRGB(255, 120, 30)
	campCore.Parent = flameCore
	local apex = Vector3.new(fx, 4.7, fz)
	for i = 0, 2 do
		local legAngle = (i / 3) * math.pi * 2 + 0.4
		beamBetween(
			folder,
			Vector3.new(fx + math.cos(legAngle) * 2.7, 0.1, fz + math.sin(legAngle) * 2.7),
			apex,
			0.16,
			Color3.fromRGB(60, 44, 34),
			Enum.Material.Wood
		)
	end
	beamBetween(
		folder,
		apex,
		Vector3.new(fx, 2.75, fz),
		0.07,
		Color3.fromRGB(40, 40, 46),
		Enum.Material.Metal,
		{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	)
	cylinder(folder, Vector3.new(fx, 2.4, fz), 0.8, 1.3, Color3.fromRGB(52, 54, 62), Enum.Material.Metal, UPRIGHT)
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
	local trailBoard = newPart(folder, {
		Name = "TrailSignBoard",
		Size = Vector3.new(0.35, 2.3, 4.6),
		CFrame = CFrame.new(signX, 4.2, signZ),
		Color = Color3.fromRGB(128, 96, 64),
		Material = Enum.Material.WoodPlanks,
	})
	-- Text is painted on the wooden board itself, so nothing hovers above it.
	for _, face in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right }) do
		addSurfaceText(trailBoard, face, "THE MOUNTAIN", Color3.fromRGB(255, 214, 140))
	end

	-- Split-rail fences either side of the trail, kerb stones and grass tufts.
	local trailRng = Random.new(31337)
	local fenceWood = Color3.fromRGB(112, 80, 54)
	for _, fenceX in ipairs({ -20, 20 }) do
		for i = 0, 3 do
			local postZ = 68 - i * 6
			newPart(folder, {
				Name = "TrailFencePost",
				Size = Vector3.new(0.38, 2.1, 0.38),
				CFrame = CFrame.new(fenceX, 1.05, postZ),
				Color = fenceWood,
				Material = Enum.Material.Wood,
			})
			if i < 3 then
				for _, railY in ipairs({ 1.6, 0.9 }) do
					beamBetween(
						folder,
						Vector3.new(fenceX, railY, postZ),
						Vector3.new(fenceX, railY, postZ - 6),
						0.2,
						fenceWood:Lerp(Color3.new(0, 0, 0), 0.08),
						Enum.Material.Wood
					)
				end
			end
		end
	end
	for i = 1, 12 do
		local side = (i % 2 == 0) and 1 or -1
		local kerb = makeSphere(
			folder,
			Vector3.new(side * 4.1, 0.18, 84 - i * 2.4),
			1,
			variantColor(Color3.fromRGB(132, 128, 120), trailRng, 0.08),
			Enum.Material.Rock,
			{ CanCollide = false, CanQuery = false, CanTouch = false }
		)
		kerb.Size = Vector3.new(trailRng:NextNumber(0.8, 1.3), 0.5, trailRng:NextNumber(0.7, 1.1))
	end
	for i = 1, 14 do
		local tuftX = (i % 2 == 0) and 1 or -1
		cylinder(
			folder,
			Vector3.new(tuftX * trailRng:NextNumber(6.6, 8.6), 0.45, trailRng:NextNumber(58, 84)),
			0.9,
			0.5,
			Color3.fromRGB(70, 132, 72),
			Enum.Material.SmoothPlastic,
			UPRIGHT,
			{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		)
	end
end

local function buildTree(parent, x, z, scale, rng)
	local trunkColor = Color3.fromRGB(98, 68, 44)
	cylinder(parent, Vector3.new(x, 0.55 * scale, z), 1.1 * scale, 1.9 * scale, trunkColor, Enum.Material.Wood, UPRIGHT)
	cylinder(parent, Vector3.new(x, 3.3 * scale, z), 5.6 * scale, 1.15 * scale, trunkColor, Enum.Material.Wood, UPRIGHT)
	local greens = {
		Color3.fromRGB(34, 92, 58),
		Color3.fromRGB(40, 104, 64),
		Color3.fromRGB(48, 118, 72),
		Color3.fromRGB(58, 132, 82),
	}
	local tierData = {
		{ y = 6.3, h = 2.7, d = 9.4 },
		{ y = 8.3, h = 2.5, d = 7.2 },
		{ y = 10.1, h = 2.3, d = 5.0 },
		{ y = 11.8, h = 2.1, d = 2.8 },
	}
	for index, tier in ipairs(tierData) do
		local color = variantColor(greens[index], rng, 0.05)
		local lean = Vector3.new(rng:NextNumber(-0.22, 0.22), 0, rng:NextNumber(-0.22, 0.22)) * scale
		cylinder(
			parent,
			Vector3.new(x, tier.y * scale, z) + lean,
			tier.h * scale,
			tier.d * scale,
			color,
			Enum.Material.SmoothPlastic,
			UPRIGHT
		)
	end
end

local function buildFarPeak(parent, x, z, baseDiameter, height, rng)
	-- A tall stepped cone: many thin tiers with a little jitter read as a rocky
	-- peak with a snow cap, far better than the old five-chunk wedding cake.
	local baseColor = Color3.fromRGB(92, 108, 138)
	local highColor = Color3.fromRGB(132, 146, 170)
	local snowColor = Color3.fromRGB(236, 242, 250)
	local tiers = 11
	local tierH = height / tiers
	local jitter = baseDiameter * 0.028
	for i = 0, tiers - 1 do
		local t = i / tiers
		local diameter = baseDiameter * ((1 - t) ^ 1.3) + 5
		local snow = t >= 0.7
		local color = snow and variantColor(snowColor, rng, 0.02)
			or variantColor(baseColor:Lerp(highColor, t), rng, 0.05)
		cylinder(
			parent,
			Vector3.new(x + rng:NextNumber(-jitter, jitter), tierH * (i + 0.5), z + rng:NextNumber(-jitter, jitter)),
			tierH * 1.04,
			diameter,
			color,
			snow and Enum.Material.Snow or Enum.Material.Rock,
			UPRIGHT,
			{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		)
	end
end

local function buildCloud(parent, x, y, z, scale)
	local color = Color3.fromRGB(250, 251, 255)
	local puffs = {
		{ dx = 0, dy = 0, dz = 0, sx = 28, sy = 10, sz = 19 },
		{ dx = -16, dy = -1.5, dz = 2, sx = 19, sy = 8, sz = 16 },
		{ dx = 17, dy = -2, dz = -2, sx = 21, sy = 8, sz = 17 },
		{ dx = -6, dy = 4.5, dz = -3, sx = 15, sy = 8, sz = 13 },
		{ dx = 9, dy = 3.5, dz = 3, sx = 13, sy = 7, sz = 12 },
	}
	for _, puff in ipairs(puffs) do
		local part = makeSphere(
			parent,
			Vector3.new(x + puff.dx * scale, y + puff.dy * scale, z + puff.dz * scale),
			1,
			color,
			Enum.Material.SmoothPlastic,
			{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 0.1 }
		)
		part.Size = Vector3.new(puff.sx * scale, puff.sy * scale, puff.sz * scale)
	end
end

local function buildScenery(parent)
	local rng = Random.new(90210)

	-- Stylised pine trees around the valley and camp edges.
	local treeSpots = {
		{ -37, 86 },
		{ 77, 82 }, -- moved out of the Excavator + Giant Drill bays (40/60, 88)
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

	-- Bushes: a main mound plus one or two smaller lumps.
	local bushSpots = {
		{ -28, 81, 2.8 },
		{ 30, 83, 3.0 },
		{ -17, 102, 2.4 },
		{ 16, 104, 2.6 },
		{ -45, 79, 3.2 },
		{ 48, 106, 3.0 }, -- moved out of the Excavator bay (40, 88)
		{ 9, 65, 2.4 },
		{ -9.5, 61, 2.2 },
		{ 29, 109, 2.8 },
		{ -30, 110, 3.0 },
		{ 74, 96, 3.2 }, -- moved out of the Giant Drill bay (60, 88)
		{ -63, 81, 3.0 },
	}
	for index, spot in ipairs(bushSpots) do
		local shade = variantColor(Color3.fromRGB(58, 118, 68), rng, 0.07)
		local size = spot[3]
		makeSphere(parent, Vector3.new(spot[1], size * 0.34, spot[2]), size, shade, Enum.Material.Grass)
		makeSphere(
			parent,
			Vector3.new(spot[1] + size * 0.5, size * 0.24, spot[2] + size * 0.22),
			size * 0.66,
			shade:Lerp(Color3.new(1, 1, 1), 0.06),
			Enum.Material.Grass
		)
		if index % 2 == 0 then
			makeSphere(
				parent,
				Vector3.new(spot[1] - size * 0.46, size * 0.22, spot[2] - size * 0.2),
				size * 0.58,
				shade:Lerp(Color3.new(0, 0, 0), 0.08),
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
		{ 30, 100, 2.2 }, -- moved out of the Excavator bay (40, 88)
		{ -41, 93, 2.4 },
		{ 53, 63, 2.8 },
		{ -55, 66, 2.4 },
		{ 8, 108, 1.6 },
		{ -10, 108, 1.8 },
	}
	for _, spot in ipairs(rockSpots) do
		local base = variantColor(Color3.fromRGB(126, 128, 138), rng, 0.06)
		local size = spot[3]
		local rock = makeSphere(
			parent,
			Vector3.new(spot[1], size * 0.3, spot[2]),
			size,
			base,
			Enum.Material.Rock,
			{ CanCollide = false, CanQuery = false, CanTouch = false }
		)
		rock.Size = Vector3.new(size * 1.15, size * 0.8, size)
		local pebble = makeSphere(
			parent,
			Vector3.new(spot[1] + size * 0.62, size * 0.18, spot[2] + size * 0.3),
			size * 0.6,
			base:Lerp(Color3.new(0, 0, 0), 0.1),
			Enum.Material.Rock,
			{ CanCollide = false, CanQuery = false, CanTouch = false }
		)
		pebble.Size = Vector3.new(size * 0.7, size * 0.5, size * 0.6)
	end

	-- Wild flowers scattered through the grass around the camp.
	local flowerColors = {
		Color3.fromRGB(255, 214, 92),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(255, 150, 190),
		Color3.fromRGB(150, 200, 255),
	}
	for i = 1, 36 do
		local fx = rng:NextNumber(-78, 78)
		local fz = rng:NextNumber(58, 114)
		if (math.abs(fx) > 9 or fz > 102) and math.abs(fx) > 5.5 then
			makeSphere(
				parent,
				Vector3.new(fx, 0.35, fz),
				0.5,
				flowerColors[i % #flowerColors + 1],
				Enum.Material.SmoothPlastic,
				{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
			)
		end
	end

	-- Distant mountain range for a dramatic horizon.
	local farFolder = Instance.new("Folder")
	farFolder.Name = "FarRange"
	farFolder.Parent = parent
	local farPeaks = {
		{ -230, -250, 170, 250 },
		{ 190, -300, 190, 215 },
		{ -70, -340, 160, 300 },
		{ 300, -170, 150, 185 },
		{ -320, -130, 175, 200 },
		{ 90, -390, 140, 230 },
		{ -420, -40, 160, 170 },
		{ 420, -30, 165, 175 },
		{ 0, -470, 220, 260 },
	}
	for _, peak in ipairs(farPeaks) do
		buildFarPeak(farFolder, peak[1], peak[2], peak[3], peak[4], rng)
	end

	-- Chunky low-poly clouds, kept high so they never hide the mountain face.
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
		{ -220, 190, -60, 1.4 },
		{ 230, 175, -70, 1.25 },
		{ 10, 236, -70, 0.9 },
	}
	for _, cloud in ipairs(clouds) do
		buildCloud(cloudFolder, cloud[1], cloud[2], cloud[3], cloud[4])
	end
end

-- v13.4: a physical "How to play" kiosk in the lobby. The board is painted with
-- its title (no hovering card) and its prompt lets E open the how-to-play card.
-- Kept as its own function so its locals do not eat into buildLobby's budget.
function buildHowToPlayKiosk(folder, kx, kz, gold)
	local boardColor = Color3.fromRGB(30, 28, 44)
	newPart(folder, {
		Name = "HelpKioskFoot",
		Size = Vector3.new(1.8, 0.5, 1.8),
		CFrame = CFrame.new(kx, 1.28, kz),
		Color = Color3.fromRGB(70, 72, 84),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "HelpKioskPost",
		Size = Vector3.new(0.6, 4.6, 0.6),
		CFrame = CFrame.new(kx, 3.3, kz),
		Color = Color3.fromRGB(92, 64, 42),
		Material = Enum.Material.Wood,
	})
	-- Sign board facing +Z (toward the spawn pad and the main plaza).
	local board = newPart(folder, {
		Name = "HowToPlayBoard",
		Size = Vector3.new(4.8, 2.3, 0.4),
		CFrame = CFrame.new(kx, 5.8, kz),
		Color = boardColor,
		Material = Enum.Material.Slate,
	})
	for _, trimY in ipairs({ 6.95, 4.65 }) do
		newPart(folder, {
			Name = "HelpKioskTrim",
			Size = Vector3.new(5.0, 0.18, 0.5),
			CFrame = CFrame.new(kx, trimY, kz),
			Color = gold,
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "HowToPlayGui"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 45
	gui.LightInfluence = 0
	gui.Parent = board
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.new(0.06, 0, 0.08, 0)
	title.Size = UDim2.new(0.88, 0, 0.54, 0)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = gold
	title.TextStrokeColor3 = Color3.fromRGB(10, 8, 16)
	title.TextStrokeTransparency = 0.2
	title.Text = "How to play"
	title.Parent = gui
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.BackgroundTransparency = 1
	hint.Position = UDim2.new(0.06, 0, 0.66, 0)
	hint.Size = UDim2.new(0.88, 0, 0.25, 0)
	hint.Font = Enum.Font.GothamBold
	hint.TextScaled = true
	hint.TextColor3 = Color3.fromRGB(240, 242, 250)
	hint.TextStrokeColor3 = Color3.fromRGB(10, 8, 16)
	hint.TextStrokeTransparency = 0.25
	hint.Text = "Press E"
	hint.Parent = gui
	-- Glowing round push-button on the post, just under the board.
	cylinder(
		folder,
		Vector3.new(kx, 4.15, kz + 0.36),
		0.36,
		0.9,
		gold,
		Enum.Material.Neon,
		CFrame.Angles(0, math.rad(90), 0),
		{ Name = "HowToPlayButton", CastShadow = false }
	)
	local anchor = makeAnchor(folder, Vector3.new(kx, 5.0, kz + 0.7), "HowToPlayPromptAnchor")
	lobbyHelpPrompt = makePrompt(anchor, "How to play", "Show Help", 12)
	return board
end

local function buildLobby(folder)
	local lobby = Shared.Lobby
	local cx, cz = lobby.Center.X, lobby.Center.Z
	local rng = Random.new(4242)
	local gold = Color3.fromRGB(255, 196, 70)
	local purple = Color3.fromRGB(186, 100, 255)

	-- Round stone plaza with a gold rim.
	cylinder(folder, Vector3.new(cx, 0.5, cz), 1.0, 60, Color3.fromRGB(88, 94, 112), Enum.Material.Slate, UPRIGHT)
	cylinder(folder, Vector3.new(cx, 1.01, cz), 0.04, 58, gold, Enum.Material.Metal, UPRIGHT, { CanCollide = false })
	cylinder(
		folder,
		Vector3.new(cx, 1.03, cz),
		0.04,
		55,
		Color3.fromRGB(104, 110, 128),
		Enum.Material.Slate,
		UPRIGHT,
		{ CanCollide = false }
	)

	local caseX, caseZ = lobby.Case.X, lobby.Case.Z

	-- Glowing case circle: step inside to open the Mystery Case UI.
	cylinder(folder, Vector3.new(caseX, 1.07, caseZ), 0.04, 14, purple, Enum.Material.Neon, UPRIGHT, {
		CanCollide = false,
		CastShadow = false,
	})
	cylinder(
		folder,
		Vector3.new(caseX, 1.09, caseZ),
		0.04,
		12.4,
		Color3.fromRGB(34, 30, 50),
		Enum.Material.Slate,
		UPRIGHT,
		{
			CanCollide = false,
		}
	)
	for i = 0, 3 do
		local angle = i * math.pi * 0.5 + math.pi * 0.25
		cylinder(
			folder,
			Vector3.new(caseX + math.cos(angle) * 6.9, 1.55, caseZ + math.sin(angle) * 6.9),
			0.9,
			0.32,
			purple,
			Enum.Material.Neon,
			UPRIGHT,
			{ CastShadow = false }
		)
	end

	-- The Mystery Case itself: dark metal base, gold lid, glowing lock and interior.
	newPart(folder, {
		Name = "CaseBase",
		Size = Vector3.new(3.4, 2.0, 2.4),
		CFrame = CFrame.new(caseX, 2.15, caseZ),
		Color = Color3.fromRGB(48, 50, 64),
		Material = Enum.Material.Metal,
	})
	caseLidClosed = CFrame.new(caseX, 3.5, caseZ)
	caseLidOpen = CFrame.new(caseX, 3.15, caseZ - 1.25) * CFrame.Angles(math.rad(-70), 0, 0) * CFrame.new(0, 0.35, 1.25)
	caseLid = newPart(folder, {
		Name = "CaseLid",
		Size = Vector3.new(3.5, 0.7, 2.5),
		CFrame = caseLidClosed,
		Color = gold,
		Material = Enum.Material.Metal,
	})
	caseLidIsOpen = false

	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			newPart(folder, {
				Name = "CaseTrim",
				Size = Vector3.new(0.28, 2.05, 0.28),
				CFrame = CFrame.new(caseX + sx * 1.62, 2.15, caseZ + sz * 1.12),
				Color = gold,
				Material = Enum.Material.Metal,
			})
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "CaseHandle",
			Size = Vector3.new(0.25, 0.5, 1.0),
			CFrame = CFrame.new(caseX + sx * 1.82, 2.3, caseZ),
			Color = Color3.fromRGB(38, 40, 52),
			Material = Enum.Material.Metal,
		})
	end
	newPart(folder, {
		Name = "CaseLock",
		Size = Vector3.new(0.9, 0.9, 0.22),
		CFrame = CFrame.new(caseX, 2.55, caseZ + 1.25),
		Color = Color3.fromRGB(110, 225, 255),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	newPart(folder, {
		Name = "CaseLockCore",
		Size = Vector3.new(0.34, 0.34, 0.26),
		CFrame = CFrame.new(caseX, 2.55, caseZ + 1.26),
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	local glow = newPart(folder, {
		Name = "CaseGlow",
		Size = Vector3.new(2.8, 0.2, 1.8),
		CFrame = CFrame.new(caseX, 3.18, caseZ),
		Color = Color3.fromRGB(255, 224, 130),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	local glowLight = Instance.new("PointLight")
	glowLight.Color = Color3.fromRGB(255, 210, 110)
	glowLight.Range = 14
	glowLight.Brightness = 2.5
	glowLight.Shadows = false
	glowLight.Parent = glow

	-- Pickaxe Workshop: a permanent-grade workbench using lobby Cash, mirrored
	-- on the left side of the lobby so it is off the spawn-to-pads path too.
	local wx, wz = lobby.Workshop.X, lobby.Workshop.Z
	local anvilMetal = Color3.fromRGB(74, 76, 90)
	cylinder(folder, Vector3.new(wx, 1.07, wz), 0.04, 8.4, gold, Enum.Material.Neon, UPRIGHT, {
		CanCollide = false,
		CastShadow = false,
	})
	cylinder(folder, Vector3.new(wx, 1.09, wz), 0.04, 7.6, Color3.fromRGB(34, 30, 44), Enum.Material.Slate, UPRIGHT, {
		CanCollide = false,
	})
	newPart(folder, {
		Name = "WorkshopAnvilFoot",
		Size = Vector3.new(2.2, 0.9, 1.6),
		CFrame = CFrame.new(wx, 1.6, wz),
		Color = anvilMetal,
		Material = Enum.Material.Metal,
	})
	newPart(folder, {
		Name = "WorkshopAnvilWaist",
		Size = Vector3.new(1.0, 1.1, 1.0),
		CFrame = CFrame.new(wx, 2.6, wz),
		Color = anvilMetal,
		Material = Enum.Material.Metal,
	})
	local anvilTop = newPart(folder, {
		Name = "WorkshopAnvilTop",
		Size = Vector3.new(3.4, 0.8, 1.7),
		CFrame = CFrame.new(wx, 3.55, wz),
		Color = Color3.fromRGB(84, 86, 100),
		Material = Enum.Material.Metal,
	})
	cylinder(folder, Vector3.new(wx - 2.05, 3.55, wz), 1.2, 0.7, Color3.fromRGB(84, 86, 100), Enum.Material.Metal)
	local anvilLight = Instance.new("PointLight")
	anvilLight.Color = Color3.fromRGB(255, 176, 84)
	anvilLight.Range = 12
	anvilLight.Brightness = 1.6
	anvilLight.Shadows = false
	anvilLight.Parent = anvilTop

	-- Display rack with two pickaxes on the back edge of the workshop disc.
	newPart(folder, {
		Name = "WorkshopRack",
		Size = Vector3.new(3.6, 2.8, 0.3),
		CFrame = CFrame.new(wx, 4.4, wz - 2.0),
		Color = Color3.fromRGB(112, 82, 56),
		Material = Enum.Material.WoodPlanks,
	})
	for index, headColor in ipairs({ Color3.fromRGB(196, 202, 214), Color3.fromRGB(255, 200, 62) }) do
		local rx = wx - 0.9 + (index - 1) * 1.8
		newPart(folder, {
			Name = "WorkshopRackHandle",
			Size = Vector3.new(0.22, 2.5, 0.22),
			CFrame = CFrame.new(rx, 4.4, wz - 1.78),
			Color = Color3.fromRGB(96, 68, 44),
			Material = Enum.Material.Wood,
		})
		cylinder(folder, Vector3.new(rx, 5.5, wz - 1.74), 1.8, 0.3, headColor, Enum.Material.Metal)
	end

	local workshopPromptAnchor = makeAnchor(folder, Vector3.new(wx, 3.2, wz + 2.3), "WorkshopPromptAnchor")
	lobbyWorkshopPrompt = makePrompt(workshopPromptAnchor, "Pickaxe Workshop", "Open Pickaxe Menu", 9)

	-- Three difficulty pads: Easy 30:00, Medium 20:00, Hard 15:00.
	for _, key in ipairs(Shared.DifficultyOrder) do
		local diff = Shared.Difficulties[key]
		local pad = lobby.Pads[key]
		cylinder(folder, Vector3.new(pad.X, 1.07, pad.Z), 0.04, 6.6, diff.Color, Enum.Material.Neon, UPRIGHT, {
			CanCollide = false,
			CastShadow = false,
		})
		cylinder(
			folder,
			Vector3.new(pad.X, 1.09, pad.Z),
			0.04,
			5.6,
			Color3.fromRGB(30, 28, 44),
			Enum.Material.Slate,
			UPRIGHT,
			{
				CanCollide = false,
			}
		)
		local promptAnchor = makeAnchor(folder, Vector3.new(pad.X, 3.2, pad.Z), diff.Name .. "PadPromptAnchor")
		difficultyPrompts[key] = makePrompt(promptAnchor, key .. " Run (" .. diff.Minutes .. ":00)", "Start Run", 9)
	end

	-- Big lobby board with a live status line.
	local boardZ = 164
	for _, side in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "LobbyBoardPost",
			Size = Vector3.new(0.6, 7.2, 0.6),
			CFrame = CFrame.new(cx + side * 7.4, 4.6, boardZ),
			Color = Color3.fromRGB(92, 64, 42),
			Material = Enum.Material.Wood,
		})
	end
	local lobbyBoard = newPart(folder, {
		Name = "LobbyBoard",
		Size = Vector3.new(15.4, 5.2, 0.5),
		CFrame = CFrame.new(cx, 7.4, boardZ),
		Color = Color3.fromRGB(30, 28, 44),
		Material = Enum.Material.Slate,
	})
	for _, trimY in ipairs({ 10.0, 4.8 }) do
		newPart(folder, {
			Name = "LobbyBoardTrim",
			Size = Vector3.new(15.8, 0.25, 0.6),
			CFrame = CFrame.new(cx, trimY, boardZ),
			Color = gold,
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
	-- The board's title and live status are painted straight onto its front
	-- face (facing +Z, toward the spawn pad), so they shrink with the board as
	-- you walk away instead of hovering above the sign as an oversized card.
	local boardGui = Instance.new("SurfaceGui")
	boardGui.Name = "LobbyBoardGui"
	boardGui.Face = Enum.NormalId.Back
	boardGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	boardGui.PixelsPerStud = 40
	boardGui.LightInfluence = 0
	boardGui.Parent = lobbyBoard
	local boardTitle = Instance.new("TextLabel")
	boardTitle.Name = "BoardTitle"
	boardTitle.BackgroundTransparency = 1
	boardTitle.Position = UDim2.new(0, 0, 0.04, 0)
	boardTitle.Size = UDim2.new(1, 0, 0.42, 0)
	boardTitle.Font = Enum.Font.GothamBlack
	boardTitle.TextScaled = true
	boardTitle.TextColor3 = gold
	boardTitle.TextStrokeColor3 = Color3.fromRGB(10, 8, 16)
	boardTitle.TextStrokeTransparency = 0.2
	boardTitle.Text = "MINE A MOUNTAIN"
	boardTitle.Parent = boardGui
	local boardStatus = Instance.new("TextLabel")
	boardStatus.Name = "BoardStatus"
	boardStatus.BackgroundTransparency = 1
	boardStatus.Position = UDim2.new(0.03, 0, 0.5, 0)
	boardStatus.Size = UDim2.new(0.94, 0, 0.42, 0)
	boardStatus.Font = Enum.Font.GothamBold
	boardStatus.TextScaled = true
	boardStatus.TextWrapped = true
	boardStatus.TextColor3 = Color3.fromRGB(240, 242, 250)
	boardStatus.TextStrokeColor3 = Color3.fromRGB(10, 8, 16)
	boardStatus.TextStrokeTransparency = 0.2
	boardStatus.Text = "Pick a difficulty pad to start a run"
	boardStatus.Parent = boardGui
	lobbyBoardSubtitle = boardStatus

	-- v13.4: "How to play" kiosk right beside the board. Walk up and press E.
	buildHowToPlayKiosk(folder, cx + 11.2, boardZ + 0.5, gold)

	-- Spawn pad and the only SpawnLocation (players are teleported to the arena
	-- camp when a run starts and back here when it ends).
	cylinder(folder, Vector3.new(cx, 1.07, 206), 0.04, 10.6, gold, Enum.Material.Metal, UPRIGHT, { CanCollide = false })
	cylinder(
		folder,
		Vector3.new(cx, 1.09, 206),
		0.04,
		9.6,
		Color3.fromRGB(112, 120, 140),
		Enum.Material.Slate,
		UPRIGHT,
		{
			CanCollide = false,
		}
	)
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "LobbySpawn"
	spawnLocation.Anchored = true
	spawnLocation.Size = Vector3.new(8, 1, 8)
	spawnLocation.CFrame = CFrame.lookAt(Vector3.new(cx, 1.5, 206), Vector3.new(cx, 1.5, 190))
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	spawnLocation.CanQuery = false
	spawnLocation.CanTouch = false
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Enabled = true
	spawnLocation.Parent = folder

	-- Lantern posts around the plaza.
	local lanternSpots = {
		Vector3.new(-20, 0, 170),
		Vector3.new(20, 0, 170),
		Vector3.new(-20, 0, 210),
		Vector3.new(20, 0, 210),
	}
	for index, spot in ipairs(lanternSpots) do
		newPart(folder, {
			Name = "LobbyPost",
			Size = Vector3.new(0.5, 4.2, 0.5),
			CFrame = CFrame.new(spot.X, 3.1, spot.Z),
			Color = Color3.fromRGB(92, 64, 42),
			Material = Enum.Material.Wood,
		})
		local lantern = newPart(folder, {
			Name = "LobbyLantern",
			Size = Vector3.new(0.85, 0.85, 0.85),
			CFrame = CFrame.new(spot.X, 5.35, spot.Z),
			Color = Color3.fromRGB(255, 200, 110),
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
		newPart(folder, {
			Name = "LobbyLanternCap",
			Size = Vector3.new(1.05, 0.2, 1.05),
			CFrame = CFrame.new(spot.X, 5.87, spot.Z),
			Color = Color3.fromRGB(44, 44, 54),
			Material = Enum.Material.Slate,
		})
		if index >= 3 then
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 186, 110)
			light.Range = 20
			light.Brightness = 1.6
			light.Shadows = false
			light.Parent = lantern
		end
	end

	-- Corner trees and invisible walls around the lobby.
	for _, spot in ipairs({ { -29, 163 }, { 29, 163 }, { -29, 221 }, { 29, 221 } }) do
		buildTree(folder, spot[1], spot[2], 0.95, rng)
	end
	local wallColor = Color3.fromRGB(1, 1, 1)
	newPart(folder, {
		Name = "LobbyWallWest",
		Size = Vector3.new(4, 120, 80),
		CFrame = CFrame.new(-34, 60, 196),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(folder, {
		Name = "LobbyWallEast",
		Size = Vector3.new(4, 120, 80),
		CFrame = CFrame.new(34, 60, 196),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(folder, {
		Name = "LobbyWallNorth",
		Size = Vector3.new(72, 120, 4),
		CFrame = CFrame.new(0, 60, 158),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
	newPart(folder, {
		Name = "LobbyWallSouth",
		Size = Vector3.new(72, 120, 4),
		CFrame = CFrame.new(0, 60, 234),
		Color = wallColor,
		Transparency = 1,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})

	-- =====================================================================
	-- Lobby dressing: step ring, paving inlays, central emblem, light beams
	-- over the difficulty pads, braziers, planters, a spawn arch, a roof over
	-- the status board and extra workshop clutter.
	-- =====================================================================

	-- A step ring around the plaza so it reads as a raised stage.
	cylinder(folder, Vector3.new(cx, 0.25, cz), 0.5, 64, Color3.fromRGB(74, 78, 94), Enum.Material.Slate, UPRIGHT)

	-- Paving: a lighter ring and eight radial inlays on the dark plaza.
	local paving = Color3.fromRGB(132, 138, 156)
	cylinder(folder, Vector3.new(cx, 1.06, cz), 0.02, 50, paving, Enum.Material.Cobblestone, UPRIGHT, {
		CanCollide = false,
	})
	cylinder(folder, Vector3.new(cx, 1.07, cz), 0.02, 47.6, Color3.fromRGB(88, 94, 112), Enum.Material.Slate, UPRIGHT, {
		CanCollide = false,
	})
	for i = 0, 7 do
		newPart(folder, {
			Name = "PlazaInlay",
			Size = Vector3.new(0.34, 0.02, 17),
			CFrame = CFrame.new(cx, 1.08, cz)
				* CFrame.Angles(0, (i / 8) * math.pi * 2 + math.pi / 8, 0)
				* CFrame.new(0, 0, -14.5),
			Color = paving,
			Material = Enum.Material.Marble,
			CanCollide = false,
			CastShadow = false,
		})
	end

	-- Central emblem: a gold mountain silhouette with a cyan sun, facing the spawn.
	cylinder(folder, Vector3.new(cx, 1.085, cz), 0.03, 9.6, gold, Enum.Material.Metal, UPRIGHT, {
		CanCollide = false,
	})
	cylinder(folder, Vector3.new(cx, 1.095, cz), 0.03, 8.8, Color3.fromRGB(34, 30, 44), Enum.Material.Slate, UPRIGHT, {
		CanCollide = false,
	})
	for _, bar in ipairs({ { 5.2, 1.25 }, { 3.4, 0.15 }, { 1.6, -0.95 } }) do
		newPart(folder, {
			Name = "EmblemPeak",
			Size = Vector3.new(bar[1], 0.04, 1.0),
			CFrame = CFrame.new(cx, 1.12, cz + bar[2]),
			Color = gold,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
		})
	end
	newPart(folder, {
		Name = "EmblemSun",
		Size = Vector3.new(0.9, 0.04, 0.9),
		CFrame = CFrame.new(cx + 2.5, 1.12, cz - 2.0) * CFrame.Angles(0, math.rad(45), 0),
		Color = Color3.fromRGB(110, 225, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})

	-- Tall translucent beacons above the difficulty pads, visible from anywhere.
	for _, key in ipairs(Shared.DifficultyOrder) do
		local diff = Shared.Difficulties[key]
		local pad = lobby.Pads[key]
		cylinder(folder, Vector3.new(pad.X, 19.5, pad.Z), 16, 0.5, diff.Color, Enum.Material.Neon, UPRIGHT, {
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Transparency = 0.6,
		})
	end

	-- Six stone braziers with real flames and warm light.
	local brazierSpots = {
		{ cx + 27.5, cz },
		{ cx - 27.5, cz },
		{ cx + 12, 169 },
		{ cx - 12, 169 },
		{ cx + 10, 221 },
		{ cx - 10, 221 },
	}
	for _, spot in ipairs(brazierSpots) do
		cylinder(
			folder,
			Vector3.new(spot[1], 2.0, spot[2]),
			2.0,
			1.1,
			Color3.fromRGB(84, 88, 102),
			Enum.Material.Slate,
			UPRIGHT
		)
		local bowl = cylinder(
			folder,
			Vector3.new(spot[1], 3.2, spot[2]),
			0.6,
			2.2,
			Color3.fromRGB(52, 54, 66),
			Enum.Material.Metal,
			UPRIGHT
		)
		local brazierFlame = Instance.new("Fire")
		brazierFlame.Name = "BrazierFlames"
		brazierFlame.Size = 2.4
		brazierFlame.Heat = 5
		brazierFlame.Parent = bowl
		local brazierLight = Instance.new("PointLight")
		brazierLight.Color = Color3.fromRGB(255, 176, 96)
		brazierLight.Range = 18
		brazierLight.Brightness = 1.5
		brazierLight.Shadows = false
		brazierLight.Parent = bowl
	end

	-- Four planters with shrubs and flowers around the plaza edge.
	local planterAngles = { 22, 158, 202, 338 }
	local leafGreen = Color3.fromRGB(60, 124, 70)
	local bloomColors = {
		Color3.fromRGB(255, 214, 92),
		Color3.fromRGB(255, 150, 190),
		Color3.fromRGB(255, 255, 255),
	}
	for index, degrees in ipairs(planterAngles) do
		local a = math.rad(degrees)
		local facing = CFrame.new(cx + math.cos(a) * 28.4, 0, cz + math.sin(a) * 28.4)
			* CFrame.Angles(0, math.pi / 2 - a, 0)
		newPart(folder, {
			Name = "PlanterBox",
			Size = Vector3.new(3.4, 1.0, 1.5),
			CFrame = facing * CFrame.new(0, 1.5, 0),
			Color = Color3.fromRGB(96, 74, 54),
			Material = Enum.Material.WoodPlanks,
		})
		newPart(folder, {
			Name = "PlanterSoil",
			Size = Vector3.new(3.1, 0.12, 1.2),
			CFrame = facing * CFrame.new(0, 2.03, 0),
			Color = Color3.fromRGB(70, 52, 40),
			Material = Enum.Material.Ground,
			CanCollide = false,
		})
		for _, bush in ipairs({ { -1.0, 0.62 }, { 0.1, 0.74 }, { 1.05, 0.6 } }) do
			local shade = leafGreen:Lerp(Color3.new(1, 1, 1), (index % 3) * 0.04)
			makeSphere(
				folder,
				(facing * CFrame.new(bush[1], 2.0 + bush[2] * 0.55, 0)).Position,
				bush[2],
				shade,
				Enum.Material.Grass,
				{ CanCollide = false }
			)
		end
		for bloomIndex, bloom in ipairs({ { -1.35, 0.45, 0.2 }, { 0.55, 0.55, -0.3 }, { 1.4, 0.42, 0.25 } }) do
			makeSphere(
				folder,
				(facing * CFrame.new(bloom[1], 2.0 + bloom[2], bloom[3])).Position,
				0.3,
				bloomColors[(index + bloomIndex) % #bloomColors + 1],
				Enum.Material.SmoothPlastic,
				{ CanCollide = false, CastShadow = false }
			)
		end
	end

	-- A brick arch with two banners behind the spawn pad.
	for _, side in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "LobbyArchPillar",
			Size = Vector3.new(2.4, 10.5, 2.4),
			CFrame = CFrame.new(cx + side * 7.6, 6.25, 224.6),
			Color = Color3.fromRGB(104, 100, 112),
			Material = Enum.Material.Brick,
		})
		newPart(folder, {
			Name = "LobbyArchBase",
			Size = Vector3.new(3.2, 1.0, 3.2),
			CFrame = CFrame.new(cx + side * 7.6, 1.5, 224.6),
			Color = Color3.fromRGB(70, 72, 84),
			Material = Enum.Material.Slate,
		})
		newPart(folder, {
			Name = "LobbyArchCap",
			Size = Vector3.new(3.0, 0.6, 3.0),
			CFrame = CFrame.new(cx + side * 7.6, 11.8, 224.6),
			Color = gold,
			Material = Enum.Material.Metal,
		})
		newPart(folder, {
			Name = "LobbyArchBanner",
			Size = Vector3.new(2.0, 5.2, 0.16),
			CFrame = CFrame.new(cx + side * 4.4, 9.4, 224.6),
			Color = side == -1 and purple or Color3.fromRGB(226, 112, 66),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		newPart(folder, {
			Name = "LobbyArchBannerTrim",
			Size = Vector3.new(2.0, 0.3, 0.2),
			CFrame = CFrame.new(cx + side * 4.4, 6.65, 224.6),
			Color = gold,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
	end
	newPart(folder, {
		Name = "LobbyArchLintel",
		Size = Vector3.new(18.4, 1.6, 2.6),
		CFrame = CFrame.new(cx, 12.9, 224.6),
		Color = Color3.fromRGB(84, 88, 104),
		Material = Enum.Material.Slate,
	})
	newPart(folder, {
		Name = "LobbyArchTrim",
		Size = Vector3.new(18.8, 0.3, 2.9),
		CFrame = CFrame.new(cx, 13.85, 224.6),
		Color = gold,
		Material = Enum.Material.Neon,
		CastShadow = false,
		CanCollide = false,
	})

	-- A tiled gable roof over the status board.
	for _, side in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "LobbyBoardRoof",
			Size = Vector3.new(8.8, 0.3, 2.6),
			CFrame = CFrame.new(cx + side * 4.1, 11.0, boardZ) * CFrame.Angles(0, 0, -side * math.rad(14)),
			Color = Color3.fromRGB(126, 66, 50),
			Material = Enum.Material.ClayRoofTiles,
		})
	end

	-- Workshop clutter: a pickaxe leaning on the anvil, a bench with a vice, a coal bucket.
	beamBetween(
		folder,
		Vector3.new(wx + 2.3, 1.2, wz - 0.5),
		Vector3.new(wx + 1.5, 3.7, wz - 0.2),
		0.2,
		Color3.fromRGB(96, 68, 44),
		Enum.Material.Wood
	)
	cylinder(
		folder,
		Vector3.new(wx + 1.5, 3.8, wz - 0.2),
		1.9,
		0.32,
		Color3.fromRGB(112, 238, 255),
		Enum.Material.Neon,
		CFrame.Angles(0, math.rad(20), 0)
	)
	newPart(folder, {
		Name = "WorkshopBench",
		Size = Vector3.new(3.0, 0.3, 1.4),
		CFrame = CFrame.new(wx - 3.6, 2.3, wz - 1.4),
		Color = Color3.fromRGB(134, 98, 66),
		Material = Enum.Material.WoodPlanks,
	})
	for _, legX in ipairs({ -1.3, 1.3 }) do
		newPart(folder, {
			Name = "WorkshopBenchLeg",
			Size = Vector3.new(0.26, 1.3, 1.2),
			CFrame = CFrame.new(wx - 3.6 + legX, 1.55, wz - 1.4),
			Color = Color3.fromRGB(104, 76, 52),
			Material = Enum.Material.Wood,
		})
	end
	newPart(folder, {
		Name = "WorkshopVice",
		Size = Vector3.new(0.7, 0.5, 0.6),
		CFrame = CFrame.new(wx - 3.2, 2.7, wz - 1.4),
		Color = anvilMetal,
		Material = Enum.Material.Metal,
	})
	cylinder(
		folder,
		Vector3.new(wx + 3.2, 1.6, wz + 1.2),
		1.0,
		1.2,
		Color3.fromRGB(60, 62, 74),
		Enum.Material.Metal,
		UPRIGHT
	)
	makeSphere(folder, Vector3.new(wx + 3.2, 2.1, wz + 1.2), 0.9, Color3.fromRGB(34, 32, 36), Enum.Material.Slate)

	-- Glitter around the Mystery Case, two gems on its front and lantern footings.
	local caseGlitter = Instance.new("Sparkles")
	caseGlitter.Name = "CaseGlitter"
	caseGlitter.SparkleColor = Color3.fromRGB(255, 224, 130)
	caseGlitter.Parent = glow
	makeSphere(folder, Vector3.new(caseX - 1.35, 2.75, caseZ + 1.32), 0.5, purple, Enum.Material.Neon, {
		CastShadow = false,
		CanCollide = false,
	})
	makeSphere(
		folder,
		Vector3.new(caseX + 1.35, 2.75, caseZ + 1.32),
		0.5,
		Color3.fromRGB(110, 225, 255),
		Enum.Material.Neon,
		{
			CastShadow = false,
			CanCollide = false,
		}
	)
	for _, spot in ipairs(lanternSpots) do
		newPart(folder, {
			Name = "LobbyPostFoot",
			Size = Vector3.new(1.1, 0.5, 1.1),
			CFrame = CFrame.new(spot.X, 1.25, spot.Z),
			Color = Color3.fromRGB(70, 72, 84),
			Material = Enum.Material.Slate,
		})
	end

	-- =====================================================================
	-- v11 Mountain Stones: four pedestals where players choose which mountain
	-- the next run digs. Locked stones explain what unlocks them when used.
	-- =====================================================================
	local stoneSpots = {
		Verdant = { x = cx - 12.0, z = 185.5 },
		Crimson = { x = cx + 11.5, z = 185.5 },
		Frostspire = { x = cx - 12.5, z = 203.0 },
		Emberforge = { x = cx + 12.0, z = 203.0 },
	}
	mountainPedestals = {}
	for _, key in ipairs(Shared.MountainOrder) do
		local def = Shared.Mountains[key]
		local spot = stoneSpots[key]
		local sx, sz = spot.x, spot.z
		cylinder(folder, Vector3.new(sx, 1.2, sz), 0.5, 7.0, Color3.fromRGB(74, 78, 94), Enum.Material.Slate, UPRIGHT)
		cylinder(folder, Vector3.new(sx, 1.48, sz), 0.14, 6.2, def.Accent, Enum.Material.Neon, UPRIGHT, {
			CanCollide = false,
			CastShadow = false,
		})
		local plinth = cylinder(
			folder,
			Vector3.new(sx, 2.6, sz),
			2.0,
			3.4,
			Color3.fromRGB(104, 108, 124),
			Enum.Material.Slate,
			UPRIGHT
		)
		cylinder(
			folder,
			Vector3.new(sx, 3.64, sz),
			0.14,
			2.8,
			def.Accent,
			Enum.Material.Metal,
			UPRIGHT,
			{ CanCollide = false }
		)
		-- A little stylised mountain on each pedestal, made from that mountain's
		-- own rock and capped with its glowing accent.
		local marker = makeSphere(folder, Vector3.new(sx, 4.9, sz), 2.2, def.StoneColor, def.RockMaterial, {
			CanCollide = false,
			CastShadow = false,
		})
		marker.Size = Vector3.new(3.0, 2.6, 3.0)
		local orb = makeSphere(folder, Vector3.new(sx, 6.7, sz), 1.1, def.Accent, Enum.Material.Neon, {
			CanCollide = false,
			CastShadow = false,
		})
		local orbLight = Instance.new("PointLight")
		orbLight.Color = def.Accent
		orbLight.Range = 12
		orbLight.Brightness = 1.6
		orbLight.Shadows = false
		orbLight.Parent = orb

		-- v13.3: no floating text above the stones, ever - the orb glow marks
		-- the chosen one and the lobby-only Mountains side menu carries all the
		-- mountain info and selection buttons.
		local prompt = makePrompt(plinth, def.Name .. " Mountain Stone", "Select Mountain", 9)
		mountainPedestals[key] = {
			prompt = prompt,
			orb = orb,
			light = orbLight,
			def = def,
		}
	end
	refreshMountainPedestals()
end

-- Repaints the four Mountain Stone orbs whenever the lobby selection changes:
-- the chosen stone glows brighter. The stones themselves never show text.
refreshMountainPedestals = function()
	for key, ped in pairs(mountainPedestals) do
		local selected = key == selectedMountainKey
		if ped.orb then
			ped.orb.Size = selected and Vector3.new(1.5, 1.5, 1.5) or Vector3.new(1.1, 1.1, 1.1)
			ped.orb.Transparency = selected and 0 or 0.25
		end
		if ped.light then
			ped.light.Brightness = selected and 2.8 or 1.2
		end
	end
end

-- Lobby Mountain Stone pressed: verify the player is in the lobby and has the
-- stone unlocked, remember the choice on their profile, rebuild the valley in
-- the lobby so the new mountain is visible right away, and tell everyone.
setSelectedMountain = function(player, key)
	local profile = profiles[player]
	local def = Shared.mountain(key)
	if not profile or not def then
		return
	end
	if not playerInLobby(player) then
		notify(player, "Pick a mountain from the Mountains menu in the lobby (left side, or press M).", "warn")
		return
	end
	if not Shared.isMountainUnlocked(profile, key) then
		notify(
			player,
			string.format("%s is locked! %s.", def.Name, def.UnlockText or "Break the previous mountain's Heart."),
			"warn"
		)
		return
	end
	if selectedMountainKey == key then
		notify(player, def.Name .. " is already selected - pick a difficulty pad to start!", "info")
		return
	end
	selectedMountainKey = key
	profile.SelectedMountain = key
	updateStats(player, profile)
	saveProfile(player)
	if builtMountainKey ~= key then
		rebuildWorldFor(key)
	end
	updateMountainAttributes()
	updateLobbyBoard(true)
	announce(
		def.Name:upper() .. " SELECTED",
		string.format("%s chose %s - %s", player.DisplayName, def.Name, def.Tagline),
		"new"
	)
end

local function buildSkillShrine(folder)
	-- A glowing blue crystal cluster on a stone pedestal, just off the lobby
	-- path. Its prompt opens the Crystal Skill Tree.
	local sx, sz = -6, 197
	local blue = Color3.fromRGB(96, 160, 255)
	local cyan = Color3.fromRGB(150, 220, 255)

	newPart(folder, {
		Name = "ShrineBase",
		Size = Vector3.new(4.8, 0.55, 4.8),
		CFrame = CFrame.new(sx, 1.28, sz),
		Color = Color3.fromRGB(70, 72, 84),
		Material = Enum.Material.Slate,
	})
	local pillar = newPart(folder, {
		Name = "ShrinePillar",
		Size = Vector3.new(2.1, 3.3, 2.1),
		CFrame = CFrame.new(sx, 3.2, sz),
		Color = Color3.fromRGB(96, 102, 122),
		Material = Enum.Material.Marble,
	})
	newPart(folder, {
		Name = "ShrineCap",
		Size = Vector3.new(2.6, 0.4, 2.6),
		CFrame = CFrame.new(sx, 5.0, sz),
		Color = Color3.fromRGB(255, 196, 70),
		Material = Enum.Material.Metal,
	})

	-- The crystal cluster: a core plus four sharp shards.
	newPart(folder, {
		Name = "ShrineCore",
		Size = Vector3.new(1.1, 2.2, 1.1),
		CFrame = CFrame.new(sx, 6.2, sz) * CFrame.Angles(0, math.rad(45), 0),
		Color = blue,
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	local shardTilts = {
		{ 0.8, 5.9, 0.2, -0.35, 0.4, 0.2 },
		{ -0.8, 6.0, 0.2, 0.4, 0.3, -0.3 },
		{ 0.2, 6.4, 0.8, 0.5, -0.4, 0.35 },
		{ 0.2, 5.7, -0.8, -0.5, 0.5, -0.2 },
	}
	for _, shard in ipairs(shardTilts) do
		newPart(folder, {
			Name = "ShrineShard",
			Shape = Enum.PartType.Wedge,
			Size = Vector3.new(0.7, 3.0, 0.7),
			CFrame = CFrame.new(sx + shard[1], shard[2], sz + shard[3]) * CFrame.Angles(shard[4], shard[5], shard[6]),
			Color = cyan,
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
	local shrineLight = Instance.new("PointLight")
	shrineLight.Color = blue
	shrineLight.Range = 14
	shrineLight.Brightness = 1.6
	shrineLight.Shadows = false
	shrineLight.Parent = pillar

	return makePrompt(pillar, "Crystal Shrine", "Open Skill Tree", 11)
end

local function buildSummit(folder)
	local sx, sz = CX, CZ
	local topY = Peak * B
	local mdef = activeMountain
	local accent = mdef.Accent
	local daisGold = Color3.fromRGB(255, 200, 80)

	-- Two-tier stone dais with a gold inlay ring on the flat top.
	cylinder(
		folder,
		Vector3.new(sx, topY + 0.2, sz),
		0.4,
		13.6,
		Color3.fromRGB(118, 122, 136),
		Enum.Material.Slate,
		UPRIGHT
	)
	cylinder(
		folder,
		Vector3.new(sx, topY + 0.45, sz),
		0.3,
		11.4,
		Color3.fromRGB(178, 180, 192),
		Enum.Material.Marble,
		UPRIGHT
	)
	cylinder(folder, Vector3.new(sx, topY + 0.61, sz), 0.03, 9.6, daisGold, Enum.Material.Metal, UPRIGHT, {
		CanCollide = false,
	})
	cylinder(
		folder,
		Vector3.new(sx, topY + 0.62, sz),
		0.03,
		8.8,
		Color3.fromRGB(150, 154, 168),
		Enum.Material.Marble,
		UPRIGHT,
		{
			CanCollide = false,
		}
	)

	-- Flag pole in a stone socket.
	cylinder(
		folder,
		Vector3.new(sx, topY + 1.1, sz),
		1.0,
		1.6,
		Color3.fromRGB(96, 98, 110),
		Enum.Material.Slate,
		UPRIGHT
	)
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

	-- Flag, emblem and a second pennant below it, in the mountain's own colours.
	newPart(folder, {
		Name = "SummitFlag",
		Size = Vector3.new(5.0, 3.0, 0.22),
		CFrame = CFrame.new(sx + 2.85, topY + 14.2, sz),
		Color = mdef.FlagColor,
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
	newPart(folder, {
		Name = "SummitPennant",
		Size = Vector3.new(3.0, 1.1, 0.16),
		CFrame = CFrame.new(sx + 1.8, topY + 11.2, sz),
		Color = mdef.PennantColor,
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})

	-- Four braziers around the dais edge: real flames and warm light.
	for i = 0, 3 do
		local angle = (i / 4) * math.pi * 2 + math.pi * 0.25
		local bx = sx + math.cos(angle) * 4.7
		local bz = sz + math.sin(angle) * 4.7
		cylinder(
			folder,
			Vector3.new(bx, topY + 1.4, bz),
			1.5,
			0.5,
			Color3.fromRGB(70, 72, 86),
			Enum.Material.Metal,
			UPRIGHT
		)
		local bowl = cylinder(
			folder,
			Vector3.new(bx, topY + 2.35, bz),
			0.5,
			1.3,
			Color3.fromRGB(52, 54, 66),
			Enum.Material.Metal,
			UPRIGHT
		)
		local flame = Instance.new("Fire")
		flame.Name = "SummitBrazierFlames"
		flame.Size = 1.7
		flame.Heat = 4
		flame.Parent = bowl
		local brazierLight = Instance.new("PointLight")
		brazierLight.Color = Color3.fromRGB(255, 186, 104)
		brazierLight.Range = 14
		brazierLight.Brightness = 1.5
		brazierLight.Shadows = false
		brazierLight.Parent = bowl
	end

	-- v13.3: no floating SUMMIT billboard above the flag - the flag and pennant
	-- mark the summit, and the summit reward is announced when a miner reaches it.
end

-- ===========================================================================
-- Drivable Excavator: parking bay + tracked rig model with a VehicleSeat
--
-- Built around the world origin with the front (bucket) facing -Z, then moved
-- into its bay with PivotTo. Every part is anchored and stays part of one
-- Model, so the server can slide and turn the whole machine safely.
-- ===========================================================================

local function buildExcavator(folder)
	local def = Shared.Excavator
	local yellow = Color3.fromRGB(255, 166, 48)
	local yellowDark = Color3.fromRGB(214, 126, 28)
	local bucketOrange = Color3.fromRGB(240, 150, 40)
	local steel = Color3.fromRGB(72, 78, 94)
	local steelLight = Color3.fromRGB(150, 156, 172)
	local dark = Color3.fromRGB(40, 44, 56)
	local glass = Color3.fromRGB(110, 225, 255)
	local neonAmber = Color3.fromRGB(255, 214, 90)
	local metal = Enum.Material.Metal
	local smooth = Enum.Material.SmoothPlastic

	-- The painted bay slab stays put when the rig drives off.
	newPart(folder, {
		Name = "ExcavatorBay",
		Size = Vector3.new(15, 0.12, 22),
		CFrame = CFrame.new(def.ParkX, 0.03, def.ParkZ),
		Color = Color3.fromRGB(74, 78, 92),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "ExcavatorBayLine",
			Size = Vector3.new(0.35, 0.06, 21),
			CFrame = CFrame.new(def.ParkX + side * 6.9, 0.11, def.ParkZ),
			Color = neonAmber,
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	newPart(folder, {
		Name = "ExcavatorBayFront",
		Size = Vector3.new(14.2, 0.06, 0.35),
		CFrame = CFrame.new(def.ParkX, 0.11, def.ParkZ - 10.6),
		Color = neonAmber,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	-- Signpost beside the bay so players spot the Excavator from the spawn pad.
	local spX, spZ = def.ParkX + 9.4, def.ParkZ - 8.5
	newPart(folder, {
		Name = "ExcavatorSignPost",
		Size = Vector3.new(0.45, 6.4, 0.45),
		CFrame = CFrame.new(spX, 3.2, spZ),
		Color = Color3.fromRGB(92, 64, 42),
		Material = Enum.Material.Wood,
	})
	-- Just the vehicle's name on top - price, description and Buy live in the
	-- menu that opens when you press E at the rig.
	local bayAnchor = makeAnchor(folder, Vector3.new(spX, 7.0, spZ), "ExcavatorBayAnchor")
	addTitleBillboard(bayAnchor, def.Name, yellow, 110, 24)

	local model = Instance.new("Model")
	model.Name = "ExcavatorRig"
	model.Parent = folder

	local root = newPart(model, {
		Name = "Root",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(0, 0, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = smooth,
	})
	model.PrimaryPart = root

	-- Tracks: two rubber belts with yellow fenders, road wheels and a big rear sprocket.
	for _, side in ipairs({ -1, 1 }) do
		local tag = side < 0 and "L" or "R"
		newPart(model, {
			Name = "Track" .. tag,
			Size = Vector3.new(1.6, 1.5, 9.0),
			CFrame = CFrame.new(side * 3.05, 0.85, 0),
			Color = dark,
			Material = Enum.Material.Slate,
		})
		newPart(model, {
			Name = "Fender" .. tag,
			Size = Vector3.new(1.25, 0.26, 8.7),
			CFrame = CFrame.new(side * 3.05, 1.72, 0),
			Color = yellow,
			Material = metal,
		})
		for _, wz in ipairs({ -3.1, -1.55, 0, 1.55, 3.1 }) do
			cylinder(model, Vector3.new(side * 3.92, 0.85, wz), 0.34, 1.2, steel, metal)
		end
		cylinder(model, Vector3.new(side * 3.95, 0.98, 4.05), 0.38, 1.55, yellowDark, metal)
	end

	-- Undercarriage and turntable ring.
	newPart(model, {
		Name = "Chassis",
		Size = Vector3.new(4.8, 1.15, 7.6),
		CFrame = CFrame.new(0, 1.78, 0.1),
		Color = yellowDark,
		Material = metal,
	})
	newPart(model, {
		Name = "Turntable",
		Size = Vector3.new(4.2, 0.24, 4.8),
		CFrame = CFrame.new(0, 2.42, -0.5),
		Color = steel,
		Material = metal,
	})

	-- Engine house at the back, counterweight, vents, hazard stripe and exhaust stack.
	newPart(model, {
		Name = "EngineHouse",
		Size = Vector3.new(3.9, 2.0, 3.0),
		CFrame = CFrame.new(0, 3.35, 2.1),
		Color = yellow,
		Material = metal,
	})
	newPart(model, {
		Name = "Counterweight",
		Size = Vector3.new(4.2, 1.5, 0.8),
		CFrame = CFrame.new(0, 3.2, 4.0),
		Color = dark,
		Material = metal,
	})
	newPart(model, {
		Name = "HazardStripe",
		Size = Vector3.new(3.8, 0.3, 0.1),
		CFrame = CFrame.new(0, 3.72, 4.42),
		Color = neonAmber,
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(model, {
			Name = "SideVent",
			Size = Vector3.new(0.08, 0.8, 1.7),
			CFrame = CFrame.new(side * 1.97, 3.75, 2.1),
			Color = dark,
			Material = smooth,
			CastShadow = false,
		})
	end
	newPart(model, {
		Name = "RearVent",
		Size = Vector3.new(2.8, 0.9, 0.1),
		CFrame = CFrame.new(0, 3.4, 3.62),
		Color = dark,
		Material = smooth,
		CastShadow = false,
	})
	cylinder(model, Vector3.new(1.25, 5.35, 3.05), 2.0, 0.42, steel, metal, UPRIGHT)
	cylinder(model, Vector3.new(1.25, 6.4, 3.05), 0.28, 0.6, dark, metal, UPRIGHT)

	-- Open-sided cab with the VehicleSeat in the middle. The seat is the only
	-- place a player can sit, and sitting on it is what "drives" the rig.
	newPart(model, {
		Name = "CabFloor",
		Size = Vector3.new(3.5, 0.35, 2.9),
		CFrame = CFrame.new(0, 2.5, -0.9),
		Color = steel,
		Material = metal,
	})
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriveSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(1.8, 0.5, 1.7)
	seat.CFrame = CFrame.new(0, 2.72, -0.95)
	seat.Color = Color3.fromRGB(48, 52, 68)
	seat.Material = smooth
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.HeadsUpDisplay = false
	seat.CanCollide = true
	seat.Parent = model
	newPart(model, {
		Name = "SeatBack",
		Size = Vector3.new(1.9, 1.25, 0.22),
		CFrame = CFrame.new(0, 3.55, 0.04),
		Color = Color3.fromRGB(48, 52, 68),
		Material = smooth,
	})
	for _, sx in ipairs({ -1.65, 1.65 }) do
		for _, sz in ipairs({ -2.3, 0.45 }) do
			newPart(model, {
				Name = "CabPost",
				Size = Vector3.new(0.22, 4.3, 0.22),
				CFrame = CFrame.new(sx, 4.825, sz),
				Color = yellowDark,
				Material = metal,
			})
		end
	end
	newPart(model, {
		Name = "CabRoof",
		Size = Vector3.new(3.9, 0.3, 3.5),
		CFrame = CFrame.new(0, 7.12, -0.9),
		Color = yellow,
		Material = metal,
	})
	newPart(model, {
		Name = "FrontGlass",
		Size = Vector3.new(3.1, 1.3, 0.1),
		CFrame = CFrame.new(0, 5.25, -2.3),
		Color = glass,
		Material = Enum.Material.Neon,
		Transparency = 0.45,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(model, {
			Name = "SideGlass",
			Size = Vector3.new(0.08, 1.25, 2.4),
			CFrame = CFrame.new(side * 1.66, 5.25, -0.9),
			Color = glass,
			Material = Enum.Material.Neon,
			Transparency = 0.55,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	for _, side in ipairs({ -1, 1 }) do
		newPart(model, {
			Name = "RoofLamp",
			Size = Vector3.new(0.6, 0.26, 0.2),
			CFrame = CFrame.new(side * 1.15, 7.02, -2.68),
			Color = Color3.fromRGB(255, 244, 214),
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
	newPart(model, {
		Name = "Beacon",
		Size = Vector3.new(0.42, 0.36, 0.42),
		CFrame = CFrame.new(0.85, 7.44, -2.0),
		Color = Color3.fromRGB(255, 150, 40),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})

	-- Boom, hydraulic cylinders and stick reaching forward to the bucket.
	local function boxBeam(name, a, b, width, height, color, material)
		local delta = b - a
		local length = delta.Magnitude
		if length < 0.05 then
			return nil
		end
		return newPart(model, {
			Name = name,
			Size = Vector3.new(width, height, length + 0.4),
			CFrame = CFrame.lookAt((a + b) * 0.5, b),
			Color = color,
			Material = material or metal,
		})
	end

	local elbow = Vector3.new(0, 6.15, -4.7)
	boxBeam("Boom", Vector3.new(0, 4.2, 0.9), elbow, 0.85, 0.95, yellow, metal)
	boxBeam("BoomCylinder", Vector3.new(0, 3.5, 0.3), Vector3.new(0, 5.25, -1.9), 0.34, 0.34, steelLight, metal)
	boxBeam("Stick", elbow, Vector3.new(0, 2.4, -6.6), 0.62, 0.66, yellowDark, metal)
	boxBeam("StickCylinder", Vector3.new(0, 5.6, -4.0), Vector3.new(0, 4.2, -5.9), 0.3, 0.3, steelLight, metal)

	-- Bucket: wide orange scoop tipped down toward the rock, with a steel lip and four teeth.
	local bucketTilt = CFrame.Angles(math.rad(-16), 0, 0)
	newPart(model, {
		Name = "Bucket",
		Size = Vector3.new(3.0, 1.5, 1.5),
		CFrame = CFrame.new(0, 1.35, -7.2) * bucketTilt,
		Color = bucketOrange,
		Material = metal,
	})
	newPart(model, {
		Name = "BucketLip",
		Size = Vector3.new(3.15, 0.32, 0.42),
		CFrame = CFrame.new(0, 0.62, -7.95) * bucketTilt,
		Color = steel,
		Material = metal,
	})
	for _, tx in ipairs({ -1.12, -0.37, 0.37, 1.12 }) do
		newPart(model, {
			Name = "BucketTooth",
			Size = Vector3.new(0.34, 0.3, 0.62),
			CFrame = CFrame.new(tx, 0.5, -8.25) * bucketTilt,
			Color = steelLight,
			Material = metal,
		})
	end

	-- ProximityPrompt on the seat: opens the Excavator menu (price, description,
	-- Buy / Drive) on desktop E, tap on phones or X on gamepad.
	local prompt = makePrompt(seat, def.Name, "Open Menu", 13)
	prompt.RequiresLineOfSight = false

	local parkCF = CFrame.new(def.ParkX, def.ParkY or 0, def.ParkZ) * CFrame.Angles(0, math.rad(def.ParkYaw or 0), 0)
	model:PivotTo(parkCF)

	return {
		model = model,
		root = root,
		seat = seat,
		prompt = prompt,
		parkCF = parkCF,
		cf = parkCF,
		def = def,
		vehicleKey = def.Key,
		attrName = "DrivingExcavator",
		machineName = def.Name,
		enterHint = "You are driving the Excavator! Push the bucket into the mountain to dig.",
		biteCooldown = 0,
		drillHeld = false,
		driverPlayer = nil,
	}
end

-- ===========================================================================
-- Drivable Giant Drill: a truck with a huge drill bit on its nose.
--
-- Same anchored-Model approach as the Excavator. The drill is HALF MANUAL:
-- driving moves the truck, but the bit only spins/bites while the driver holds
-- the mining trigger (left click, the MINE button or gamepad X/R2), which the
-- client relays over DrillRigAction("drill", held).
-- ===========================================================================

local function buildDrillRig(folder)
	local def = Shared.DrillRig
	local yellow = Color3.fromRGB(255, 166, 48)
	local yellowDark = Color3.fromRGB(214, 126, 28)
	local steel = Color3.fromRGB(72, 78, 94)
	local steelLight = Color3.fromRGB(150, 156, 172)
	local dark = Color3.fromRGB(40, 44, 56)
	local glass = Color3.fromRGB(110, 225, 255)
	local neonAmber = Color3.fromRGB(255, 214, 90)
	local drillSteel = Color3.fromRGB(196, 202, 216)
	local metal = Enum.Material.Metal
	local smooth = Enum.Material.SmoothPlastic

	-- Painted bay slab + guide lines, right of the Excavator bay.
	newPart(folder, {
		Name = "DrillBay",
		Size = Vector3.new(15, 0.12, 22),
		CFrame = CFrame.new(def.ParkX, 0.03, def.ParkZ),
		Color = Color3.fromRGB(74, 78, 92),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "DrillBayLine",
			Size = Vector3.new(0.35, 0.06, 21),
			CFrame = CFrame.new(def.ParkX + side * 6.9, 0.11, def.ParkZ),
			Color = neonAmber,
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	newPart(folder, {
		Name = "DrillBayFront",
		Size = Vector3.new(14.2, 0.06, 0.35),
		CFrame = CFrame.new(def.ParkX, 0.11, def.ParkZ - 10.6),
		Color = neonAmber,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	-- Signpost beside the bay.
	local spX, spZ = def.ParkX + 9.4, def.ParkZ + 7.5
	newPart(folder, {
		Name = "DrillSignPost",
		Size = Vector3.new(0.45, 6.4, 0.45),
		CFrame = CFrame.new(spX, 3.2, spZ),
		Color = Color3.fromRGB(92, 64, 42),
		Material = Enum.Material.Wood,
	})
	local drillBayAnchor = makeAnchor(folder, Vector3.new(spX, 7.0, spZ), "DrillBayAnchor")
	addTitleBillboard(drillBayAnchor, def.Name, yellow, 110, 24)

	local model = Instance.new("Model")
	model.Name = "DrillRig"
	model.Parent = folder

	local root = newPart(model, {
		Name = "Root",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(0, 0, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = smooth,
	})
	model.PrimaryPart = root

	-- Truck chassis and wheels (a giant drill mounted on a truck, not tracks).
	newPart(model, {
		Name = "Chassis",
		Size = Vector3.new(4.6, 1.1, 7.4),
		CFrame = CFrame.new(0, 1.9, 0.4),
		Color = yellowDark,
		Material = metal,
	})
	for _, side in ipairs({ -1, 1 }) do
		local tag = side < 0 and "L" or "R"
		newPart(model, {
			Name = "SideRail" .. tag,
			Size = Vector3.new(0.4, 0.5, 6.8),
			CFrame = CFrame.new(side * 2.45, 1.1, 0.4),
			Color = steel,
			Material = metal,
		})
		for _, wz in ipairs({ -2.5, 3.0 }) do
			cylinder(model, Vector3.new(side * 2.62, 0.9, wz), 0.5, 1.9, dark, Enum.Material.Slate)
			cylinder(model, Vector3.new(side * 2.62, 0.9, wz), 0.14, 0.95, steelLight, metal)
		end
	end
	-- Bumper bar up front.
	newPart(model, {
		Name = "Bumper",
		Size = Vector3.new(5.4, 0.5, 0.5),
		CFrame = CFrame.new(0, 1.15, -3.0),
		Color = steel,
		Material = metal,
	})

	-- Cab behind the drill: open sides, glass, roof, lamps and a beacon.
	newPart(model, {
		Name = "CabFloor",
		Size = Vector3.new(4.2, 0.35, 2.9),
		CFrame = CFrame.new(0, 2.5, 2.0),
		Color = steel,
		Material = metal,
	})
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriveSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(1.8, 0.5, 1.7)
	seat.CFrame = CFrame.new(0, 2.72, 2.0)
	seat.Color = Color3.fromRGB(48, 52, 68)
	seat.Material = smooth
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.HeadsUpDisplay = false
	seat.CanCollide = true
	seat.Parent = model
	newPart(model, {
		Name = "SeatBack",
		Size = Vector3.new(1.9, 1.25, 0.22),
		CFrame = CFrame.new(0, 3.55, 2.95),
		Color = Color3.fromRGB(48, 52, 68),
		Material = smooth,
	})
	for _, sx in ipairs({ -1.95, 1.95 }) do
		for _, sz in ipairs({ 0.6, 3.5 }) do
			newPart(model, {
				Name = "CabPost",
				Size = Vector3.new(0.22, 4.3, 0.22),
				CFrame = CFrame.new(sx, 4.825, sz),
				Color = yellowDark,
				Material = metal,
			})
		end
	end
	newPart(model, {
		Name = "CabRoof",
		Size = Vector3.new(4.4, 0.3, 3.7),
		CFrame = CFrame.new(0, 7.12, 2.0),
		Color = yellow,
		Material = metal,
	})
	newPart(model, {
		Name = "FrontGlass",
		Size = Vector3.new(3.7, 1.3, 0.1),
		CFrame = CFrame.new(0, 5.25, 0.55),
		Color = glass,
		Material = Enum.Material.Neon,
		Transparency = 0.45,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(model, {
			Name = "SideGlass",
			Size = Vector3.new(0.08, 1.25, 2.4),
			CFrame = CFrame.new(side * 1.98, 5.25, 2.0),
			Color = glass,
			Material = Enum.Material.Neon,
			Transparency = 0.55,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	-- Engine box behind the cab, exhaust stack and hazard stripe.
	newPart(model, {
		Name = "EngineBox",
		Size = Vector3.new(4.0, 1.6, 1.9),
		CFrame = CFrame.new(0, 3.4, 4.55),
		Color = yellow,
		Material = metal,
	})
	newPart(model, {
		Name = "HazardStripe",
		Size = Vector3.new(3.6, 0.3, 0.1),
		CFrame = CFrame.new(0, 3.6, 5.52),
		Color = neonAmber,
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	cylinder(model, Vector3.new(1.3, 5.6, 4.55), 1.9, 0.42, steel, metal, UPRIGHT)
	cylinder(model, Vector3.new(1.3, 6.6, 4.55), 0.26, 0.58, dark, metal, UPRIGHT)
	newPart(model, {
		Name = "Beacon",
		Size = Vector3.new(0.42, 0.36, 0.42),
		CFrame = CFrame.new(1.3, 7.44, 0.8),
		Color = Color3.fromRGB(255, 150, 40),
		Material = Enum.Material.Neon,
		CastShadow = false,
	})

	-- The giant drill: a mounting collar, a long tapering bit pointing forward
	-- (-Z), spiral blades around the nose and a glowing tip ring.
	local alongZ = CFrame.Angles(0, math.rad(90), 0)
	cylinder(model, Vector3.new(0, 3.0, -2.2), 1.5, 2.6, steel, metal, alongZ)
	cylinder(model, Vector3.new(0, 3.0, -6.2), 6.4, 3.4, drillSteel, metal, alongZ)
	cylinder(model, Vector3.new(0, 3.0, -9.9), 1.2, 1.5, steelLight, metal, alongZ)
	cylinder(model, Vector3.new(0, 3.0, -10.7), 0.34, 0.95, Color3.fromRGB(255, 214, 90), Enum.Material.Neon, alongZ, {
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		for _, bz in ipairs({ -5.4, -7.0, -8.6 }) do
			newPart(model, {
				Name = "DrillBlade",
				Size = Vector3.new(0.34, 2.7, 2.6),
				CFrame = CFrame.new(side * 1.75, 3.0, bz) * CFrame.Angles(0, side * 0.35, 0),
				Color = yellow,
				Material = metal,
			})
		end
	end

	-- ProximityPrompt on the seat: opens the Giant Drill menu.
	local prompt = makePrompt(seat, def.Name, "Open Menu", 13)
	prompt.RequiresLineOfSight = false

	local parkCF = CFrame.new(def.ParkX, def.ParkY or 0, def.ParkZ) * CFrame.Angles(0, math.rad(def.ParkYaw or 0), 0)
	model:PivotTo(parkCF)

	return {
		model = model,
		root = root,
		seat = seat,
		prompt = prompt,
		parkCF = parkCF,
		cf = parkCF,
		def = def,
		vehicleKey = def.Key,
		attrName = "DrivingDrill",
		machineName = def.Name,
		enterHint = "You are driving the Giant Drill! HOLD left click (MINE on touch, X on gamepad) to make the drill bore.",
		biteCooldown = 0,
		drillHeld = false,
		driverPlayer = nil,
	}
end

local function buildMoleTank(folder)
	-- v12: a small tracked trench tank parked in its own bay right of the Giant
	-- Drill. It drives like the other rigs and ploughs a shallow trench through
	-- any unbroken mountain blocks it is driven into.
	local def = Shared.MoleTank
	local yellow = Color3.fromRGB(255, 166, 48)
	local yellowDark = Color3.fromRGB(214, 126, 28)
	local steel = Color3.fromRGB(72, 78, 94)
	local steelLight = Color3.fromRGB(150, 156, 172)
	local dark = Color3.fromRGB(40, 44, 56)
	local glass = Color3.fromRGB(110, 225, 255)
	local neonAmber = Color3.fromRGB(255, 214, 90)
	local ploughOrange = Color3.fromRGB(240, 150, 40)
	local metal = Enum.Material.Metal
	local smooth = Enum.Material.SmoothPlastic

	-- Painted bay slab + guide lines, right of the Giant Drill bay.
	newPart(folder, {
		Name = "MoleTankBay",
		Size = Vector3.new(15, 0.12, 22),
		CFrame = CFrame.new(def.ParkX, 0.03, def.ParkZ),
		Color = Color3.fromRGB(74, 78, 92),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(folder, {
			Name = "MoleTankBayLine",
			Size = Vector3.new(0.35, 0.06, 21),
			CFrame = CFrame.new(def.ParkX + side * 6.9, 0.11, def.ParkZ),
			Color = neonAmber,
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	newPart(folder, {
		Name = "MoleTankBayFront",
		Size = Vector3.new(14.2, 0.06, 0.35),
		CFrame = CFrame.new(def.ParkX, 0.11, def.ParkZ - 10.6),
		Color = neonAmber,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	-- Signpost beside the bay.
	local spX, spZ = def.ParkX + 9.4, def.ParkZ + 17
	newPart(folder, {
		Name = "MoleTankSignPost",
		Size = Vector3.new(0.45, 6.4, 0.45),
		CFrame = CFrame.new(spX, 3.2, spZ),
		Color = Color3.fromRGB(92, 64, 42),
		Material = Enum.Material.Wood,
	})
	local tankBayAnchor = makeAnchor(folder, Vector3.new(spX, 7.0, spZ), "MoleTankBayAnchor")
	addTitleBillboard(tankBayAnchor, def.Name, yellow, 110, 24)

	local model = Instance.new("Model")
	model.Name = "MoleTank"
	model.Parent = folder

	local root = newPart(model, {
		Name = "Root",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(0, 0, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = smooth,
	})
	model.PrimaryPart = root

	-- Chassis: low tracked tank body.
	newPart(model, {
		Name = "Chassis",
		Size = Vector3.new(5.0, 1.0, 7.0),
		CFrame = CFrame.new(0, 1.4, 0.2),
		Color = yellowDark,
		Material = metal,
	})
	-- Tracks with road wheels, either side.
	for _, side in ipairs({ -1, 1 }) do
		newPart(model, {
			Name = "Track" .. (side < 0 and "L" or "R"),
			Size = Vector3.new(0.55, 1.0, 6.6),
			CFrame = CFrame.new(side * 2.8, 1.3, 0.2),
			Color = dark,
			Material = Enum.Material.Slate,
		})
		for _, wz in ipairs({ -2.2, 2.4 }) do
			cylinder(model, Vector3.new(side * 2.95, 1.1, wz), 0.45, 1.7, steel, metal)
		end
	end
	-- Front plough that pushes into blocks and digs the trench.
	newPart(model, {
		Name = "Plough",
		Size = Vector3.new(5.4, 0.9, 0.5),
		CFrame = CFrame.new(0, 1.25, -3.0),
		Color = ploughOrange,
		Material = metal,
	})
	newPart(model, {
		Name = "PloughEdge",
		Size = Vector3.new(5.6, 0.3, 0.28),
		CFrame = CFrame.new(0, 0.88, -3.28),
		Color = Color3.fromRGB(255, 214, 90),
		Material = Enum.Material.Neon,
	})
	-- Cab behind the plough: open sides, glass, roof, beacon.
	newPart(model, {
		Name = "CabFloor",
		Size = Vector3.new(4.2, 0.35, 2.9),
		CFrame = CFrame.new(0, 2.4, 1.9),
		Color = steel,
		Material = metal,
	})
	for _, side in ipairs({ -1, 1 }) do
		newPart(model, {
			Name = "CabPost" .. (side < 0 and "L" or "R"),
			Size = Vector3.new(0.28, 1.2, 0.28),
			CFrame = CFrame.new(side * 2.0, 2.95, 1.9),
			Color = steel,
			Material = metal,
		})
	end
	newPart(model, {
		Name = "CabRoof",
		Size = Vector3.new(4.6, 0.3, 3.2),
		CFrame = CFrame.new(0, 3.55, 1.9),
		Color = Color3.fromRGB(48, 52, 64),
		Material = metal,
	})
	local glassPart = newPart(model, {
		Name = "CabGlass",
		Size = Vector3.new(3.4, 0.9, 2.4),
		CFrame = CFrame.new(0, 3.0, 1.9),
		Color = glass,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
	})
	local beacon = newPart(model, {
		Name = "Beacon",
		Size = Vector3.new(0.4, 0.4, 0.4),
		CFrame = CFrame.new(0, 3.9, 1.9),
		Color = neonAmber,
		Material = Enum.Material.Neon,
	})
	local pointLight = Instance.new("PointLight")
	pointLight.Color = neonAmber
	pointLight.Range = 10
	pointLight.Brightness = 2
	pointLight.Shadows = false
	pointLight.Parent = beacon

	-- Drive seat in the cab (a real VehicleSeat, like the other rigs).
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriveSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(2.4, 0.5, 1.7)
	seat.CFrame = CFrame.new(0, 2.72, 1.9)
	seat.Color = Color3.fromRGB(48, 52, 68)
	seat.Material = Enum.Material.SmoothPlastic
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.HeadsUpDisplay = false
	seat.CanCollide = true
	seat.Parent = model

	-- ProximityPrompt on the seat: opens the Mole Tank menu.
	local prompt = makePrompt(seat, def.Name, "Open Menu", 13)
	prompt.RequiresLineOfSight = false

	local parkCF = CFrame.new(def.ParkX, def.ParkY or 0, def.ParkZ) * CFrame.Angles(0, math.rad(def.ParkYaw or 0), 0)

	model:PivotTo(parkCF)

	local rig = {
		model = model,
		root = root,
		seat = seat,
		prompt = prompt,
		def = def,
		cf = parkCF,
		parkCF = parkCF,
		vehicleKey = def.Key,
		machineName = def.Name,
		enterHint = "You are driving the Mole Tank! Push the front plough into the mountain to plough a trench.",
		attrName = "DrivingMoleTank",
		biteCooldown = 0,
		drillHeld = false,
		driverPlayer = nil,
	}
	moleTank = rig
	return rig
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

	local lobby = Instance.new("Folder")
	lobby.Name = "Lobby"
	lobby.Parent = root

	buildLighting()
	buildEnvironment(environment)
	buildSpawn(camp)
	ReplicatedStorage:SetAttribute("BuildProgress", -2)
	print("[Mine a Mountain] Valley, lighting and spawn built")
	task.wait() -- let the client show the stage before the next one starts

	stationPrompts.Smelter = buildSmelter(camp)
	stationPrompts.Forge = buildForge(camp)
	stationPrompts.Backpacks = buildTent(camp)
	stationPrompts.Boots = buildBootsStand(camp)

	buildCampfire(camp)
	buildTrail(camp)
	buildScenery(scenery)
	ReplicatedStorage:SetAttribute("BuildProgress", -3)
	print("[Mine a Mountain] Camp and scenery built")
	task.wait()

	buildLobby(lobby)
	skillShrinePrompt = buildSkillShrine(lobby)
	buildSummit(summit)
	excavator = buildExcavator(camp)
	drillRig = buildDrillRig(camp)
	moleTank = buildMoleTank(camp)
	rigsByKey = { Excavator = excavator, DrillRig = drillRig, MoleTank = moleTank }
	ReplicatedStorage:SetAttribute("BuildProgress", -4)
	print("[Mine a Mountain] Lobby, summit and rigs built")
	task.wait()

	return root
end

-- v11: rebuilds the whole valley for another mountain. Called when a player
-- picks a Mountain Stone in the lobby and as a safety net at run start.
rebuildWorldFor = function(key)
	applyMountainLayout(key)
	stationPrompts = {}
	difficultyPrompts = {}
	mountainPedestals = {}
	lobbyWorkshopPrompt = nil
	lobbyHelpPrompt = nil
	skillShrinePrompt = nil
	ReplicatedStorage:SetAttribute("WorldBuilding", true)
	ReplicatedStorage:SetAttribute("BuildProgress", -1)
	task.wait() -- one frame so the client can show "GETTING READY..."
	worldFolder = buildWorld()
	builtMountainKey = activeMountainKey
	heartFound = false
	generateMountain(makeSeed())
	if bindWorldEvents then
		bindWorldEvents()
	end
	updateMountainAttributes()
	refreshMountainPedestals()
	updatePhaseAttributes()
	updateLobbyBoard(true)
	ReplicatedStorage:SetAttribute("WorldBuilding", false)
end

-- ===========================================================================
-- Startup: build the world and the first mountain (Verdant Peak)
-- ===========================================================================

currentRun = 1
do
	-- The world and first mountain are built in one go. Time it and make sure
	-- any error lands in the Output window instead of silently leaving an
	-- empty place.
	local t0 = os.clock()
	print("[Mine a Mountain] Building the world and the first mountain...")
	local ok, err = pcall(function()
		rebuildWorldFor("Verdant")
	end)
	if not ok then
		warn("[Mine a Mountain] WORLD BUILD FAILED: " .. tostring(err))
	else
		print(string.format("[Mine a Mountain] World ready in %.1f seconds", os.clock() - t0))
	end
end

-- ===========================================================================
-- Drivable camp rigs (Excavator + Giant Drill): driving, digging, hopping in and out
--
-- Both rigs share the same server-driven model: an anchored Model moved with
-- PivotTo from the VehicleSeat's ThrottleFloat / SteerFloat input (WASD, the
-- phone vehicle thumbstick or a gamepad stick). The Excavator bucket bites on
-- its own while you push forward; the Giant Drill is HALF MANUAL - the driver
-- must HOLD the mining trigger (left click / MINE / X) for it to bore.
-- ===========================================================================

local RIG_OBSTACLES = {
	{ Pos = Shared.Locations.Smelter, R = 4.0 },
	{ Pos = Shared.Locations.Forge, R = 4.0 },
	{ Pos = Shared.Locations.Backpacks, R = 5.0 },
	{ Pos = Shared.Locations.Boots, R = 5.0 },
	{ Pos = Vector3.new(-10.5, 0, 71), R = 3.0 }, -- campfire
}

local function rigSetDriverAttr(rig, player, driving)
	if player and player.Parent then
		player:SetAttribute(rig.attrName, driving == true)
	end
end

-- True when a rig's body or drill/bucket would overlap an unbroken mountain
-- block or a camp station at testCF. Blocks live in the grid, so this is only
-- a handful of table lookups around the rig instead of a physics query.
local function rigBlocked(testCF, def)
	local pos = testCF.Position
	local half = B * 0.5 -- blocks are 4-stud cubes: test their whole box, not just the centre
	local footX = def.FootHalfWidth + half
	local minY, maxY = def.FootMinY - half, def.FootMaxY + half
	local minZ, maxZ = def.FootFront - half, def.FootBack + half
	local minIx = math.max(-R, math.floor((pos.X - 18 - CX) / B))
	local maxIx = math.min(R, math.ceil((pos.X + 18 - CX) / B))
	local minIz = math.max(-R, math.floor((pos.Z - 18 - CZ) / B))
	local maxIz = math.min(R, math.ceil((pos.Z + 18 - CZ) / B))
	for ix = minIx, maxIx do
		for iz = minIz, maxIz do
			for k = 0, def.Layers - 1 do
				if gridAt(ix, iz, k) then
					local p = testCF:PointToObjectSpace(cellCenter(ix, iz, k))
					if
						p.X >= -footX
						and p.X <= footX
						and p.Y >= minY
						and p.Y <= maxY
						and p.Z >= minZ
						and p.Z <= maxZ
					then
						return true
					end
				end
			end
		end
	end

	-- Camp buildings and the campfire are solid to every rig as well.
	local nose = testCF:PointToWorldSpace(Vector3.new(0, 0, -6.0))
	for _, obstacle in ipairs(RIG_OBSTACLES) do
		local ox, oz = obstacle.Pos.X, obstacle.Pos.Z
		local dx, dz = pos.X - ox, pos.Z - oz
		if dx * dx + dz * dz < (obstacle.R + def.FootHalfWidth) ^ 2 then
			return true
		end
		dx, dz = nose.X - ox, nose.Z - oz
		if dx * dx + dz * dz < (obstacle.R + 2.8) ^ 2 then
			return true
		end
	end
	return false
end

-- One bite: every block whose cube overlaps the bite box in front of the rig
-- takes damage (up to DigMaxBlocks, nearest first). Blocks that break go
-- through breakBlock, so the driver gets the ore, Pass XP and contract
-- progress exactly like a pickaxe swing. Returns true if the rig bit anything.
local function rigBite(player, profile, testCF, def, damage)
	local pos = testCF.Position
	local half = B * 0.5 -- a block counts if its whole 4-stud cube overlaps the bite box
	local minX, maxX = def.BiteMinX - half, def.BiteMaxX + half
	local minY, maxY = def.BiteMinY - half, def.BiteMaxY + half
	local minZ, maxZ = def.BiteMinZ - half, def.BiteMaxZ + half
	local damage = damage or def.DigDamage
	local targets = {}
	local minIx = math.max(-R, math.floor((pos.X - 18 - CX) / B))
	local maxIx = math.min(R, math.ceil((pos.X + 18 - CX) / B))
	local minIz = math.max(-R, math.floor((pos.Z - 18 - CZ) / B))
	local maxIz = math.min(R, math.ceil((pos.Z + 18 - CZ) / B))
	for ix = minIx, maxIx do
		for iz = minIz, maxIz do
			for k = 0, def.Layers - 1 do
				local binfo = gridAt(ix, iz, k)
				if binfo then
					local p = testCF:PointToObjectSpace(cellCenter(ix, iz, k))
					if p.X >= minX and p.X <= maxX and p.Y >= minY and p.Y <= maxY and p.Z >= minZ and p.Z <= maxZ then
						table.insert(targets, binfo)
					end
				end
			end
		end
	end
	if #targets == 0 then
		return false
	end
	if #targets > def.DigMaxBlocks then
		local bitePoint = testCF:PointToWorldSpace(
			Vector3.new(0, (def.BiteMinY + def.BiteMaxY) * 0.5, (def.BiteMinZ + def.BiteMaxZ) * 0.5)
		)
		table.sort(targets, function(a, b)
			return (cellCenter(a.Ix, a.Iz, a.K) - bitePoint).Magnitude
				< (cellCenter(b.Ix, b.Iz, b.K) - bitePoint).Magnitude
		end)
		while #targets > def.DigMaxBlocks do
			table.remove(targets)
		end
	end

	local bagFull = false
	for _, binfo in ipairs(targets) do
		local wouldBreak = (binfo.Hp - damage) <= 0
		local free = bagCapacity(profile) - profile.BagCount
		if wouldBreak and free <= 0 then
			bagFull = true
		else
			binfo.Hp -= damage
			if binfo.Hp <= 0 then
				breakBlock(binfo, player, profile)
				if blocksRemaining <= 0 then
					break
				end
			else
				FXEvent:FireAllClients({
					Kind = "Hit",
					Position = cellCenter(binfo.Ix, binfo.Iz, binfo.K),
					Ore = binfo.Ore,
					Attacker = player,
					Ix = binfo.Ix,
					Iz = binfo.Iz,
					K = binfo.K,
					Hp = math.max(0, binfo.Hp),
					V = mountainVersion,
				})
			end
		end
	end
	-- v15: one batched terrain carve for every block the bite broke.
	flushCarveQueue()
	if bagFull then
		warnThrottled(player, "Backpack full! Drive back to the Ore Smelter to sell.", "warn", 1.6)
	end
	return true
end

-- Runs every Heartbeat. The driver's VehicleSeat input moves the rig: W/S
-- along the tracks, A/D turns it in place like a real tracked machine. With
-- biteMode "auto" the Excavator bites whenever it pushes forward; with
-- biteMode "held" the Giant Drill only bores while its trigger is held (the
-- client re-sends "drill" every half second, so a dropped input can never
-- leave the drill running on its own).
local function updateRig(deltaTime, rig, def, biteMode)
	local seat = rig.seat
	local humanoid = seat.Occupant
	local driverPlayer = nil
	if humanoid and humanoid.Parent then
		driverPlayer = Players:GetPlayerFromCharacter(humanoid.Parent)
	end
	if driverPlayer ~= rig.driverPlayer then
		if rig.driverPlayer then
			rigSetDriverAttr(rig, rig.driverPlayer, false)
		end
		rig.driverPlayer = driverPlayer
		rig.biteCooldown = 0
		rig.drillHeld = false
		rig.prompt.ActionText = driverPlayer and "Exit" or "Drive"
		if driverPlayer then
			rigSetDriverAttr(rig, driverPlayer, true)
		end
	end
	if not humanoid then
		return
	end

	local profile = driverPlayer and profiles[driverPlayer] or nil
	local allowed = profile ~= nil
		and profile.InRun == true
		and humanoid.Health > 0
		and (phase == "Running" or phase == "Starting")
	if not allowed then
		-- Only players in the current run can drive: politely hop anyone else out.
		-- (The driving attribute clears itself on the next beat, when the seat's
		-- Occupant has become nil and the change above runs.)
		rig.biteCooldown = 0
		humanoid.Sit = false
		return
	end
	if phase ~= "Running" then
		return -- seated during the 5-second countdown; the run has not begun yet
	end

	local dt = math.clamp(deltaTime, 0, 0.1)
	local throttle = math.clamp(tonumber(seat.ThrottleFloat) or 0, -1, 1)
	local steer = math.clamp(tonumber(seat.SteerFloat) or 0, -1, 1)
	if math.abs(throttle) < 0.08 then
		throttle = 0
	end
	if math.abs(steer) < 0.08 then
		steer = 0
	end

	-- Crystal skills: Rig Mechanic speeds the rig up; Titan Drill lets the
	-- Giant Drill bore without the trigger and makes it hit harder.
	local mechanic = skillLevel(profile, "RigMechanic")
	local speedScale = 1 + mechanic * Shared.skill("RigMechanic").Effect
	local titan = skillLevel(profile, "TitanDrill")
	-- Titan Drill only upgrades the Giant Drill truck, never the Excavator bucket.
	local drillDamage = def.DigDamage
	if biteMode == "held" then
		drillDamage = def.DigDamage * (1 + math.max(0, titan - 1) * Shared.skill("TitanDrill").Effect)
	end
	-- v13 random events boost every rig the same way they boost hand tools.
	if activeEventKey == "DeepCharge" then
		drillDamage = drillDamage * 2
	end

	local cf = rig.cf
	local finalCF = cf

	-- Tank steering: D / steer right turns the rig right (yaw decreases),
	-- A / steer left turns it left. Turning in place works with no throttle.
	if steer ~= 0 then
		local turned = cf * CFrame.Angles(0, -steer * math.rad(def.TurnSpeed) * dt, 0)
		if not rigBlocked(turned, def) then
			finalCF = turned
		end
	end

	-- W/S drives along the tracks. Unbroken blocks and camp stations stop it;
	-- the drill/bucket then chews through the blocks on its own timer.
	if throttle ~= 0 then
		local speed = (throttle > 0 and def.ForwardSpeed or def.ReverseSpeed) * speedScale
		local candidate = finalCF * CFrame.new(0, 0, -throttle * speed * dt)
		local p = candidate.Position
		local clamped =
			Vector3.new(math.clamp(p.X, def.MinX, def.MaxX), cf.Position.Y, math.clamp(p.Z, def.MinZ, def.MaxZ))
		candidate = CFrame.new(clamped) * (candidate - p)
		if not rigBlocked(candidate, def) then
			finalCF = candidate
		end
	end

	if finalCF ~= cf then
		rig.cf = finalCF
		rig.model:PivotTo(finalCF)
	end

	rig.biteCooldown = math.max(0, rig.biteCooldown - dt)
	local wantBite
	if biteMode == "held" then
		-- Half-manual drill: the trigger must be held right now (the client
		-- re-sends it every half second, so a stale "true" dies on its own)...
		local fresh = rig.drillHeld == true and os.clock() - (rig.drillHeldAt or 0) < 1.5
		-- ...unless Titan Drill is bought, which bores forever while driving.
		wantBite = fresh or (titan >= 1 and throttle > 0.08)
	else
		wantBite = throttle > 0.08
	end
	if wantBite and rig.biteCooldown <= 0 then
		if rigBite(driverPlayer, profile, finalCF, def, drillDamage) then
			rig.biteCooldown = def.DigCooldown * (activeEventKey == "SwiftSwing" and 0.5 or 1)
		end
	end
end

local function updateExcavator(deltaTime)
	if excavator then
		updateRig(deltaTime, excavator, Shared.Excavator, "auto")
	end
end

local function updateDrillRig(deltaTime)
	if drillRig then
		updateRig(deltaTime, drillRig, Shared.DrillRig, "held")
	end
end

local function updateMoleTank(deltaTime)
	if moleTank then
		updateRig(deltaTime, moleTank, Shared.MoleTank, "auto")
	end
end

-- Hops the current driver out beside the rig (used when a run ends and when
-- the driver presses EXIT / the prompt again).
local function ejectRig(rig)
	if not rig then
		return
	end
	local humanoid = rig.seat.Occupant
	if not humanoid then
		return
	end
	local player = nil
	if humanoid.Parent then
		player = Players:GetPlayerFromCharacter(humanoid.Parent)
	end
	local def = rig.def
	local exitCF = rig.cf * CFrame.new(def.ExitX, def.ExitLift, def.ExitZ)
	humanoid.Sit = false
	if player then
		teleportCharacter(player, exitCF)
		rigSetDriverAttr(rig, player, false)
	end
end

-- Parks a rig back in its bay (new run, Results, back to lobby).
local function resetRig(rig)
	if not rig then
		return
	end
	if rig.seat.Occupant then
		ejectRig(rig)
	end
	rig.cf = rig.parkCF
	rig.biteCooldown = 0
	rig.drillHeld = false
	rig.model:PivotTo(rig.parkCF)
end

ejectExcavator = function()
	ejectRig(excavator)
end
resetExcavator = function()
	resetRig(excavator)
end
ejectDrillRig = function()
	ejectRig(drillRig)
end
resetDrillRig = function()
	resetRig(drillRig)
end

ejectMoleTank = function()
	ejectRig(moleTank)
end

resetMoleTank = function()
	resetRig(moleTank)
end

local function tryEnterRig(player, rig)
	local profile = profiles[player]
	if not rig or not profile then
		return
	end
	if phase ~= "Running" and phase ~= "Starting" then
		notify(player, "The " .. rig.machineName .. " only drives during a mining run - pick a difficulty pad!", "info")
		return
	end
	if not profile.InRun then
		return
	end
	-- v13.3: every camp vehicle must be bought first (from the menu that opens
	-- when you press E at the rig).
	if not profile.Vehicles or profile.Vehicles[rig.vehicleKey] ~= true then
		notify(player, "The " .. rig.machineName .. " isn't yours yet - press E at it to see its price.", "warn")
		return
	end
	local seat = rig.seat
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local occupant = seat.Occupant
	if occupant == humanoid then
		-- Already in the cab: pressing E again hops you back out.
		ejectRig(rig)
		return
	end
	if occupant then
		notify(player, "Someone is already driving the " .. rig.machineName .. "!", "info")
		return
	end
	-- Pop the driver into the cab and sit them on the drive seat.
	teleportCharacter(player, seat.CFrame * CFrame.new(0, 3.0, 0))
	seat:Sit(humanoid)
	notify(player, rig.enterHint, "info")
end

-- v13.3: pressing E at a camp rig opens its menu (name, price, description,
-- Buy / Drive) instead of jumping straight into the cab. Globals on purpose:
-- the server chunk is at Luau's 200-local limit.
function openVehicleMenuFor(player, key)
	local profile = profiles[player]
	local rig = rigsByKey[key]
	if not profile or not rig then
		return
	end
	-- The menu can be opened any time you walk up to the bay, so the price and
	-- description are always readable. Driving still only works during a run.
	local humanoid = rig.seat.Occupant
	local character = player.Character
	local myHumanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and myHumanoid and humanoid == myHumanoid then
		-- Already sitting in this rig: E again hops out, like before.
		ejectRig(rig)
		return
	end
	OpenVehicleMenuEvent:FireClient(player, key)
end

function handleVehicleAction(player, action, key)
	local profile = profiles[player]
	local rig = rigsByKey[key]
	local def = type(key) == "string" and Shared.Vehicles[key] or nil
	if not profile or not rig or not def then
		return
	end
	if action == "buy" then
		profile.Vehicles = profile.Vehicles or {}
		if profile.Vehicles[key] == true then
			notify(player, def.Name .. " is already yours!", "info")
			return
		end
		-- The buyer must actually be standing at the rig (not a stale/forged call).
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position - rig.root.Position).Magnitude > 30 then
			notify(player, "Walk up to the " .. def.Name .. " to buy it.", "warn")
			return
		end
		if profile.Cash < def.Price then
			notify(
				player,
				string.format(
					"Need $%s Cash for the %s (you have $%s Cash).",
					formatNumber(def.Price),
					def.Name,
					formatNumber(profile.Cash)
				),
				"warn"
			)
			return
		end
		profile.Cash -= def.Price
		profile.Vehicles[key] = true
		updateStats(player, profile)
		saveProfile(player)
		notify(
			player,
			string.format(
				"%s bought for $%s Cash! Press E at it and choose DRIVE to hop in.",
				def.Name,
				formatNumber(def.Price)
			),
			"upgrade"
		)
		FXEvent:FireAllClients({
			Kind = "Upgrade",
			Position = rig.root.Position + Vector3.new(0, 6, 0),
			Color = def.Accent or Color3.fromRGB(255, 190, 80),
		})
		-- Re-send the menu so it flips to OWNED + DRIVE straight away.
		OpenVehicleMenuEvent:FireClient(player, key)
	elseif action == "drive" then
		tryEnterRig(player, rig)
	end
end

RunService.Heartbeat:Connect(function(deltaTime)
	updateExcavator(deltaTime)
	updateDrillRig(deltaTime)
	updateMoleTank(deltaTime)
end)

-- ===========================================================================
-- Prompts
--
-- Every prompt lives inside the World folder, so they are all re-connected
-- whenever the valley is rebuilt for another mountain (v11).
-- ===========================================================================

bindWorldEvents = function()
	-- v13.3: E at any camp rig opens its menu (price + description + Buy, or
	-- Drive once owned) instead of hopping straight into the cab.
	if excavator and excavator.prompt then
		excavator.prompt.Triggered:Connect(function(player)
			openVehicleMenuFor(player, "Excavator")
		end)
	end
	if drillRig and drillRig.prompt then
		drillRig.prompt.Triggered:Connect(function(player)
			openVehicleMenuFor(player, "DrillRig")
		end)
	end
	if moleTank and moleTank.prompt then
		moleTank.prompt.Triggered:Connect(function(player)
			openVehicleMenuFor(player, "MoleTank")
		end)
	end

	stationPrompts.Smelter.Triggered:Connect(function(player)
		local profile = profiles[player]
		if not profile then
			return
		end
		if phase ~= "Running" or not profile.InRun then
			notify(player, "The Smelter only runs during a mining run.", "warn")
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

	if lobbyWorkshopPrompt then
		lobbyWorkshopPrompt.Triggered:Connect(function(player)
			if not profiles[player] then
				return
			end
			if not playerInLobby(player) then
				notify(player, "The Pickaxe Workshop is only available in the lobby.", "warn")
				return
			end
			OpenPickaxeMenuEvent:FireClient(player)
		end)
	end

	-- v13.4: E at the "How to play" kiosk tells the client to open the help card.
	if lobbyHelpPrompt then
		lobbyHelpPrompt.Triggered:Connect(function(player)
			if profiles[player] then
				OpenHelpEvent:FireClient(player)
			end
		end)
	end

	if skillShrinePrompt then
		skillShrinePrompt.Triggered:Connect(function(player)
			if not profiles[player] then
				return
			end
			if not playerInLobby(player) then
				notify(player, "The Crystal Skill Tree is only available in the lobby.", "warn")
				return
			end
			OpenSkillMenuEvent:FireClient(player)
		end)
	end

	for key, prompt in pairs(difficultyPrompts) do
		prompt.Triggered:Connect(function(player)
			if profiles[player] then
				startRun(player, key)
			end
		end)
	end

	for key, ped in pairs(mountainPedestals) do
		if ped.prompt then
			ped.prompt.Triggered:Connect(function(player)
				if setSelectedMountain then
					setSelectedMountain(player, key)
				end
			end)
		end
	end
end

bindWorldEvents()

-- ===========================================================================
-- Remotes
-- ===========================================================================

MineEvent.OnServerEvent:Connect(function(player, ix, iz, k, hitPos)
	onMine(player, ix, iz, k, hitPos)
end)

CaseRollEvent.OnServerEvent:Connect(function(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if phase ~= "Lobby" and phase ~= "Results" then
		notify(player, "The Mystery Case only works in the lobby.", "warn")
		return
	end
	if not caseInside[player] then
		notify(player, "Step into the glowing circle to use the Mystery Case.", "warn")
		return
	end
	local now = os.clock()
	if now - (lastRoll[player] or 0) < 0.5 then
		return
	end
	local cost = Shared.Case.RollCost
	if profile.Cash < cost then
		notify(player, string.format("Need $%d Cash to roll the case (you have $%d Cash).", cost, profile.Cash), "warn")
		return
	end

	lastRoll[player] = now
	profile.Cash -= cost
	local reward = pickCaseReward()
	if reward.Kind == "cash" then
		profile.Cash += reward.Amount
	elseif reward.Kind == "charm" then
		profile.Charms = math.min(99, (profile.Charms or 0) + reward.Amount)
	elseif reward.Kind == "time" then
		-- Each Time Boost is one +60s boost for the next run the player starts.
		profile.TimeBoosts = math.min(99, (profile.TimeBoosts or 0) + 1)
	end
	updateStats(player, profile)
	saveProfile(player)

	CaseResultEvent:FireClient(player, {
		Key = reward.Key,
		Name = reward.Name,
		Kind = reward.Kind,
		Amount = reward.Amount,
		Blurb = reward.Blurb,
		Color = reward.Color,
		Cash = profile.Cash,
		Charms = profile.Charms,
		TimeBoosts = profile.TimeBoosts,
	})
	FXEvent:FireAllClients({
		Kind = "CaseBurst",
		Position = Shared.Lobby.Case + Vector3.new(0, 4, 0),
		Color = reward.Color,
	})
end)

ReturnToLobbyEvent.OnServerEvent:Connect(function(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if phase == "Results" and profile.InRun then
		profile.Returned = true
		teleportToLobby(player)
		if allReturned() then
			finishResults()
		end
	end
end)

-- v15: HUD "Return to camp" / "Unstuck" button. Warps the player back to the
-- camp path during a run, with a 25-second cooldown per player.
local RETURN_CAMP_COOLDOWN = 25
ReturnToCampEvent.OnServerEvent:Connect(function(player)
	if phase ~= "Running" then
		return
	end
	local profile = profiles[player]
	if not profile or not profile.InRun then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	local last = returnCampAt[player]
	if last and now - last < RETURN_CAMP_COOLDOWN then
		local left = math.ceil(RETURN_CAMP_COOLDOWN - (now - last))
		notify(player, string.format("Return to camp is recharging - %ds left.", left), "warn")
		return
	end
	returnCampAt[player] = now
	if humanoid.Sit then
		-- Hop cleanly out of any rig cab first (also clears the driver flag).
		ejectExcavator()
		ejectDrillRig()
		ejectMoleTank()
		humanoid.Sit = false
	end
	local campPos = Shared.Locations.Spawn + Vector3.new(0, 4, -7)
	teleportCharacter(player, CFrame.lookAt(campPos, campPos + Vector3.new(0, 0, -10)))
	root.AssemblyLinearVelocity = Vector3.zero
	notify(player, "Returned to camp!", "info")
end)

PickaxeActionEvent.OnServerEvent:Connect(function(player, action, tierIndex)
	handlePickaxeAction(player, action, tierIndex)
end)

-- v13.3: Buy / Drive buttons in the vehicle menu.
VehicleActionEvent.OnServerEvent:Connect(function(player, action, key)
	if action == "buy" or action == "drive" then
		handleVehicleAction(player, action, key)
	end
end)

-- v13.3: Select buttons in the lobby-only Mountains side menu.
MountainActionEvent.OnServerEvent:Connect(function(player, action, key)
	if action == "select" and type(key) == "string" then
		if profiles[player] and setSelectedMountain then
			setSelectedMountain(player, key)
		end
	end
end)

ProgressionActionEvent.OnServerEvent:Connect(function(player, action, arg)
	local profile = profiles[player]
	if not profile then
		return
	end
	if action == "sync" then
		pushProgression(player, profile)
	elseif action == "claim_daily" then
		claimDaily(player, profile)
	elseif action == "claim_pass" then
		claimPassTier(player, profile, arg)
	elseif action == "claim_pass_all" then
		claimAllPass(player, profile)
	elseif action == "claim_quest" then
		claimContract(player, profile, arg)
	end
end)

ExcavatorActionEvent.OnServerEvent:Connect(function(player, action)
	if action ~= "exit" then
		return
	end
	local rig = excavator
	if not rig then
		return
	end
	local humanoid = rig.seat.Occupant
	local character = player.Character
	if humanoid and character and humanoid.Parent == character then
		ejectExcavator()
	end
end)

DrillRigActionEvent.OnServerEvent:Connect(function(player, action, held)
	local rig = drillRig
	if not rig then
		return
	end
	local humanoid = rig.seat.Occupant
	local character = player.Character
	if not (humanoid and character and humanoid.Parent == character) then
		return
	end
	if action == "exit" then
		ejectDrillRig()
	elseif action == "drill" then
		-- Half-manual drill trigger. The client re-sends "drill", true every
		-- half second while held and "drill", false on release, so a stuck or
		-- spoofed "true" expires on its own inside updateRig.
		if phase ~= "Running" then
			return
		end
		rig.drillHeld = held == true
		rig.drillHeldAt = os.clock()
	end
end)

MoleTankActionEvent.OnServerEvent:Connect(function(player, action)
	if action ~= "exit" then
		return
	end
	local rig = moleTank
	if not rig then
		return
	end
	local humanoid = rig.seat.Occupant
	local character = player.Character
	if humanoid and character and humanoid.Parent == character then
		ejectMoleTank()
	end
end)

SkillActionEvent.OnServerEvent:Connect(function(player, action, key)
	local profile = profiles[player]
	if not profile then
		return
	end
	if action == "sync" then
		updateStats(player, profile)
		return
	end
	if action ~= "upgrade" then
		return
	end
	if not playerInLobby(player) then
		notify(player, "The Crystal Skill Tree is only available in the lobby.", "warn")
		return
	end
	local def = Shared.skill(key)
	if not def then
		return
	end
	local level = skillLevel(profile, key)
	local nextLevel = level + 1
	if nextLevel > Shared.SkillMaxLevel then
		notify(player, string.format("%s is already maxed out!", def.Name), "info")
		return
	end
	local cost = Shared.skillCost(key, nextLevel)
	if not cost then
		return
	end
	if (profile.Crystals or 0) < cost then
		notify(
			player,
			string.format(
				"Need %d Crystals for %s %s (you have %d).",
				cost,
				def.Name,
				Shared.roman(nextLevel),
				profile.Crystals or 0
			),
			"warn"
		)
		return
	end

	profile.Crystals -= cost
	profile.Skills[key] = nextLevel
	-- Immediate effects: boots take effect right away; the pickaxe tool's
	-- swing/damage attributes are refreshed to match.
	applyBoots(player, profile)
	givePickaxe(player, profile, false)
	saveProfile(player)
	updateStats(player, profile)
	celebrate(player, def.IconColor, string.format("%s %s!", string.upper(def.Name), Shared.roman(nextLevel)))
	notify(player, string.format("Skill upgraded: %s %s!", def.Name, Shared.roman(nextLevel)), "upgrade")
end)

-- ===========================================================================
-- Player lifecycle
-- ===========================================================================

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
		giveAllTools(player, profile, true)

		-- SpawnLocation lives in the lobby; move the character to the arena
		-- camp whenever a run is starting or running.
		if (phase == "Starting" or phase == "Running") and profile.InRun then
			teleportCharacter(player, ARENA_SPAWN_CF)
		else
			teleportCharacter(player, LOBBY_SPAWN_CF)
		end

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

	-- v11: the lobby's chosen mountain is the server-wide pick for the next
	-- run. Fresh joiners see it; if it is still locked for them, their runs
	-- fall back to Verdant Peak until they unlock it.
	if Shared.isMountainUnlocked(profile, selectedMountainKey) then
		profile.SelectedMountain = selectedMountainKey
	else
		profile.SelectedMountain = "Verdant"
		local lockedDef = Shared.mountain(selectedMountainKey)
		if lockedDef and selectedMountainKey ~= "Verdant" then
			local prev = Shared.mountain(lockedDef.UnlockAfter)
			task.delay(3, function()
				if player.Parent and profiles[player] == profile then
					notify(
						player,
						string.format(
							"The lobby is set to %s. It opens once you reach %s and break its Mountain Heart - until then you dig Verdant Peak.",
							lockedDef.Name,
							prev and prev.Name or "the earlier mountain"
						),
						"info"
					)
				end
			end)
		end
	end

	-- Joining mid-run puts you straight into the action; otherwise you start
	-- in the lobby.
	if phase == "Starting" or phase == "Running" then
		preparePlayerForRun(player, profile)
	else
		clearRunFields(profile)
		profile.Returned = true
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local cashValue = Instance.new("IntValue")
	cashValue.Name = "Cash"
	cashValue.Value = profile.Cash
	cashValue.Parent = leaderstats

	local coinsValue = Instance.new("IntValue")
	coinsValue.Name = "Coins"
	coinsValue.Value = profile.RunCoins
	coinsValue.Parent = leaderstats

	local ore = Instance.new("IntValue")
	ore.Name = "Ore"
	ore.Value = profile.BagCount
	ore.Parent = leaderstats

	local summits = Instance.new("IntValue")
	summits.Name = "Summits"
	summits.Value = profile.Summits
	summits.Parent = leaderstats

	local crystals = Instance.new("IntValue")
	crystals.Name = "Crystals"
	crystals.Value = profile.Crystals or 0
	crystals.Parent = leaderstats

	updateStats(player, profile)
	pushProgression(player, profile)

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
		-- Leaving mid-run: bank any unspent mountain Coins as lobby Cash.
		if profile.RunCoins and profile.RunCoins > 0 then
			profile.Cash += profile.RunCoins
			profile.RunCoins = 0
		end
		saveProfile(player)
	end
	profiles[player] = nil
	loading[player] = nil
	lastMine[player] = nil
	lastWarn[player] = nil
	lastRoll[player] = nil
	caseInside[player] = nil
	returnCampAt[player] = nil
	updateCaseLid()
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

-- Run timer, phase transitions, smelter smoke, auto-sell, summit claims and
-- the lobby case circle all run from this one 0.2s heartbeat.
task.spawn(function()
	while true do
		task.wait(0.2)
		local now = os.clock()

		if phase == "Starting" then
			if startEndsAt > 0 then
				ReplicatedStorage:SetAttribute("TimeLeft", math.max(0, math.ceil(startEndsAt - now)))
				if now >= startEndsAt then
					beginRunning()
				end
			end
		elseif phase == "Running" then
			local left = math.max(0, runEndsAt - now)
			ReplicatedStorage:SetAttribute("TimeLeft", math.ceil(left))
			if left <= 0 then
				endRun("time")
			else
				-- v13 random events: fire the next one when its countdown ends.
				if activeEventKey and now >= activeEventEndsAt then
					endRandomEvent()
				elseif not activeEventKey and nextEventAt > 0 and now >= nextEventAt then
					startRandomEvent()
				end
				updateEventAttributes()
			end
		elseif phase == "Results" then
			if now >= resultsEndsAt or allReturned() then
				finishResults()
			end
		end

		-- Smelter smoke settles back to its idle wisp after a sale.
		if smelterFx and smelterFx.smeltUntil > 0 and now >= smelterFx.smeltUntil then
			smelterFx.smeltUntil = 0
			smelterFx.smoke.Rate = 2
			smelterFx.fireLight.Brightness = 3
			smelterFx.fireLight.Range = 20
		end

		local smelterPos = Shared.Locations.Smelter
		local summitLoc = summitPoint()
		local summitTop = Peak * B
		local casePos = Shared.Lobby.Case
		local caseRadius = Shared.Lobby.CaseRadius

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

					if phase == "Running" and profile.InRun then
						if
							profile.BagCount > 0
							and inXZRadius(position, smelterPos, Config.SellRadius)
							and math.abs(position.Y - smelterPos.Y) < 14
						then
							sellOre(player, profile)
						end

						if
							profile.SummitRun ~= currentRun
							and position.Y >= summitTop - 1.5
							and inXZRadius(position, summitLoc, Config.SummitRadius)
						then
							claimSummit(player, profile)
						end
					end

					local canUseCase = phase == "Lobby" or phase == "Results"
					local inside = canUseCase
						and inXZRadius(position, casePos, caseRadius)
						and math.abs(position.Y - casePos.Y) < 8
					if inside and not caseInside[player] then
						caseInside[player] = true
						CaseOpenEvent:FireClient(player)
						updateCaseLid()
					elseif not inside and caseInside[player] then
						caseInside[player] = nil
						CaseCloseEvent:FireClient(player)
						updateCaseLid()
					end
				end
			end
		end

		updateLobbyBoard(false)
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
