--[[
	Shared - configuration and content tables used by both the server and the client.

	Everything about ores, pickaxes, backpacks, boots, run difficulties, the
	lobby Mystery Case and world locations lives here, so balancing the game
	only means editing this one file.
]]

local Shared = {}

Shared.Config = {
	-- Debug toggle: when true the world builds a tiny 4-block pile instead of
	-- the full mountain. Keep false for the real game.
	SkipMountain = false,
	BlockSize = 4, -- v14: one block = one 4x4x4 smooth-terrain voxel
	GridRadius = 21, -- v15.1: columns span -21..21 (a 43 x 43 footprint, clipped to a circle)
	PeakHeight = 37, -- v15.1: blocks tall; 37 * 4 = 148 studs above the valley floor
	CenterX = 2, -- odd multiple of 2 so every block lines up with 4-stud terrain voxels
	CenterZ = -34, -- v15.1: keeps the mountain's front edge at z = 52, just past the trail
	Reach = 20, -- how far from your character a block can be mined
	SellRadius = 15, -- walk this close to the smelter (covers the camp path) and ore sells automatically
	SummitRadius = 10.5,
	SummitReward = 150,
	ClearBonus = 500,
	SaveInterval = 45,
	HeartLayer = 20, -- v15.1: layer where the Mountain Heart hides in the central column
	StartCountdown = 5, -- seconds between choosing a difficulty and the timer starting
	ResultsDuration = 12, -- seconds the results screen stays before auto-returning to the lobby
	-- Hardness climbs as you go higher up the mountain or deeper into it.
	-- Extra HP = round(elevation * HeightHardnessBonus + depth * DepthHardnessBonus),
	-- where elevation is 0 at the bottom layer and 1 at the top (summit), and
	-- depth is the number of blocks down from that column's surface.
	HeightHardnessBonus = 12, -- a summit surface Stone block has 4 + 12 = 16 HP
	DepthHardnessBonus = 0.6, -- a bottom-layer block 36 deep has 4 + 22 = 26 HP
}

-- Where the arena camp buildings and the summit sit. The server builds them
-- here and the client uses the same points to show camp hints.
Shared.Locations = {
	Spawn = Vector3.new(0, 4.5, 93),
	Smelter = Vector3.new(14, 0, 80),
	Forge = Vector3.new(-14, 0, 80),
	Backpacks = Vector3.new(-24, 0, 92),
	Boots = Vector3.new(24, 0, 92),
	Summit = Vector3.new(2, 151, -34), -- Verdant summit marker (Peak * 4 + 3; v15.1: 37 * 4 + 3)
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

-- ===========================================================================
-- Mountains (v11)
--
-- Four progressively larger, taller, tougher and more rewarding mountains.
-- Each has its own colours, materials, sky, valley and scenery. Later
-- mountains unlock by reaching the previous mountain's summit AND breaking
-- its Mountain Heart. Their ores sell for a PayoutMultiplier, cost more hits
-- per block (HardnessMultiplier) and hide a unique Relic discovery.
-- ===========================================================================
Shared.Mountains = {
	Verdant = {
		Key = "Verdant",
		Name = "Verdant Peak",
		ShortName = "Verdant",
		Order = 1,
		GridRadius = 21, -- v15.1: 43 x 43 footprint (was 18 / 37 x 37)
		PeakHeight = 37, -- v15.1: 148 studs tall (was 32 / 128 studs)
		CenterZ = -34, -- front edge: CenterZ + GridRadius * BlockSize + BlockSize / 2 = 52
		HeartLayer = 20,
		Tagline = "Mossy pines and rich stone - where every miner starts.",
		UnlockText = "Open to everyone",
		LockText = "Always open",
		UnlockAfter = nil,
		HardnessMultiplier = 1.0,
		PayoutMultiplier = 1.0,
		SummitReward = 150,
		ClearBonus = 500,
		HeartValue = 1500,
		Accent = Color3.fromRGB(120, 235, 150),
		FlagColor = Color3.fromRGB(255, 150, 56),
		PennantColor = Color3.fromRGB(110, 225, 255),
		-- Terrain palette
		StoneColor = Color3.fromRGB(126, 132, 142),
		RockMaterial = Enum.Material.Rock,
		CapElevation = 0.8,
		CapColor = Color3.fromRGB(236, 242, 250),
		CapMaterial = Enum.Material.Snow,
		DirtColor = Color3.fromRGB(112, 82, 54),
		DirtMaterial = Enum.Material.Ground,
		DirtTopColor = Color3.fromRGB(88, 140, 70),
		DirtTopMaterial = Enum.Material.Grass,
		LavaVeins = false,
		-- Ore probabilities: Base + Elev*elevation + Depth*depthNorm
		-- + RadialDepth*radial*depthNorm + RadialElev*radial*depthNorm*elevation.
		Ores = {
			{ Key = "Coal", Base = 0.06, Elev = 0.045, Depth = 0.04, RadialDepth = 0, RadialElev = 0 },
			{ Key = "Iron", Base = 0.028, Elev = 0.05, Depth = 0.04, RadialDepth = 0.02, RadialElev = 0 },
			{ Key = "Gold", Base = 0.006, Elev = 0.025, Depth = 0.026, RadialDepth = 0, RadialElev = 0.03 },
			{ Key = "Amethyst", Base = 0.0016, Elev = 0.009, Depth = 0.009, RadialDepth = 0, RadialElev = 0.017 },
			{ Key = "Diamond", Base = 0.0004, Elev = 0.0018, Depth = 0.002, RadialDepth = 0.008, RadialElev = 0 },
			{
				Key = "Crystal",
				Base = 0.006,
				Elev = 0.012,
				Depth = 0.014,
				RadialDepth = 0.02,
				RadialElev = 0,
				MinDepth = 1,
			},
		},
		Relic = nil,
		UnlockTool = nil,
		UnlockEquipment = nil,
		Lighting = {
			ClockTime = 15.4,
			Latitude = 36,
			Brightness = 2.9,
			Ambient = Color3.fromRGB(84, 96, 124),
			OutdoorAmbient = Color3.fromRGB(150, 160, 178),
			DiffuseScale = 0.6,
			SpecularScale = 0.75,
			ShadowSoftness = 0.22,
			ShadowColor = Color3.fromRGB(104, 116, 150),
			Exposure = 0.22,
			AtmoDensity = 0.3,
			AtmoOffset = 0.18,
			AtmoColor = Color3.fromRGB(214, 226, 244),
			AtmoDecay = Color3.fromRGB(104, 128, 172),
			AtmoGlare = 0.32,
			AtmoHaze = 1.35,
			BloomIntensity = 0.62,
			BloomSize = 30,
			BloomThreshold = 0.85,
			GradeBrightness = 0.05,
			GradeContrast = 0.16,
			GradeSaturation = 0.34,
			GradeTint = Color3.fromRGB(255, 250, 240),
			RaysIntensity = 0.11,
			RaysSpread = 0.9,
		},
		Environment = {
			FloorColor = Color3.fromRGB(108, 158, 78),
			FloorMaterial = Enum.Material.Grass,
			ArenaColor = Color3.fromRGB(94, 150, 72),
			ArenaMaterial = Enum.Material.LeafyGrass,
			CampColor = Color3.fromRGB(122, 102, 74),
			StreamColor = Color3.fromRGB(84, 170, 224),
			StreamMaterial = Enum.Material.Water,
			StreamTransparency = 0.22,
			BankColor = Color3.fromRGB(128, 124, 112),
			BankMaterial = Enum.Material.Pebble,
			ReedColor = Color3.fromRGB(72, 128, 70),
			StreamStoneColor = Color3.fromRGB(132, 132, 138),
			HillColor = Color3.fromRGB(84, 132, 70),
			HillMaterial = Enum.Material.Grass,
		},
	},
	Crimson = {
		Key = "Crimson",
		Name = "Crimson Mesa",
		ShortName = "Crimson",
		Order = 2,
		GridRadius = 23, -- v15.1: 47 x 47 footprint (was 20 / 41 x 41)
		PeakHeight = 40, -- v15.1: 160 studs tall (was 35 / 140 studs)
		CenterZ = -42, -- front edge: CenterZ + GridRadius * BlockSize + BlockSize / 2 = 52
		HeartLayer = 21,
		Tagline = "Red sandstone towers above an oasis at sunset.",
		UnlockText = "Reach the Verdant Peak summit and break its Mountain Heart",
		LockText = "Needs Verdant Peak summit + Heart",
		UnlockAfter = "Verdant",
		HardnessMultiplier = 1.2,
		PayoutMultiplier = 1.5,
		SummitReward = 250,
		ClearBonus = 800,
		HeartValue = 2250,
		Accent = Color3.fromRGB(255, 146, 86),
		FlagColor = Color3.fromRGB(226, 78, 58),
		PennantColor = Color3.fromRGB(255, 206, 112),
		StoneColor = Color3.fromRGB(168, 94, 68),
		RockMaterial = Enum.Material.Sandstone,
		CapElevation = 0.76,
		CapColor = Color3.fromRGB(240, 182, 108),
		CapMaterial = Enum.Material.Sandstone,
		DirtColor = Color3.fromRGB(146, 88, 58),
		DirtMaterial = Enum.Material.Sand,
		DirtTopColor = Color3.fromRGB(218, 154, 94),
		DirtTopMaterial = Enum.Material.Sandstone,
		LavaVeins = false,
		Ores = {
			{ Key = "Coal", Base = 0.05, Elev = 0.03, Depth = 0.03, RadialDepth = 0, RadialElev = 0 },
			{ Key = "Iron", Base = 0.03, Elev = 0.045, Depth = 0.04, RadialDepth = 0.02, RadialElev = 0 },
			{ Key = "Copper", Base = 0.025, Elev = 0.055, Depth = 0.05, RadialDepth = 0.03, RadialElev = 0.035 },
			{ Key = "Gold", Base = 0.012, Elev = 0.035, Depth = 0.03, RadialDepth = 0.015, RadialElev = 0.035 },
			{ Key = "Amethyst", Base = 0.003, Elev = 0.012, Depth = 0.012, RadialDepth = 0, RadialElev = 0.02 },
			{ Key = "Diamond", Base = 0.001, Elev = 0.003, Depth = 0.003, RadialDepth = 0.008, RadialElev = 0 },
			{
				Key = "Crystal",
				Base = 0.007,
				Elev = 0.014,
				Depth = 0.016,
				RadialDepth = 0.022,
				RadialElev = 0,
				MinDepth = 1,
			},
		},
		Relic = {
			Key = "Sunstone",
			Name = "Sunstone Relic",
			Blurb = "A warm amber relic buried in the mesa.",
			Crystals = 12,
			Coins = 450,
			Color = Color3.fromRGB(255, 150, 82),
			IconColor = Color3.fromRGB(255, 194, 104),
		},
		UnlockTool = "QuakeHammer",
		UnlockEquipment = nil,
		Lighting = {
			ClockTime = 17.45,
			Latitude = 25,
			Brightness = 2.7,
			Ambient = Color3.fromRGB(118, 82, 74),
			OutdoorAmbient = Color3.fromRGB(192, 130, 102),
			DiffuseScale = 0.62,
			SpecularScale = 0.7,
			ShadowSoftness = 0.25,
			ShadowColor = Color3.fromRGB(118, 64, 58),
			Exposure = 0.18,
			AtmoDensity = 0.38,
			AtmoOffset = 0.2,
			AtmoColor = Color3.fromRGB(248, 194, 148),
			AtmoDecay = Color3.fromRGB(156, 88, 82),
			AtmoGlare = 0.5,
			AtmoHaze = 1.55,
			BloomIntensity = 0.7,
			BloomSize = 32,
			BloomThreshold = 0.83,
			GradeBrightness = 0.04,
			GradeContrast = 0.2,
			GradeSaturation = 0.38,
			GradeTint = Color3.fromRGB(255, 234, 210),
			RaysIntensity = 0.2,
			RaysSpread = 1.15,
		},
		Environment = {
			FloorColor = Color3.fromRGB(198, 128, 84),
			FloorMaterial = Enum.Material.Sand,
			ArenaColor = Color3.fromRGB(160, 92, 62),
			ArenaMaterial = Enum.Material.Sandstone,
			CampColor = Color3.fromRGB(134, 86, 58),
			StreamColor = Color3.fromRGB(70, 168, 206),
			StreamMaterial = Enum.Material.Water,
			StreamTransparency = 0.22,
			BankColor = Color3.fromRGB(124, 84, 64),
			BankMaterial = Enum.Material.Sandstone,
			ReedColor = Color3.fromRGB(158, 150, 84),
			StreamStoneColor = Color3.fromRGB(146, 104, 82),
			HillColor = Color3.fromRGB(168, 100, 72),
			HillMaterial = Enum.Material.Sandstone,
		},
	},
	Frostspire = {
		Key = "Frostspire",
		Name = "Frostspire",
		ShortName = "Frostspire",
		Order = 3,
		GridRadius = 24, -- v15.1: 49 x 49 footprint (was 21 / 43 x 43)
		PeakHeight = 44, -- v15.1: 176 studs tall (was 38 / 152 studs)
		CenterZ = -46, -- front edge: CenterZ + GridRadius * BlockSize + BlockSize / 2 = 52
		HeartLayer = 23,
		Tagline = "A frozen glacier peak under a pale aurora sky.",
		UnlockText = "Reach the Crimson Mesa summit and break its Mountain Heart",
		LockText = "Needs Crimson Mesa summit + Heart",
		UnlockAfter = "Crimson",
		HardnessMultiplier = 1.45,
		PayoutMultiplier = 2.0,
		SummitReward = 400,
		ClearBonus = 1200,
		HeartValue = 3000,
		Accent = Color3.fromRGB(150, 222, 255),
		FlagColor = Color3.fromRGB(120, 196, 255),
		PennantColor = Color3.fromRGB(170, 255, 228),
		StoneColor = Color3.fromRGB(126, 160, 196),
		RockMaterial = Enum.Material.Ice,
		CapElevation = 0.42,
		CapColor = Color3.fromRGB(238, 246, 255),
		CapMaterial = Enum.Material.Snow,
		DirtColor = Color3.fromRGB(136, 156, 180),
		DirtMaterial = Enum.Material.Ice,
		DirtTopColor = Color3.fromRGB(232, 244, 255),
		DirtTopMaterial = Enum.Material.Snow,
		LavaVeins = false,
		Ores = {
			{ Key = "Coal", Base = 0.04, Elev = 0.025, Depth = 0.03, RadialDepth = 0, RadialElev = 0 },
			{ Key = "Iron", Base = 0.03, Elev = 0.04, Depth = 0.04, RadialDepth = 0.02, RadialElev = 0 },
			{ Key = "Silver", Base = 0.02, Elev = 0.05, Depth = 0.045, RadialDepth = 0.03, RadialElev = 0.03 },
			{ Key = "Gold", Base = 0.01, Elev = 0.03, Depth = 0.028, RadialDepth = 0.015, RadialElev = 0.03 },
			{ Key = "Amethyst", Base = 0.003, Elev = 0.011, Depth = 0.012, RadialDepth = 0, RadialElev = 0.02 },
			{ Key = "Diamond", Base = 0.001, Elev = 0.004, Depth = 0.003, RadialDepth = 0.01, RadialElev = 0 },
			{
				Key = "Crystal",
				Base = 0.008,
				Elev = 0.016,
				Depth = 0.018,
				RadialDepth = 0.026,
				RadialElev = 0,
				MinDepth = 1,
			},
		},
		Relic = {
			Key = "AuroraShard",
			Name = "Aurora Shard",
			Blurb = "A frozen shard humming with aurora light.",
			Crystals = 18,
			Coins = 750,
			Color = Color3.fromRGB(130, 206, 255),
			IconColor = Color3.fromRGB(178, 240, 255),
		},
		UnlockTool = "FrostLaser",
		UnlockEquipment = nil,
		Lighting = {
			ClockTime = 8.6,
			Latitude = 64,
			Brightness = 3.0,
			Ambient = Color3.fromRGB(110, 142, 180),
			OutdoorAmbient = Color3.fromRGB(186, 214, 238),
			DiffuseScale = 0.62,
			SpecularScale = 0.82,
			ShadowSoftness = 0.2,
			ShadowColor = Color3.fromRGB(86, 112, 160),
			Exposure = 0.24,
			AtmoDensity = 0.22,
			AtmoOffset = 0.16,
			AtmoColor = Color3.fromRGB(188, 224, 252),
			AtmoDecay = Color3.fromRGB(104, 146, 206),
			AtmoGlare = 0.46,
			AtmoHaze = 1.1,
			BloomIntensity = 0.72,
			BloomSize = 30,
			BloomThreshold = 0.84,
			GradeBrightness = 0.06,
			GradeContrast = 0.14,
			GradeSaturation = 0.22,
			GradeTint = Color3.fromRGB(228, 244, 255),
			RaysIntensity = 0.16,
			RaysSpread = 0.95,
		},
		Environment = {
			FloorColor = Color3.fromRGB(214, 230, 246),
			FloorMaterial = Enum.Material.Snow,
			ArenaColor = Color3.fromRGB(170, 200, 228),
			ArenaMaterial = Enum.Material.Ice,
			CampColor = Color3.fromRGB(142, 164, 188),
			StreamColor = Color3.fromRGB(126, 196, 235),
			StreamMaterial = Enum.Material.Ice,
			StreamTransparency = 0.12,
			BankColor = Color3.fromRGB(176, 196, 218),
			BankMaterial = Enum.Material.Ice,
			ReedColor = nil,
			StreamStoneColor = Color3.fromRGB(150, 170, 196),
			HillColor = Color3.fromRGB(176, 202, 228),
			HillMaterial = Enum.Material.Snow,
		},
	},
	Emberforge = {
		Key = "Emberforge",
		Name = "Emberforge",
		ShortName = "Emberforge",
		Order = 4,
		GridRadius = 25, -- v15.1: 51 x 51 footprint (was 22 / 45 x 45)
		PeakHeight = 47, -- v15.1: 188 studs tall (was 41 / 164 studs)
		CenterZ = -50, -- front edge: CenterZ + GridRadius * BlockSize + BlockSize / 2 = 52
		HeartLayer = 25,
		Tagline = "A volcanic fortress of obsidian with rivers of fire.",
		UnlockText = "Reach the Frostspire summit and break its Mountain Heart",
		LockText = "Needs Frostspire summit + Heart",
		UnlockAfter = "Frostspire",
		HardnessMultiplier = 1.75,
		PayoutMultiplier = 2.75,
		SummitReward = 600,
		ClearBonus = 1800,
		HeartValue = 4125,
		Accent = Color3.fromRGB(255, 116, 74),
		FlagColor = Color3.fromRGB(255, 108, 58),
		PennantColor = Color3.fromRGB(255, 210, 96),
		StoneColor = Color3.fromRGB(64, 50, 62),
		RockMaterial = Enum.Material.Basalt,
		CapElevation = 2.0,
		CapColor = Color3.fromRGB(255, 116, 74),
		CapMaterial = Enum.Material.CrackedLava,
		DirtColor = Color3.fromRGB(78, 64, 66),
		DirtMaterial = Enum.Material.Basalt,
		DirtTopColor = Color3.fromRGB(106, 76, 72),
		DirtTopMaterial = Enum.Material.Basalt,
		LavaVeins = true,
		Ores = {
			{ Key = "Coal", Base = 0.035, Elev = 0.025, Depth = 0.025, RadialDepth = 0, RadialElev = 0 },
			{ Key = "Iron", Base = 0.025, Elev = 0.035, Depth = 0.035, RadialDepth = 0.018, RadialElev = 0 },
			{ Key = "Gold", Base = 0.012, Elev = 0.028, Depth = 0.03, RadialDepth = 0.015, RadialElev = 0.025 },
			{ Key = "Silver", Base = 0.012, Elev = 0.025, Depth = 0.025, RadialDepth = 0.02, RadialElev = 0.02 },
			{ Key = "Obsidian", Base = 0.025, Elev = 0.06, Depth = 0.055, RadialDepth = 0.035, RadialElev = 0.04 },
			{ Key = "Amethyst", Base = 0.006, Elev = 0.014, Depth = 0.014, RadialDepth = 0, RadialElev = 0.022 },
			{ Key = "Diamond", Base = 0.002, Elev = 0.006, Depth = 0.004, RadialDepth = 0.014, RadialElev = 0 },
			{
				Key = "Crystal",
				Base = 0.01,
				Elev = 0.02,
				Depth = 0.022,
				RadialDepth = 0.03,
				RadialElev = 0,
				MinDepth = 1,
			},
		},
		Relic = {
			Key = "EmberSigil",
			Name = "Ember Sigil",
			Blurb = "A burning sigil forged in the mountain's core.",
			Crystals = 26,
			Coins = 1200,
			Color = Color3.fromRGB(255, 104, 64),
			IconColor = Color3.fromRGB(255, 172, 92),
		},
		UnlockTool = nil,
		UnlockEquipment = "EmberCore",
		Lighting = {
			ClockTime = 18.45,
			Latitude = 18,
			Brightness = 2.5,
			Ambient = Color3.fromRGB(92, 66, 82),
			OutdoorAmbient = Color3.fromRGB(152, 104, 106),
			DiffuseScale = 0.58,
			SpecularScale = 0.72,
			ShadowSoftness = 0.22,
			ShadowColor = Color3.fromRGB(70, 40, 58),
			Exposure = 0.14,
			AtmoDensity = 0.44,
			AtmoOffset = 0.24,
			AtmoColor = Color3.fromRGB(132, 86, 92),
			AtmoDecay = Color3.fromRGB(56, 34, 54),
			AtmoGlare = 0.38,
			AtmoHaze = 1.6,
			BloomIntensity = 0.9,
			BloomSize = 34,
			BloomThreshold = 0.8,
			GradeBrightness = 0.03,
			GradeContrast = 0.24,
			GradeSaturation = 0.34,
			GradeTint = Color3.fromRGB(255, 214, 198),
			RaysIntensity = 0.07,
			RaysSpread = 0.8,
		},
		Environment = {
			FloorColor = Color3.fromRGB(54, 44, 52),
			FloorMaterial = Enum.Material.Basalt,
			ArenaColor = Color3.fromRGB(78, 58, 62),
			ArenaMaterial = Enum.Material.Slate,
			CampColor = Color3.fromRGB(72, 56, 58),
			StreamColor = Color3.fromRGB(255, 104, 42),
			StreamMaterial = Enum.Material.Neon,
			StreamTransparency = 0.04,
			BankColor = Color3.fromRGB(48, 38, 44),
			BankMaterial = Enum.Material.Basalt,
			ReedColor = nil,
			StreamStoneColor = Color3.fromRGB(64, 50, 56),
			HillColor = Color3.fromRGB(66, 48, 54),
			HillMaterial = Enum.Material.Basalt,
		},
	},
}

Shared.MountainOrder = { "Verdant", "Crimson", "Frostspire", "Emberforge" }

function Shared.mountain(key)
	if type(key) ~= "string" then
		return nil
	end
	return Shared.Mountains[key]
end

-- True when the profile has reached the previous mountain's summit and broken
-- its Mountain Heart. Verdant Peak is always open.
function Shared.isMountainUnlocked(profile, key)
	local def = Shared.Mountains[key]
	if not def then
		return false
	end
	if not def.UnlockAfter then
		return true
	end
	local rec = profile and profile.Mountains and profile.Mountains[def.UnlockAfter]
	return rec ~= nil and rec.Summit == true and rec.Heart == true
end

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
		Nuggets = 1,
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
		Nuggets = 1,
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
		Nuggets = 1,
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
		Nuggets = 1,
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
		Nuggets = 1,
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
		Nuggets = 2,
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
	-- v11 ores: unique to the three new mountains.
	Copper = {
		Name = "Copper Ore",
		Value = 16,
		Hardness = 7,
		Color = Color3.fromRGB(128, 92, 70),
		Accent = Color3.fromRGB(255, 138, 72),
		IconColor = Color3.fromRGB(255, 138, 72),
		Material = Enum.Material.Sandstone,
		AccentMaterial = Enum.Material.Metal,
		Nuggets = 1,
		Shard = false,
	},
	Silver = {
		Name = "Silver Ore",
		Value = 34,
		Hardness = 10,
		Color = Color3.fromRGB(116, 134, 156),
		Accent = Color3.fromRGB(214, 236, 255),
		IconColor = Color3.fromRGB(214, 236, 255),
		Material = Enum.Material.Ice,
		AccentMaterial = Enum.Material.Metal,
		Nuggets = 1,
		Shard = false,
	},
	Obsidian = {
		Name = "Obsidian",
		Value = 75,
		Hardness = 16,
		Color = Color3.fromRGB(44, 34, 58),
		Accent = Color3.fromRGB(196, 112, 255),
		IconColor = Color3.fromRGB(196, 112, 255),
		Material = Enum.Material.Glass,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 1,
		Shard = true,
	},
	-- Relics (v11): one hidden discovery per new mountain. Never sold in the
	-- backpack - breaking one pays Coins + Crystals straight to the wallet and
	-- fills that mountain's Relic slot in the collection.
	Sunstone = {
		Name = "Sunstone Relic",
		Value = 0,
		Hardness = 26,
		Color = Color3.fromRGB(156, 86, 50),
		Accent = Color3.fromRGB(255, 170, 82),
		IconColor = Color3.fromRGB(255, 194, 104),
		Material = Enum.Material.Sandstone,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 4,
		Shard = true,
		Glow = true,
		Relic = true,
		Coins = 450,
		Crystals = 12,
	},
	AuroraShard = {
		Name = "Aurora Shard",
		Value = 0,
		Hardness = 34,
		Color = Color3.fromRGB(74, 106, 150),
		Accent = Color3.fromRGB(130, 226, 255),
		IconColor = Color3.fromRGB(178, 240, 255),
		Material = Enum.Material.Ice,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 4,
		Shard = true,
		Glow = true,
		Relic = true,
		Coins = 750,
		Crystals = 18,
	},
	EmberSigil = {
		Name = "Ember Sigil",
		Value = 0,
		Hardness = 44,
		Color = Color3.fromRGB(84, 34, 40),
		Accent = Color3.fromRGB(255, 112, 64),
		IconColor = Color3.fromRGB(255, 172, 92),
		Material = Enum.Material.Basalt,
		AccentMaterial = Enum.Material.Neon,
		Nuggets = 5,
		Shard = true,
		Glow = true,
		Relic = true,
		Coins = 1200,
		Crystals = 26,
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
		AreaRadius = 1, -- v14: 5-block plus the whole way up (the minimum area)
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
		AreaRadius = 1.5, -- 9-block disc at the base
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
		AreaRadius = 2, -- 13-block disc at the base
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
		AreaRadius = 2.5, -- 21-block disc at the base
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
		AreaRadius = 3, -- 29-block disc at the base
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
		AreaRadius = 3.5, -- 37-block disc at the base (still shrinks with height)
		HeadColor = Color3.fromRGB(112, 238, 255),
		HeadMaterial = Enum.Material.Neon,
	},
}

-- Grade 1 is Regular, 2 is Reinforced, 3 is Military Grade. Higher grades hit
-- harder and swing faster (they do not change the area a pickaxe digs - that
-- comes from the tier's AreaRadius, shrinking as you climb). Example: 4-HP low
-- Stone takes 4 hits with Wooden Regular, 2 with Wooden Reinforced or Stone
-- Regular/Reinforced, and 1 from Iron Regular or Military Grade Stone onward.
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

-- v14 area mining. Every pickaxe tier breaks a patch of blocks on the target's
-- layer: a disc around the hit block whose radius starts at AreaRadius at the
-- mountain's base and shrinks smoothly with elevation (0 = bottom layer,
-- 1 = the summit layer). Even the best pickaxe is down to a small 5-block
-- plus at the top. Wooden stays at its minimum 5-block plus the whole way up.
function Shared.pickaxeAreaRadius(tierIndex, elevation)
	local base = Shared.Pickaxes[tierIndex] or Shared.Pickaxes[1]
	local r = base.AreaRadius or 1
	local e = math.clamp(elevation or 0, 0, 1)
	return 1 + (r - 1) * (1 - e)
end

-- Number of blocks a disc of the given radius covers on one layer.
function Shared.discBlockCount(radius)
	local r2 = radius * radius + 1e-6
	local reach = math.floor(radius)
	local count = 0
	for dx = -reach, reach do
		for dz = -reach, reach do
			if dx * dx + dz * dz <= r2 then
				count += 1
			end
		end
	end
	return count
end

-- Integer (dx, dz) offsets inside a disc around the target, nearest first.
function Shared.discAreaOffsets(radius)
	local r2 = radius * radius + 1e-6
	local reach = math.floor(radius)
	local offsets = {}
	for dx = -reach, reach do
		for dz = -reach, reach do
			local d2 = dx * dx + dz * dz
			if d2 <= r2 then
				table.insert(offsets, { dx = dx, dz = dz, d2 = d2 })
			end
		end
	end
	table.sort(offsets, function(a, b)
		if a.d2 ~= b.d2 then
			return a.d2 < b.d2
		end
		if a.dx ~= b.dx then
			return a.dx < b.dx
		end
		return a.dz < b.dz
	end)
	return offsets
end

-- Integer (dx, dz) offsets inside a square patch around the target, nearest first.
function Shared.squareAreaOffsets(radius)
	local offsets = {}
	for dx = -radius, radius do
		for dz = -radius, radius do
			table.insert(offsets, { dx = dx, dz = dz, d2 = dx * dx + dz * dz })
		end
	end
	table.sort(offsets, function(a, b)
		if a.d2 ~= b.d2 then
			return a.d2 < b.d2
		end
		if a.dx ~= b.dx then
			return a.dx < b.dx
		end
		return a.dz < b.dz
	end)
	return offsets
end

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
-- Workshop. Once owned they sit in the hotbar next to the Pickaxe.
-- v15 rebalance: a Military Grade Diamond Pickaxe (35 damage, 0.21s swing)
-- digs a 37-block disc at the base and 5 blocks at the summit (176 blocks/s
-- at the base). The Excavator now digs a 5x5 patch (25 blocks) every 0.12s
-- at every height (208 blocks/s), so the $20,000 tool out-dig the best pickaxe
-- even on soft rock and never shrinks as you climb.
Shared.PowerTools = {
	Excavator = {
		Key = "Excavator",
		Name = "Excavator",
		Cost = 20000,
		Damage = 55,
		Cooldown = 0.12,
		AreaRadius = 2, -- 5x5 patch at the target's layer: up to 25 blocks per swing
		Color = Color3.fromRGB(255, 166, 48),
		Accent = Color3.fromRGB(86, 92, 108),
		StatsLine = "Damage 55  |  Swing 0.12s  |  5x5 dig (up to 25 blocks)",
		Blurb = "Smashes a 5x5 patch of blocks around your target.",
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
		StatsLine = "Damage 90  |  Swing 0.10s  |  One-hits normal blocks",
		Blurb = "Rapid single-target drill - one-shots any normal block (and early Hearts).",
	},
	-- v11 progression tools: never sold for Cash. They are awarded by breaking
	-- the Mountain Heart on the named mountain, and then climb into the hotbar.
	QuakeHammer = {
		Key = "QuakeHammer",
		Name = "Quake Hammer",
		Cost = 0,
		Damage = 120,
		Cooldown = 0.3,
		AreaRadius = 2, -- 5x5 patch at the target's layer: up to 25 blocks per swing
		Color = Color3.fromRGB(255, 120, 84),
		Accent = Color3.fromRGB(255, 226, 150),
		StatsLine = "Damage 120  |  Swing 0.30s  |  5x5 quake (up to 25 blocks)",
		Blurb = "Awarded for breaking the Crimson Mesa Heart. Quakes a huge 5x5 patch of blocks.",
		RequiredMountain = "Crimson",
		RequiredRelic = "Sunstone",
	},
	FrostLaser = {
		Key = "FrostLaser",
		Name = "Frost Laser",
		Cost = 0,
		Damage = 160,
		Cooldown = 0.07,
		AreaRadius = 0, -- single target beam
		Color = Color3.fromRGB(150, 222, 255),
		Accent = Color3.fromRGB(236, 252, 255),
		StatsLine = "Damage 160  |  Beam 0.07s  |  Melts even an Emberforge Heart",
		Blurb = "Awarded for breaking the Frostspire Mountain Heart. A rapid freezing beam that one-shots any block.",
		RequiredMountain = "Frostspire",
		RequiredRelic = "AuroraShard",
	},
	-- v12 buyable weapon: a slow, heavy explosive that blasts a 5x5 area around
	-- the target and one-shots any block, Mountain Hearts included. Expensive
	-- Cash sink for late-game miners who already own the Excavator and Drill.
	RockBlaster = {
		Key = "RockBlaster",
		Name = "Rock Blaster",
		Cost = 35000,
		Damage = 200,
		Cooldown = 1.5,
		AreaRadius = 2, -- 5x5 blast (up to 25 blocks per shot)
		Color = Color3.fromRGB(196, 84, 70),
		Accent = Color3.fromRGB(255, 146, 86),
		StatsLine = "Damage 200  |  Swing 1.50s  |  5x5 blast (up to 25 blocks)",
		Blurb = "Places a heavy charge that blasts everything in a 5x5 area. One-shots any block.",
	},
}

Shared.PowerToolOrder = { "Excavator", "Drill", "QuakeHammer", "FrostLaser", "RockBlaster" }

-- v11 passive equipment. Not a hotbar tool - once earned it quietly boosts
-- every run from then on.
Shared.Equipment = {
	EmberCore = {
		Key = "EmberCore",
		Name = "Ember Core",
		RequiredMountain = "Emberforge",
		RequiredRelic = "EmberSigil",
		Blurb = "Awarded for breaking the Emberforge Mountain Heart. +12% Coins on every run, forever.",
		CoinBonus = 0.12,
		Color = Color3.fromRGB(255, 112, 64),
		Accent = Color3.fromRGB(255, 190, 96),
	},
}

Shared.EquipmentOrder = { "EmberCore" }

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
	Key = "Excavator",
	Name = "Excavator",
	Price = 12000, -- lobby Cash, bought from the menu that opens when you press E at the rig
	Accent = Color3.fromRGB(255, 166, 48),
	Description = "A tracked digger parked in its own bay at camp. Drive it straight into the mountain and its bucket chews out blocks all on its own - no trigger to hold.",
	ParkX = 40,
	ParkZ = 88,
	ParkYaw = 0, -- degrees; 0 faces the mountain (-Z)
	ParkY = 0, -- the rig's ground plane (valley floor top is y = 0)
	ForwardSpeed = 17, -- studs per second at full throttle
	ReverseSpeed = 11, -- studs per second at full reverse
	TurnSpeed = 70, -- degrees per second at full steer (tracked tank turn)
	DigCooldown = 0.18, -- seconds between bucket bites (v15: the hand-held Excavator power tool swings faster at 0.12s)
	DigDamage = 55, -- matches the Excavator power tool
	DigMaxBlocks = 9, -- up to 9 blocks per bite
	Layers = 2, -- the bucket reaches block layers 0-1 (an 8-stud-tall tunnel)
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
-- 3-tall tunnel (12 x 12 studs) - in the direction the rig is facing, so you
-- drive straight into the rock while holding the trigger and bore through it.
-- ===========================================================================
Shared.DrillRig = {
	Key = "DrillRig",
	Name = "Giant Drill",
	Price = 20000,
	Accent = Color3.fromRGB(255, 206, 84),
	Description = "A truck with a giant drill bit on the nose. Drive up to the mountain and HOLD the mining button (left click, MINE on touch or X on gamepad) to bore a huge tunnel.",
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
	Layers = 3, -- the giant drill bores layers 0-2 (a 12-stud-tall tunnel)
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

-- ===========================================================================
-- Drivable Mole Tank (v12)
--
-- A small tracked tank parked in its own bay right of the Giant Drill. Like
-- the other rigs it uses VehicleSeat controls (W/S drive, A/D steer) and it
-- bites automatically whenever it pushes forward into unbroken mountain
-- blocks - no trigger to hold. Its bite is a wide shallow trench (up to 6
-- blocks per bite, 2 layers tall), so it chews a corridor ahead as you drive
-- straight into the rock. Bought with lobby Cash from the menu that opens when
-- you press E at the rig.
-- ===========================================================================
Shared.MoleTank = {
	Key = "MoleTank",
	Name = "Mole Tank",
	Price = 30000,
	Accent = Color3.fromRGB(255, 150, 60),
	Description = "A small tracked tank with a front plough. Push the plough into the mountain while driving to carve a wide trench through it.",
	ParkX = 80,
	ParkZ = 88,
	ParkYaw = 0, -- degrees; 0 faces the mountain (-Z)
	ParkY = 0, -- the rig's ground plane (valley floor top is y = 0)
	ForwardSpeed = 15, -- studs per second at full throttle
	ReverseSpeed = 9, -- studs per second at full reverse
	TurnSpeed = 75, -- degrees per second at full steer (tracked tank turn)
	DigCooldown = 0.25, -- seconds between trench bites
	DigDamage = 45, -- breaks most surface blocks in one bite
	DigMaxBlocks = 6, -- up to 6 blocks per trench bite
	Layers = 2, -- the plough reaches block layers 0-1 (an 8-stud-tall trench)
	-- Trench bite zone in the rig's local space (+X right, +Y up, -Z forward).
	BiteMinX = -3.6,
	BiteMaxX = 3.6,
	BiteMinY = 0,
	BiteMaxY = 8.5,
	BiteMinZ = -12.0,
	BiteMaxZ = -6.0,
	-- Solid body used to block against unbroken mountain blocks and camp stations.
	FootHalfWidth = 3.5,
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

-- The three drivable camp vehicles, in the order they are parked. Each one is
-- bought with lobby Cash from the menu that opens when you press E at the rig.
Shared.Vehicles = {
	Excavator = Shared.Excavator,
	DrillRig = Shared.DrillRig,
	MoleTank = Shared.MoleTank,
}
Shared.VehicleOrder = { "Excavator", "DrillRig", "MoleTank" }

-- ===========================================================================
-- Random run events (v13)
--
-- Every so often while a run is going, the server picks one of these for a
-- short burst. Effects are all checked at block-break time, so they apply to
-- pickaxes, power tools, the Excavator, the Giant Drill and the Mole Tank
-- alike. The client shows the countdown to the next event right under the run
-- timer.
-- ===========================================================================
Shared.RandomEvents = {
	GoldRush = {
		Name = "Gold Rush",
		Color = Color3.fromRGB(255, 206, 84),
		Duration = 30,
		Blurb = "Every block you break can drop a bonus Gold Ore into your backpack!",
	},
	OreFrenzy = {
		Name = "Ore Frenzy",
		Color = Color3.fromRGB(120, 235, 150),
		Duration = 30,
		Blurb = "Every block you break drops 2 ores instead of 1 - fill that bag twice as fast!",
	},
	SwiftSwing = {
		Name = "Swift Swing",
		Color = Color3.fromRGB(98, 242, 255),
		Duration = 25,
		Blurb = "Your swings are twice as fast!",
	},
	DeepCharge = {
		Name = "Deep Charge",
		Color = Color3.fromRGB(255, 120, 84),
		Duration = 25,
		Blurb = "All mining damage is doubled - blocks break in half the hits!",
	},
	CrystalShower = {
		Name = "Crystal Shower",
		Color = Color3.fromRGB(106, 176, 255),
		Duration = 30,
		Blurb = "Blocks can drop bonus Crystals straight to your wallet!",
	},
}

Shared.RandomEventOrder = { "GoldRush", "OreFrenzy", "SwiftSwing", "DeepCharge", "CrystalShower" }

-- Seconds between events while a run is going (the server rolls one per gap).
Shared.EventIntervalMin = 60
Shared.EventIntervalMax = 120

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
-- depth below its column's surface (0 = on the surface). hardnessMult is the
-- mountain's HardnessMultiplier (v11); omitted or 1 on Verdant Peak, so Verdant
-- numbers are identical to earlier versions.
function Shared.blockHardness(blockKey, elevation, depth, hardnessMult)
	local def = Shared.Blocks[blockKey]
	if not def then
		return 1
	end
	if def.Scales == false then
		return def.Hardness
	end
	local base = def.Hardness + Shared.hardnessBonus(elevation or 0, depth or 0)
	local mult = hardnessMult or 1
	if mult == 1 then
		return base
	end
	return math.max(1, math.floor(base * mult + 0.5))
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
