--[[
	Mine a Mountain - client

	Owns everything the player sees and touches:
	  * HUD (lobby Cash / mountain Coins, backpack, pickaxe, boots, progress, heart)
	  * Target highlight + block info panel and the mobile MINE button
	  * Help card, toasts and big event banners
	  * Block-breaking particles, debris, floating numbers and sounds
	  * Input: hold left click (desktop), hold MINE (touch), hold X (gamepad)

	The server decides what actually breaks. This script only suggests a target
	and asks the server to mine it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Config = Shared.Config
local Blocks = Shared.Blocks

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local MineEvent = remotes:WaitForChild("MineBlock")
local FXEvent = remotes:WaitForChild("FX")
local NotifyEvent = remotes:WaitForChild("Notify")
local CaseRollEvent = remotes:WaitForChild("CaseRoll")
local CaseOpenEvent = remotes:WaitForChild("CaseOpen")
local CaseCloseEvent = remotes:WaitForChild("CaseClose")
local CaseResultEvent = remotes:WaitForChild("CaseResult")
local RunResultsEvent = remotes:WaitForChild("RunResults")
local ResultsCloseEvent = remotes:WaitForChild("ResultsClose")
local ReturnToLobbyEvent = remotes:WaitForChild("ReturnToLobby")
local PickaxeActionEvent = remotes:WaitForChild("PickaxeAction")
local OpenPickaxeMenuEvent = remotes:WaitForChild("OpenPickaxeMenu")
local ProgressionEvent = remotes:WaitForChild("Progression")
local ProgressionActionEvent = remotes:WaitForChild("ProgressionAction")
local ExcavatorActionEvent = remotes:WaitForChild("ExcavatorAction")
local DrillRigActionEvent = remotes:WaitForChild("DrillRigAction")
local MoleTankActionEvent = remotes:WaitForChild("MoleTankAction")
local SkillActionEvent = remotes:WaitForChild("SkillAction")
local OpenSkillMenuEvent = remotes:WaitForChild("OpenSkillMenu")
local OpenVehicleMenuEvent = remotes:WaitForChild("OpenVehicleMenu")
local VehicleActionEvent = remotes:WaitForChild("VehicleAction")
local MountainActionEvent = remotes:WaitForChild("MountainAction")
-- v13.4: global on purpose - the main chunk is at Luau's 200-local limit.
OpenHelpEvent = remotes:WaitForChild("OpenHelp")
-- v15: pure-data mountain grid + "Return to camp" button (also globals).
MountainDataEvent = remotes:WaitForChild("MountainData")
MountainDataRequest = remotes:WaitForChild("GetMountainData")
ReturnToCampEvent = remotes:WaitForChild("ReturnToCamp")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ===========================================================================
-- Palette, sounds and tiny helpers
-- ===========================================================================

local COLORS = {
	ink = Color3.fromRGB(16, 13, 24),
	panel = Color3.fromRGB(30, 26, 46),
	row = Color3.fromRGB(48, 42, 66),
	text = Color3.fromRGB(252, 253, 255),
	muted = Color3.fromRGB(192, 200, 226),
	gold = Color3.fromRGB(255, 202, 62),
	amber = Color3.fromRGB(255, 158, 42),
	green = Color3.fromRGB(96, 250, 136),
	cyan = Color3.fromRGB(98, 242, 255),
	red = Color3.fromRGB(255, 92, 110),
	purple = Color3.fromRGB(212, 138, 255),
	pink = Color3.fromRGB(255, 106, 168),
	white = Color3.fromRGB(255, 255, 255),
}

local SOUND_HIT = "rbxasset://sounds/electronicpingshort.wav"
local SOUND_BREAK = "rbxasset://sounds/switch3.wav"
local SOUND_COIN = "rbxassetid://131471086248162"
local SOUND_UPGRADE = "rbxassetid://2686079706"

local TOAST_STYLES = {
	info = { color = COLORS.cyan },
	sale = { color = COLORS.green },
	warn = { color = COLORS.red },
	upgrade = { color = COLORS.gold },
	summit = { color = COLORS.purple },
	heart = { color = COLORS.pink },
	clear = { color = COLORS.gold },
	new = { color = COLORS.cyan },
	daily = { color = COLORS.gold },
	pass = { color = COLORS.purple },
	relic = { color = COLORS.amber },
	tool = { color = COLORS.green },
}

local BANNER_STYLES = {
	summit = { color = COLORS.gold, pitch = 1.0 },
	heart = { color = COLORS.pink, pitch = 0.8 },
	clear = { color = COLORS.green, pitch = 1.05 },
	cleared = { color = COLORS.green, pitch = 1.05 },
	timeup = { color = COLORS.red, pitch = 0.72 },
	start = { color = COLORS.gold, pitch = 1.1 },
	new = { color = COLORS.cyan, pitch = 1.2 },
	pass = { color = COLORS.purple, pitch = 1.12 },
	daily = { color = COLORS.gold, pitch = 1.06 },
	relic = { color = COLORS.amber, pitch = 0.86 },
	tool = { color = COLORS.green, pitch = 1.14 },
	event = { color = COLORS.gold, pitch = 1.1 },
}

local function new(className, props, parent)
	local instance = Instance.new(className)
	for key, value in pairs(props) do
		instance[key] = value
	end
	-- Cartoon style, like most attention-grabbing games: almost every piece of
	-- text gets a soft black outline so it pops against any background. Any
	-- caller can override it by passing TextStrokeColor3 / TextStrokeTransparency.
	if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
		if props.TextStrokeColor3 == nil then
			instance.TextStrokeColor3 = Color3.fromRGB(10, 8, 16)
		end
		if props.TextStrokeTransparency == nil then
			instance.TextStrokeTransparency = 0.42
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function addCorner(instance, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }, instance)
end

local function addStroke(instance, color, thickness, transparency)
	return new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
	}, instance)
end

local function addTextConstraint(label, maxSize, minSize)
	return new("UITextSizeConstraint", {
		MaxTextSize = maxSize,
		MinTextSize = minSize or 9,
	}, label)
end

-- A vertical gradient background drawn by a child frame, so the panel's own
-- background stays flat and none of its text inherits the gradient.
local function addPanelGradient(panel, radius)
	local base = panel.BackgroundColor3
	local transparency = panel.BackgroundTransparency
	panel.BackgroundTransparency = 1
	local fill = new("Frame", {
		Name = "Gradient",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = base,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
	}, panel)
	addCorner(fill, radius)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, base:Lerp(COLORS.white, 0.08)),
			ColorSequenceKeypoint.new(0.55, base),
			ColorSequenceKeypoint.new(1, base:Lerp(Color3.new(0, 0, 0), 0.2)),
		}),
		Rotation = 90,
	}, fill)
	return fill
end

-- Hover / press scale feedback for a button.
local function addPressFeedback(button, hoverScale)
	local scale = new("UIScale", { Scale = 1 }, button)
	local hover = hoverScale or 1.04
	local function tweenTo(goal, duration)
		TweenService
			:Create(scale, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = goal })
			:Play()
	end
	button.MouseEnter:Connect(function()
		tweenTo(hover, 0.12)
	end)
	button.MouseLeave:Connect(function()
		tweenTo(1, 0.16)
	end)
	button.MouseButton1Down:Connect(function()
		tweenTo(0.95, 0.08)
	end)
	button.MouseButton1Up:Connect(function()
		tweenTo(hover, 0.12)
	end)
	return scale
end

-- Smoothly animates a bar fill instead of snapping it.
local barTweens = {}
local function tweenBar(frame, key, goal, duration)
	local previous = barTweens[key]
	if previous then
		previous:Cancel()
	end
	barTweens[key] = TweenService:Create(
		frame,
		TweenInfo.new(duration or 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = goal }
	)
	barTweens[key]:Play()
end

-- A quick "pop" on a label that already owns a UIScale.
local function pulseScale(scale, peak, duration)
	scale.Scale = peak or 1.16
	TweenService
		:Create(scale, TweenInfo.new(duration or 0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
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

local function colorToHex(color)
	return string.format(
		"#%02X%02X%02X",
		math.clamp(math.floor(color.R * 255 + 0.5), 0, 255),
		math.clamp(math.floor(color.G * 255 + 0.5), 0, 255),
		math.clamp(math.floor(color.B * 255 + 0.5), 0, 255)
	)
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function playSound(soundId, volume, pitch)
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume or 0.4
	sound.PlaybackSpeed = pitch or 1
	sound.Parent = SoundService
	SoundService:PlayLocalSound(sound)
	Debris:AddItem(sound, 5)
end

local isTouch = UserInputService.TouchEnabled
local isGamepad = UserInputService.GamepadEnabled
local hasKeyboard = UserInputService.KeyboardEnabled
local preferTouch = isTouch and not hasKeyboard
local touchControls = isTouch

-- ===========================================================================
-- ScreenGui
-- ===========================================================================

local hud = new("ScreenGui", {
	Name = "MineAMountainHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
}, playerGui)

-- Soft dark edges that pull the eye to the middle of the screen.
do
	local bands = {
		{ "VignetteTop", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 84), 90 },
		{ "VignetteBottom", UDim2.new(0, 0, 1, -84), UDim2.new(1, 0, 0, 84), 270 },
		{ "VignetteLeft", UDim2.new(0, 0, 0, 0), UDim2.new(0, 120, 1, 0), 0 },
		{ "VignetteRight", UDim2.new(1, -120, 0, 0), UDim2.new(0, 120, 1, 0), 180 },
	}
	for _, band in ipairs(bands) do
		local frame = new("Frame", {
			Name = band[1],
			Position = band[2],
			Size = band[3],
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, hud)
		new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.68),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = band[4],
		}, frame)
	end
end

-- ===========================================================================
-- Top-left: wallet / gear panel
-- ===========================================================================

local walletPanel = new("Frame", {
	Name = "WalletPanel",
	Position = UDim2.new(0, 14, 0, 14),
	Size = UDim2.new(0, 300, 0, 92),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
}, hud)
addCorner(walletPanel, 18)
walletStroke = addStroke(walletPanel, COLORS.gold, 1.4, 0.55)
addPanelGradient(walletPanel, 18)
local walletAccent = new("Frame", {
	Name = "Accent",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 1, 0.5, 0),
	Size = UDim2.new(0, 3, 0.52, 0),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	ZIndex = 2,
}, walletPanel)
addCorner(walletAccent, 2)
local brandDot = new("Frame", {
	Name = "BrandDot",
	Position = UDim2.new(0, 16, 0, 13),
	Size = UDim2.new(0, 6, 0, 6),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	ZIndex = 2,
}, walletPanel)
addCorner(brandDot, 3)

local brandLabel = new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 26, 0, 8),
	Size = UDim2.new(1, -96, 0, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "MINE A MOUNTAIN",
}, walletPanel)

local walletKindLabel = new("TextLabel", {
	Name = "WalletKind",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 8),
	Size = UDim2.new(0, 70, 0, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "CASH",
}, walletPanel)

local coinLabel = new("TextLabel", {
	Name = "Cash",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 62, 0, 24),
	Size = UDim2.new(1, -210, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextScaled = true,
	TextColor3 = COLORS.white,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "$0",
}, walletPanel)
addTextConstraint(coinLabel, 24, 14)
local coinScale = new("UIScale", { Scale = 1 }, coinLabel)

-- Wallet icons: a vibrant green banknote with a $ for lobby Cash, and two
-- gold coins stacked on top of each other for mountain Coins. Only the icon
-- matching the current wallet is shown (there is no Coins wallet in the lobby).
local cashIcon = new("Frame", {
	Name = "CashIcon",
	Position = UDim2.new(0, 16, 0, 26),
	Size = UDim2.new(0, 34, 0, 24),
	BackgroundColor3 = COLORS.green,
	BorderSizePixel = 0,
	ZIndex = 2,
}, walletPanel)
addCorner(cashIcon, 6)
addStroke(cashIcon, Color3.fromRGB(10, 8, 16), 2.2, 0.05)
local cashIconText = new("TextLabel", {
	Name = "CashIconText",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 1, 0),
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(14, 52, 26),
	Text = "$",
	ZIndex = 3,
}, cashIcon)

local coinsIcon = new("Frame", {
	Name = "CoinsIcon",
	Position = UDim2.new(0, 14, 0, 22),
	Size = UDim2.new(0, 38, 0, 32),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 2,
}, walletPanel)
local coinsBack = new("Frame", {
	Name = "CoinsBack",
	Position = UDim2.new(0, 10, 0, 2),
	Size = UDim2.new(0, 24, 0, 24),
	BackgroundColor3 = Color3.fromRGB(224, 148, 40),
	BorderSizePixel = 0,
	ZIndex = 3,
}, coinsIcon)
addCorner(coinsBack, 12)
addStroke(coinsBack, Color3.fromRGB(10, 8, 16), 2.2, 0.05)
local coinsFront = new("Frame", {
	Name = "CoinsFront",
	Position = UDim2.new(0, 2, 0, 8),
	Size = UDim2.new(0, 24, 0, 24),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	ZIndex = 4,
}, coinsIcon)
addCorner(coinsFront, 12)
addStroke(coinsFront, Color3.fromRGB(10, 8, 16), 2.2, 0.05)
local coinsFrontText = new("TextLabel", {
	Name = "CoinsFrontText",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 1, 0),
	Font = Enum.Font.GothamBlack,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(120, 78, 10),
	Text = "$",
	ZIndex = 5,
}, coinsFront)

-- Crystals wallet: sits right below the Cash/Coins wallet. Crystals never
-- reset - they are the permanent skill-tree currency found in the mountain.
local crystalWallet = new("Frame", {
	Name = "CrystalWallet",
	Position = UDim2.new(0, 14, 0, 104),
	Size = UDim2.new(0, 240, 0, 42),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	ZIndex = 2,
}, hud)
addCorner(crystalWallet, 14)
addStroke(crystalWallet, Color3.fromRGB(106, 176, 255), 1.4, 0.55)
addPanelGradient(crystalWallet, 14)
local crystalGem = new("Frame", {
	Name = "CrystalGem",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0, 25, 0.5, 0),
	Size = UDim2.new(0, 22, 0, 22),
	BackgroundColor3 = Color3.fromRGB(106, 176, 255),
	BorderSizePixel = 0,
	Rotation = 45,
	ZIndex = 3,
}, crystalWallet)
addCorner(crystalGem, 4)
addStroke(crystalGem, Color3.fromRGB(10, 8, 16), 2.2, 0.05)
new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 220, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 110, 255)),
	}),
	Rotation = 90,
}, crystalGem)
local crystalGemCore = new("Frame", {
	Name = "CrystalGemCore",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 8, 0, 8),
	BackgroundColor3 = Color3.fromRGB(220, 244, 255),
	BorderSizePixel = 0,
	Rotation = 45,
	ZIndex = 4,
}, crystalGem)
addCorner(crystalGemCore, 2)
local crystalLabel = new("TextLabel", {
	Name = "CrystalCount",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 44, 0, 6),
	Size = UDim2.new(1, -56, 0, 24),
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextScaled = true,
	TextColor3 = Color3.fromRGB(160, 232, 255),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "0",
	ZIndex = 3,
}, crystalWallet)
local crystalScale = new("UIScale", { Scale = 1 }, crystalLabel)
local crystalKindLabel = new("TextLabel", {
	Name = "CrystalKind",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 44, 0, 26),
	Size = UDim2.new(1, -56, 0, 11),
	Font = Enum.Font.GothamBold,
	TextSize = 9,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "CRYSTALS",
	ZIndex = 3,
}, crystalWallet)

local oreLabel = new("TextLabel", {
	Name = "Ore",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 29),
	Size = UDim2.new(0, 136, 0, 18),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextScaled = true,
	TextColor3 = COLORS.cyan,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "ORE 0 / 30",
}, walletPanel)
addTextConstraint(oreLabel, 13, 8)

local oreBarBg = new("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 51),
	Size = UDim2.new(0, 124, 0, 8),
	BackgroundColor3 = Color3.fromRGB(12, 12, 20),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, walletPanel)
addCorner(oreBarBg, 4)
local oreBarFill = new("Frame", {
	Size = UDim2.new(0, 0, 1, 0),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
}, oreBarBg)
addCorner(oreBarFill, 4)
new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 180, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 240, 255)),
	}),
}, oreBarFill)

local pickLabel = new("TextLabel", {
	Name = "PickaxeName",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 66),
	Size = UDim2.new(1, -140, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Rusty Pickaxe",
}, walletPanel)
addTextConstraint(pickLabel, 12, 9)

local bootsLabel = new("TextLabel", {
	Name = "BootsName",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 66),
	Size = UDim2.new(0, 104, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextScaled = true,
	TextColor3 = COLORS.green,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "Hiking Boots",
}, walletPanel)
addTextConstraint(bootsLabel, 12, 9)

-- ===========================================================================
-- Top-right: mountain progress panel + help button
-- ===========================================================================

local progressPanel = new("Frame", {
	Name = "ProgressPanel",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 14),
	Size = UDim2.new(0, 300, 0, 76),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
}, hud)
addCorner(progressPanel, 16)
addStroke(progressPanel, COLORS.white, 1.2, 0.78)
addPanelGradient(progressPanel, 16)
local progressAccent = new("Frame", {
	Name = "Accent",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 1, 0.5, 0),
	Size = UDim2.new(0, 3, 0.56, 0),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
	ZIndex = 2,
}, progressPanel)
addCorner(progressAccent, 2)
local progressDot = new("Frame", {
	Name = "TitleDot",
	Position = UDim2.new(0, 16, 0, 12),
	Size = UDim2.new(0, 6, 0, 6),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
	ZIndex = 2,
}, progressPanel)
addCorner(progressDot, 3)

local progressTitle = new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 26, 0, 7),
	Size = UDim2.new(1, -120, 0, 15),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "MOUNTAIN EXCAVATED",
}, progressPanel)
addTextConstraint(progressTitle, 10, 8)

local progressPercent = new("TextLabel", {
	Name = "Percent",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 5),
	Size = UDim2.new(0, 70, 0, 18),
	Font = Enum.Font.GothamBlack,
	TextSize = 14,
	TextColor3 = COLORS.white,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "0%",
}, progressPanel)

local progressBarBg = new("Frame", {
	Position = UDim2.new(0, 16, 0, 25),
	Size = UDim2.new(1, -32, 0, 8),
	BackgroundColor3 = Color3.fromRGB(12, 12, 20),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, progressPanel)
addCorner(progressBarBg, 4)
local progressBarFill = new("Frame", {
	Size = UDim2.new(0, 0, 1, 0),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
}, progressBarBg)
addCorner(progressBarFill, 4)
new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 96)),
	}),
}, progressBarFill)

local blocksLeftLabel = new("TextLabel", {
	Name = "BlocksLeft",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 37),
	Size = UDim2.new(1, -126, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextScaled = true,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "4,000 blocks left",
}, progressPanel)
addTextConstraint(blocksLeftLabel, 10, 8)

local heartLabel = new("TextLabel", {
	Name = "Heart",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 37),
	Size = UDim2.new(0, 96, 0, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextScaled = true,
	TextColor3 = COLORS.pink,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "Heart: hidden",
}, progressPanel)
addTextConstraint(heartLabel, 10, 8)

-- v15 QoL: height / summit readout + little waypoint arrow (points at the
-- summit, or at the Smelter when the backpack is full). Sits on a new bottom
-- row of the mountain panel. Globals: the main chunk is at its local limit.
altitudeShown = false
altitudeTextKey = ""
altitudeArrow = new("Frame", {
	Name = "AltitudeArrow",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 55),
	Size = UDim2.new(0, 14, 0, 14),
	Visible = false,
}, progressPanel)
altitudeArrowShaft = new("Frame", {
	Name = "Shaft",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.64, 0),
	Size = UDim2.new(0, 3, 0, 8),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
}, altitudeArrow)
addCorner(altitudeArrowShaft, 1)
altitudeArrowHead = new("Frame", {
	Name = "Head",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.32, 0),
	Size = UDim2.new(0, 7, 0, 7),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
	Rotation = 45,
}, altitudeArrow)
addCorner(altitudeArrowHead, 1)
altitudeLabel = new("TextLabel", {
	Name = "AltitudeLabel",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 34, 0, 54),
	Size = UDim2.new(1, -50, 0, 15),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextScaled = true,
	TextColor3 = COLORS.cyan,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Visible = false,
}, progressPanel)
addTextConstraint(altitudeLabel, 10, 8)

-- Top-centre: run timer / lobby status pill.
local timerPill = new("Frame", {
	Name = "TimerPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 14),
	Size = UDim2.new(0, 150, 0, 58),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
}, hud)
addCorner(timerPill, 16)
local timerStroke = addStroke(timerPill, COLORS.cyan, 1.5, 0.35)
addPanelGradient(timerPill, 16)

local timerTitle = new("TextLabel", {
	Name = "TimerTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 8, 0, 6),
	Size = UDim2.new(1, -16, 0, 13),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = COLORS.cyan,
	Text = "LOBBY",
}, timerPill)

local timerValue = new("TextLabel", {
	Name = "TimerValue",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 8, 0, 18),
	Size = UDim2.new(1, -16, 0, 26),
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextScaled = true,
	TextColor3 = COLORS.white,
	Text = "READY",
}, timerPill)
addTextConstraint(timerValue, 24, 16)

local timerSub = new("TextLabel", {
	Name = "TimerSub",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 8, 0, 43),
	Size = UDim2.new(1, -16, 0, 11),
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextScaled = true,
	TextColor3 = COLORS.muted,
	Text = "Pick a difficulty pad",
}, timerPill)
addTextConstraint(timerSub, 9, 7)

-- v13: a small pill right under the run timer. It counts down to the next
-- random event, then shows the live event's name and remaining time in its
-- own colour. Deliberately smaller than the mountain timer above it.
-- (Script globals, not locals: the client chunk is already at Luau's 200-local
-- limit, and a script global costs none.)
eventPill = new("Frame", {
	Name = "EventPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 76),
	Size = UDim2.new(0, 150, 0, 24),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.12,
	BorderSizePixel = 0,
	Visible = false,
}, hud)
addCorner(eventPill, 12)
eventPillStroke = addStroke(eventPill, COLORS.muted, 1, 0.55)
eventPillLabel = new("TextLabel", {
	Name = "EventLabel",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 8, 0, 0),
	Size = UDim2.new(1, -16, 1, 0),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextScaled = true,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "NEXT EVENT 1:30",
}, eventPill)
addTextConstraint(eventPillLabel, 13, 10)

-- v13.2: shown while the server is still building the world, so the first
-- load never looks like a broken empty place. (Script globals - local limit.)
buildingLabel = new("TextLabel", {
	Name = "BuildingLabel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.42, 0),
	Size = UDim2.new(0, 440, 0, 40),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	Text = "BUILDING THE MOUNTAIN...",
	Visible = true,
	ZIndex = 70,
}, hud)
addTextConstraint(buildingLabel, 18, 12)

local pickMenuButton = new("TextButton", {
	Name = "PickaxesButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -122, 0, 94),
	Size = UDim2.new(0, 46, 0, 38),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 9,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	Text = "PICKAXES",
}, hud)
addCorner(pickMenuButton, 19)
addStroke(pickMenuButton, COLORS.gold, 1.5, 0.4)
addPressFeedback(pickMenuButton)
addTextConstraint(pickMenuButton, 10, 7)

local skillsButton = new("TextButton", {
	Name = "SkillsButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -280, 0, 94),
	Size = UDim2.new(0, 54, 0, 38),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 9,
	TextScaled = true,
	TextColor3 = Color3.fromRGB(110, 190, 255),
	Text = "SKILLS",
}, hud)
addCorner(skillsButton, 19)
addStroke(skillsButton, Color3.fromRGB(96, 160, 255), 1.5, 0.4)
addPressFeedback(skillsButton)
addTextConstraint(skillsButton, 10, 7)

-- The how-to-play button spells out "How to play" instead of a bare "?".
local helpButton = new("TextButton", {
	Name = "HelpButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 94),
	Size = UDim2.new(0, 96, 0, 38),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	Text = "How to play",
}, hud)
addCorner(helpButton, 19)
addStroke(helpButton, COLORS.gold, 1.5, 0.4)
addPressFeedback(helpButton)
addTextConstraint(helpButton, 11, 8)

local passMiniUI = {}
do
	local minerPassButton = new("TextButton", {
		Name = "MinerPassButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -176, 0, 94),
		Size = UDim2.new(0, 96, 0, 38),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextScaled = true,
		TextColor3 = COLORS.purple,
		Text = "MINERS PASS",
	}, hud)
	addCorner(minerPassButton, 19)
	addStroke(minerPassButton, COLORS.purple, 1.5, 0.4)
	addPressFeedback(minerPassButton)
	addTextConstraint(minerPassButton, 11, 8)

	-- A red "!" on the corner of the button whenever there is something ready
	-- to claim (the daily reward, Miner Pass tiers or finished contracts).
	local miniBadge = new("TextLabel", {
		Name = "PassBadge",
		BackgroundColor3 = COLORS.red,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 2, 0, -6),
		Size = UDim2.new(0, 16, 0, 16),
		Font = Enum.Font.GothamBlack,
		TextSize = 12,
		TextColor3 = COLORS.white,
		Text = "!",
		Visible = false,
		ZIndex = 6,
	}, minerPassButton)
	addCorner(miniBadge, 8)
	addStroke(miniBadge, Color3.fromRGB(10, 8, 16), 1.5, 0.2)

	passMiniUI.openButton = minerPassButton
	passMiniUI.badge = miniBadge
end

-- ===========================================================================
-- Toasts (top centre)
-- ===========================================================================

local toastWidth = 440
local toastContainer = new("Frame", {
	Name = "Toasts",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 102),
	Size = UDim2.new(0, toastWidth, 0, 10),
	BackgroundTransparency = 1,
	AutomaticSize = Enum.AutomaticSize.Y,
	ZIndex = 60,
}, hud)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 6),
}, toastContainer)

local toastOrder = 0
local activeToasts = {}

local function removeFromList(list, item)
	for index, value in ipairs(list) do
		if value == item then
			table.remove(list, index)
			return
		end
	end
end

local function showToast(text, kind)
	local style = TOAST_STYLES[kind] or TOAST_STYLES.info
	toastOrder += 1

	local toast = new("Frame", {
		Name = "Toast_" .. kind,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = toastOrder,
	}, toastContainer)
	addCorner(toast, 12)
	local toastStroke = addStroke(toast, style.color, 1.5, 1)
	local toastScale = new("UIScale", { Scale = 0.86 }, toast)

	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.new(0, 9, 0, 9),
		BackgroundColor3 = style.color,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, toast)
	addCorner(dot, 5)

	local label = new("TextLabel", {
		Name = "ToastLabel",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 34, 0, 0),
		Size = UDim2.new(1, -48, 1, 0),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextScaled = true,
		TextColor3 = COLORS.white,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
	}, toast)
	addTextConstraint(label, 15, 11)

	table.insert(activeToasts, toast)
	while #activeToasts > 4 do
		local oldest = table.remove(activeToasts, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end

	local inInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(toast, inInfo, { BackgroundTransparency = 0.1 }):Play()
	TweenService:Create(toastScale, inInfo, { Scale = 1 }):Play()
	TweenService:Create(toastStroke, inInfo, { Transparency = 0.35 }):Play()
	TweenService:Create(dot, inInfo, { BackgroundTransparency = 0 }):Play()
	TweenService:Create(label, inInfo, { TextTransparency = 0 }):Play()

	if kind == "warn" then
		playSound(SOUND_HIT, 0.18, 0.62)
	elseif kind == "upgrade" or kind == "heart" or kind == "daily" then
		playSound(SOUND_UPGRADE, 0.36, kind == "heart" and 0.82 or 1)
	end

	task.delay(3.2, function()
		if not toast.Parent then
			return
		end
		local outInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(toast, outInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(toastStroke, outInfo, { Transparency = 1 }):Play()
		TweenService:Create(dot, outInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(label, outInfo, { TextTransparency = 1 }):Play()
		task.wait(0.34)
		removeFromList(activeToasts, toast)
		toast:Destroy()
	end)
end

-- ===========================================================================
-- Big centre banner
-- ===========================================================================

local bannerFrame = new("Frame", {
	Name = "Banner",
	AnchorPoint = Vector2.new(0.5, 0.36),
	Position = UDim2.new(0.5, 0, 0.36, 0),
	Size = UDim2.new(0, 780, 0, 114),
	BackgroundColor3 = COLORS.ink,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 61,
}, hud)
addCorner(bannerFrame, 22)
local bannerStroke = addStroke(bannerFrame, COLORS.gold, 2, 1)
local bannerScale = new("UIScale", { Scale = 1 }, bannerFrame)
local bannerAccent = new("Frame", {
	Name = "BannerAccent",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.new(0.42, 0, 0, 4),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	BackgroundTransparency = 1,
}, bannerFrame)
addCorner(bannerAccent, 2)

local bannerTitle = new("TextLabel", {
	Name = "BannerTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 12),
	Size = UDim2.new(1, -32, 0, 52),
	Font = Enum.Font.GothamBlack,
	TextSize = 44,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	TextTransparency = 1,
	Text = "",
}, bannerFrame)
addTextConstraint(bannerTitle, 44, 22)

local bannerSubtitle = new("TextLabel", {
	Name = "BannerSubtitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 66),
	Size = UDim2.new(1, -32, 0, 34),
	Font = Enum.Font.GothamBold,
	TextSize = 17,
	TextScaled = true,
	TextColor3 = COLORS.white,
	TextTransparency = 1,
	TextWrapped = true,
	Text = "",
}, bannerFrame)
addTextConstraint(bannerSubtitle, 17, 11)

local bannerToken = 0

local function showBanner(title, subtitle, theme)
	local style = BANNER_STYLES[theme] or { color = COLORS.gold, pitch = 1 }
	bannerToken += 1
	local token = bannerToken

	bannerFrame.Visible = true
	bannerFrame.BackgroundTransparency = 1
	bannerStroke.Color = style.color
	bannerStroke.Transparency = 1
	bannerAccent.BackgroundColor3 = style.color
	bannerAccent.BackgroundTransparency = 1
	bannerScale.Scale = 0.9
	bannerTitle.Text = title or ""
	bannerTitle.TextColor3 = style.color
	bannerTitle.TextTransparency = 1
	bannerSubtitle.Text = subtitle or ""
	bannerSubtitle.TextTransparency = 1

	local inInfo = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(bannerFrame, inInfo, { BackgroundTransparency = 0.14 }):Play()
	TweenService:Create(bannerStroke, TweenInfo.new(0.25), { Transparency = 0.15 }):Play()
	TweenService:Create(bannerAccent, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(bannerScale, inInfo, { Scale = 1 }):Play()
	TweenService:Create(bannerTitle, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	TweenService:Create(bannerSubtitle, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()

	playSound(SOUND_UPGRADE, 0.5, style.pitch or 1)

	task.delay(3.8, function()
		if token ~= bannerToken then
			return
		end
		local outInfo = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(bannerFrame, outInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(bannerStroke, outInfo, { Transparency = 1 }):Play()
		TweenService:Create(bannerAccent, outInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(bannerTitle, outInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(bannerSubtitle, outInfo, { TextTransparency = 1 }):Play()
		task.wait(0.38)
		if token == bannerToken then
			bannerFrame.Visible = false
		end
	end)
end

-- ===========================================================================
-- Bottom panels: hint pill, target block, camp station
-- ===========================================================================

local hintPill = new("Frame", {
	Name = "HintPill",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -94),
	Size = UDim2.new(0, 460, 0, 38),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.16,
	BorderSizePixel = 0,
	Visible = true,
}, hud)
addCorner(hintPill, 19)
addStroke(hintPill, COLORS.white, 1, 0.85)
addPanelGradient(hintPill, 19)

local hintLabel = new("TextLabel", {
	Name = "Hint",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 0),
	Size = UDim2.new(1, -32, 1, 0),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextScaled = true,
	TextColor3 = Color3.fromRGB(232, 234, 244),
	Text = "",
}, hintPill)
addTextConstraint(hintLabel, 13, 10)

local targetPanel = new("Frame", {
	Name = "TargetPanel",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -94),
	Size = UDim2.new(0, 400, 0, 66),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	Visible = false,
}, hud)
addCorner(targetPanel, 18)
local targetStroke = addStroke(targetPanel, COLORS.cyan, 1.6, 0.3)
addPanelGradient(targetPanel, 18)

local targetIcon = new("Frame", {
	Position = UDim2.new(0, 14, 0, 14),
	Size = UDim2.new(0, 38, 0, 38),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
}, targetPanel)
addCorner(targetIcon, 10)
addStroke(targetIcon, COLORS.white, 1.5, 0.45)

local targetName = new("TextLabel", {
	Name = "TargetName",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 62, 0, 8),
	Size = UDim2.new(1, -204, 0, 23),
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextScaled = true,
	TextColor3 = COLORS.white,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Block",
}, targetPanel)
addTextConstraint(targetName, 18, 13)

local targetMeta = new("TextLabel", {
	Name = "TargetMeta",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 62, 0, 31),
	Size = UDim2.new(1, -204, 0, 17),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Sells for $1",
}, targetPanel)

local targetHpLabel = new("TextLabel", {
	Name = "TargetHp",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 9),
	Size = UDim2.new(0, 124, 0, 19),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = COLORS.white,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "HP 1 / 1",
}, targetPanel)

local targetHpBg = new("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 34),
	Size = UDim2.new(0, 118, 0, 9),
	BackgroundColor3 = Color3.fromRGB(12, 12, 20),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, targetPanel)
addCorner(targetHpBg, 5)
local targetHpFill = new("Frame", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
}, targetHpBg)
addCorner(targetHpFill, 5)

local stationPanel = new("Frame", {
	Name = "StationPanel",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -94),
	Size = UDim2.new(0, 356, 0, 80),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	Visible = false,
}, hud)
addCorner(stationPanel, 18)
local stationStroke = addStroke(stationPanel, COLORS.gold, 1.6, 0.3)
addPanelGradient(stationPanel, 18)

local stationTitle = new("TextLabel", {
	Name = "StationTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 6),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "PICKAXE FORGE",
}, stationPanel)

local stationDetail = new("TextLabel", {
	Name = "StationDetail",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 21),
	Size = UDim2.new(1, -166, 0, 22),
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextScaled = true,
	TextColor3 = COLORS.white,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Next: Iron Pickaxe",
}, stationPanel)
addTextConstraint(stationDetail, 16, 12)

local stationCost = new("TextLabel", {
	Name = "StationCost",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 20),
	Size = UDim2.new(0, 128, 0, 24),
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextScaled = true,
	TextColor3 = COLORS.green,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "150 Coins",
}, stationPanel)
addTextConstraint(stationCost, 15, 9)

-- v15 QoL: extra line for stations that can show swing-area numbers (the
-- Forge shows how big the next pickaxe's dig is here and at the summit).
stationArea = new("TextLabel", {
	Name = "StationArea",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 45),
	Size = UDim2.new(1, -32, 0, 13),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextScaled = true,
	TextColor3 = COLORS.cyan,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
}, stationPanel)
addTextConstraint(stationArea, 10, 8)

local stationStatus = new("TextLabel", {
	Name = "StationStatus",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 60),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextScaled = true,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
}, stationPanel)
addTextConstraint(stationStatus, 11, 9)

-- ===========================================================================
-- Mobile controls: centre reticle + MINE button
-- ===========================================================================

local reticle = new("Frame", {
	Name = "Reticle",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 14, 0, 14),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = isTouch,
	ZIndex = 3,
}, hud)
addCorner(reticle, 7)
addStroke(reticle, COLORS.white, 1.6, 0.5)
local reticleDot = new("Frame", {
	Name = "Dot",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 4, 0, 4),
	BackgroundColor3 = COLORS.white,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	ZIndex = 4,
}, reticle)
addCorner(reticleDot, 2)
addStroke(reticleDot, COLORS.ink, 1, 0.35)

local mineButton = new("TextButton", {
	Name = "MineButton",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -74, 1, -160),
	Size = UDim2.new(0, 106, 0, 106),
	BackgroundColor3 = COLORS.gold,
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Active = true,
	Font = Enum.Font.GothamBlack,
	TextSize = 22,
	TextColor3 = COLORS.ink,
	Text = "MINE",
	Visible = isTouch,
	ZIndex = 5,
}, hud)
addCorner(mineButton, 53)
addStroke(mineButton, COLORS.white, 3, 0.35)

-- Shown only while the server says you are sitting in a rig cab (Excavator or
-- Giant Drill). WASD / phone thumbstick / gamepad stick drive it; this hops
-- you back out. The text flips to name whichever rig you are in.
local exitRigButton = new("TextButton", {
	Name = "ExitRigButton",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -148),
	Size = UDim2.new(0, 188, 0, 42),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = COLORS.ink,
	Text = "EXIT EXCAVATOR",
	Visible = false,
	ZIndex = 6,
}, hud)
addCorner(exitRigButton, 12)
addStroke(exitRigButton, COLORS.white, 1.5, 0.5)
addPressFeedback(exitRigButton, 1.03)

-- v15 QoL: "Return to camp" / unstuck button, bottom-right corner. Only shown
-- during a run; the server enforces a 25-second cooldown and teleports you to
-- camp. Global: the main chunk is at its local limit.
returnState = { readyAt = 0, lastPhase = "" }
returnCampButton = new("TextButton", {
	Name = "ReturnCampButton",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -14, 1, -18),
	Size = UDim2.new(0, 158, 0, 34),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 12,
	TextColor3 = COLORS.ink,
	Text = "RETURN TO CAMP",
	Visible = false,
	ZIndex = 6,
}, hud)
addCorner(returnCampButton, 17)
addStroke(returnCampButton, COLORS.white, 1.5, 0.45)
addPressFeedback(returnCampButton, 1.03)

-- ===========================================================================
-- Help modal
-- ===========================================================================

local modalOverlay = new("Frame", {
	Name = "HelpOverlay",
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Visible = false,
	Active = true,
	ZIndex = 40,
}, hud)

local modalCard = new("Frame", {
	Name = "HelpCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 620, 0, 560),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	ZIndex = 41,
}, modalOverlay)
addCorner(modalCard, 22)
addStroke(modalCard, COLORS.gold, 1.8, 0.3)
addPanelGradient(modalCard, 22)

local modalTitle = new("TextLabel", {
	Name = "ModalTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 14),
	Size = UDim2.new(1, -40, 0, 32),
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = COLORS.gold,
	Text = "How to play",
	ZIndex = 42,
}, modalCard)

local modalSubtitle = new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 46),
	Size = UDim2.new(1, -40, 0, 16),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = COLORS.muted,
	Text = "Dig ore, upgrade your gear, chase the Mountain Heart.",
	ZIndex = 42,
}, modalCard)

local modalBody = new("ScrollingFrame", {
	Name = "HelpBody",
	Position = UDim2.new(0, 20, 0, 70),
	Size = UDim2.new(1, -40, 1, -200),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = COLORS.gold,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 42,
}, modalCard)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 5),
}, modalBody)

local helpDotColors = {
	Color3.fromRGB(200, 146, 255),
	Color3.fromRGB(255, 190, 80),
	Color3.fromRGB(120, 235, 150),
	Color3.fromRGB(255, 190, 80),
	Color3.fromRGB(110, 225, 255),
	Color3.fromRGB(255, 112, 164),
	Color3.fromRGB(255, 150, 60),
	Color3.fromRGB(255, 146, 86),
	Color3.fromRGB(150, 222, 255),
	Color3.fromRGB(96, 160, 255),
}

-- Rows grow with their text and keep a padded card, so long tips never
-- overlap the next row or the footnote.
local function addHelpRow(markup, order)
	local row = new("Frame", {
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ZIndex = 43,
	}, modalBody)
	addCorner(row, 10)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 9),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, row)
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 0, 0, 4),
		Size = UDim2.new(0, 7, 0, 7),
		BackgroundColor3 = helpDotColors[order] or COLORS.gold,
		BorderSizePixel = 0,
		ZIndex = 44,
	}, row)
	addCorner(dot, 4)
	local label = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 0),
		Size = UDim2.new(1, -16, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = COLORS.text,
		RichText = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = markup,
		ZIndex = 44,
	}, row)
	return label
end

local mineRowText
if preferTouch then
	mineRowText =
		'<font color="#FFBE50"><b>MINE</b></font>  Aim with the center dot, then hold the MINE button to dig. Every pickaxe digs a patch of blocks in one swing: better pickaxes dig wider, and the higher you climb the smaller the patch gets. The glowing outlines preview every block the swing will hit. If you get stuck, tap RETURN TO CAMP (bottom-right).'
elseif isGamepad and not hasKeyboard then
	mineRowText =
		'<font color="#FFBE50"><b>MINE</b></font>  Hold X (gamepad) while looking at a mountain block. Every pickaxe digs a patch of blocks in one swing: better pickaxes dig wider, and the higher you climb the smaller the patch gets. The glowing outlines preview every block the swing will hit. If you get stuck, press RETURN TO CAMP (bottom-right) with the mouse.'
else
	mineRowText =
		'<font color="#FFBE50"><b>MINE</b></font>  Hold left click on any mountain block within reach. Every pickaxe digs a patch of blocks in one swing: better pickaxes dig wider, and the higher you climb the smaller the patch gets. The glowing outlines preview every block the swing will hit. Stuck? Click RETURN TO CAMP (bottom-right) to warp back to camp.'
end

addHelpRow(
	'<font color="#C892FF"><b>LOBBY</b></font>  Step into the glowing circle on the right to roll the Mystery Case with Cash. Visit the Pickaxe Workshop on the left for permanent grades. Open the <b>MOUNTAINS</b> menu on the left side of the screen (or press M) to choose your mountain, then pick a difficulty pad to start.',
	1
)
addHelpRow(mineRowText, 2)
addHelpRow(
	'<font color="#78EB96"><b>SELL</b></font>  Walk up to the Ore Smelter at camp. It smokes and sells your ore for Coins - the money used in the mountain.',
	3
)
addHelpRow(
	"<font color=\"#FFBE50\"><b>UPGRADE</b></font>  With Coins in the mountain: Forge temporary tiers (Wooden to Diamond, resets after each run) - the Forge panel previews the next tier's swing area at the base and at the summit - plus Backpack Tent and Boots. With Cash in the lobby: Pickaxe Workshop permanently makes any tier Reinforced, then Military Grade, and sells the Excavator and Drill Power Tools (hotbar mining tools - not the camp vehicles: Excavator 5x5 dig, Drill one-hits the Heart). Break new mountains' Hearts to earn the Quake Hammer (5x5 dig) and Frost Laser (160-damage beam). Switch tools from the hotbar. Higher and deeper blocks are tougher, and later mountains are tougher still.",
	4
)
addHelpRow(
	'<font color="#6EE1FF"><b>HEIGHT &amp; TIMER</b></font>  The top-right panel shows your Layer, how many metres are left to the summit and an arrow pointing the way (it points at the Smelter when your backpack is full). Easy 30:00, Medium 20:00, Hard 15:00. At Results, unspent Coins are banked as Cash and you see the Cash you earned plus the % of the mountain destroyed.',
	5
)
addHelpRow(
	'<font color="#FF70A4"><b>SUMMIT &amp; HEART</b></font>  Every summit flag pays Coins: +150 on Verdant Peak up to +600 on Emberforge. Each Mountain Heart is worth more too (1,500 up to 4,125 Coins) and is banked as Cash when the run ends.',
	6
)
addHelpRow(
	'<font color="#FF9640"><b>DRIVE</b></font>  Three drivable machines wait in the bays beside camp: the Excavator (bucket digs on its own when you push into the mountain), the Giant Drill (W/S drive, A/D steer, and HOLD left click / MINE / X to make the drill bore a huge tunnel) and the Mole Tank (push the plough into the mountain to plough a trench). Press E at a machine to open its menu - buy it with lobby Cash, then choose DRIVE. E at the cab or EXIT hops back out.',
	7
)
addHelpRow(
	'<font color="#FF9256"><b>MOUNTAINS</b></font>  Four mountains grow taller, bigger and richer: Verdant Peak, Crimson Mesa, Frostspire and Emberforge. Open the MOUNTAINS side menu in the lobby (click the tab on the left or press M) to see each peak and select what your whole server digs next. To unlock the next one, reach the current summit AND break its Mountain Heart (the glowing centre block deep in the mountain).',
	8
)
addHelpRow(
	'<font color="#96DEFF"><b>RELICS &amp; REWARDS</b></font>  Each new mountain hides new ores (Copper, Silver, Obsidian) and one unique buried Relic - Sunstone, Aurora Shard or Ember Sigil - worth Coins and Crystals straight to your wallet. Its Mountain Heart also awards permanent gear: Quake Hammer, Frost Laser, and the Ember Core (+12% Coins forever).',
	9
)
addHelpRow(
	'<font color="#60A0FF"><b>CRYSTALS &amp; SKILLS</b></font>  Rare blue Crystals hide inside the mountain - they fly to the wallet top-left instead of the backpack. Spend them at the Crystal Shrine (or the SKILLS button) in the lobby on permanent skill-tree upgrades like Swift Boots I-V, swing speed, auto-drill and more. They work on every mountain.',
	10
)

local modalFootnote = new("TextLabel", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 20, 1, -80),
	Size = UDim2.new(1, -40, 0, 44),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = COLORS.muted,
	TextWrapped = true,
	Text = "Coins earned in the mountain become Cash in the lobby at Results. Spend Coins on temporary tiers and camp upgrades, or bank them for permanent grades, Power Tools and the camp vehicles. Later mountains hide Relics and award the Quake Hammer, Frost Laser and Ember Core. Case rolls cost $150 Cash.",
	ZIndex = 42,
}, modalCard)

local modalButton = new("TextButton", {
	Name = "LetsDig",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -20),
	Size = UDim2.new(0, 200, 0, 42),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = COLORS.ink,
	Text = "LET'S DIG",
	ZIndex = 42,
}, modalCard)
addCorner(modalButton, 12)
addStroke(modalButton, COLORS.white, 1.5, 0.55)
addPressFeedback(modalButton, 1.03)

-- ===========================================================================
-- Results overlay (shown when a run ends)
-- ===========================================================================

local resultsOverlay = new("Frame", {
	Name = "ResultsOverlay",
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Visible = false,
	Active = true,
	ZIndex = 46,
}, hud)

local resultsCard = new("Frame", {
	Name = "ResultsCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 560, 0, 500),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	ZIndex = 47,
}, resultsOverlay)
addCorner(resultsCard, 22)
local resultsStroke = addStroke(resultsCard, COLORS.gold, 1.8, 0.3)
addPanelGradient(resultsCard, 22)

local resultsTitle = new("TextLabel", {
	Name = "ResultsTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 10),
	Size = UDim2.new(1, -40, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 28,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "RUN COMPLETE!",
	ZIndex = 48,
}, resultsCard)
addTextConstraint(resultsTitle, 28, 18)

local resultsSubtitle = new("TextLabel", {
	Name = "ResultsSubtitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 42),
	Size = UDim2.new(1, -40, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextScaled = true,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "EASY RUN - 30:00",
	ZIndex = 48,
}, resultsCard)
addTextConstraint(resultsSubtitle, 12, 8)

local resultsBody = new("ScrollingFrame", {
	Name = "ResultsBody",
	Position = UDim2.new(0, 20, 0, 64),
	Size = UDim2.new(1, -40, 1, -134),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = COLORS.gold,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 48,
}, resultsCard)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 8),
}, resultsBody)

local resultsCashCard = new("Frame", {
	Size = UDim2.new(1, -8, 0, 84),
	BackgroundColor3 = COLORS.row,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	LayoutOrder = 1,
	ZIndex = 49,
}, resultsBody)
addCorner(resultsCashCard, 14)
new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 8),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "CASH EARNED THIS RUN",
	ZIndex = 50,
}, resultsCashCard)
local resultsCash = new("TextLabel", {
	Name = "ResultsCash",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 24),
	Size = UDim2.new(1, -32, 0, 48),
	Font = Enum.Font.GothamBlack,
	TextSize = 40,
	TextScaled = true,
	TextColor3 = COLORS.green,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "+$0",
	ZIndex = 50,
}, resultsCashCard)
addTextConstraint(resultsCash, 40, 24)

local resultsPercentCard = new("Frame", {
	Size = UDim2.new(1, -8, 0, 84),
	BackgroundColor3 = COLORS.row,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	LayoutOrder = 2,
	ZIndex = 49,
}, resultsBody)
addCorner(resultsPercentCard, 14)
new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 8),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "MOUNTAIN DESTROYED",
	ZIndex = 50,
}, resultsPercentCard)
local resultsPercent = new("TextLabel", {
	Name = "ResultsPercent",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 22),
	Size = UDim2.new(0.5, -16, 0, 38),
	Font = Enum.Font.GothamBlack,
	TextSize = 32,
	TextScaled = true,
	TextColor3 = COLORS.cyan,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "0.0%",
	ZIndex = 50,
}, resultsPercentCard)
addTextConstraint(resultsPercent, 32, 20)
local resultsPercentBarBg = new("Frame", {
	Position = UDim2.new(0, 16, 0, 66),
	Size = UDim2.new(1, -32, 0, 8),
	BackgroundColor3 = Color3.fromRGB(12, 12, 20),
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	ZIndex = 50,
}, resultsPercentCard)
addCorner(resultsPercentBarBg, 4)
local resultsPercentFill = new("Frame", {
	Size = UDim2.new(0, 0, 1, 0),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
	ZIndex = 51,
}, resultsPercentBarBg)
addCorner(resultsPercentFill, 4)
new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 225, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 235, 150)),
	}),
}, resultsPercentFill)

local resultsBreakdown = new("TextLabel", {
	Name = "ResultsBreakdown",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -8, 0, 120),
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextColor3 = COLORS.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextWrapped = true,
	Text = "",
	LayoutOrder = 3,
	ZIndex = 49,
}, resultsBody)

local resultsButton = new("TextButton", {
	Name = "ResultsButton",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -18),
	Size = UDim2.new(1, -40, 0, 44),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextScaled = true,
	TextColor3 = COLORS.ink,
	Text = "COLLECT & RETURN TO LOBBY",
	ZIndex = 48,
}, resultsCard)
addCorner(resultsButton, 12)
addStroke(resultsButton, COLORS.white, 1.5, 0.55)
addPressFeedback(resultsButton, 1.02)
addTextConstraint(resultsButton, 15, 11)

-- ===========================================================================
-- Mystery Case overlay (opens when standing in the lobby circle)
-- ===========================================================================

local caseOverlay = new("Frame", {
	Name = "CaseOverlay",
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Visible = false,
	Active = true,
	ZIndex = 44,
}, hud)

local caseCard = new("Frame", {
	Name = "CaseCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 620, 0, 540),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	ZIndex = 45,
}, caseOverlay)
addCorner(caseCard, 22)
addStroke(caseCard, COLORS.purple, 1.8, 0.3)
addPanelGradient(caseCard, 22)

local caseTitle = new("TextLabel", {
	Name = "CaseTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 14),
	Size = UDim2.new(1, -210, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextScaled = true,
	TextColor3 = COLORS.purple,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "MYSTERY CASE",
	ZIndex = 46,
}, caseCard)
addTextConstraint(caseTitle, 26, 16)

local caseCash = new("TextLabel", {
	Name = "CaseCash",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -58, 0, 16),
	Size = UDim2.new(0, 144, 0, 26),
	Font = Enum.Font.GothamBlack,
	TextSize = 22,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "$0",
	ZIndex = 46,
}, caseCard)

local caseCloseButton = new("TextButton", {
	Name = "CaseCloseButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 12),
	Size = UDim2.new(0, 34, 0, 34),
	BackgroundColor3 = COLORS.row,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = COLORS.white,
	Text = "X",
	ZIndex = 46,
}, caseCard)
addCorner(caseCloseButton, 17)
addPressFeedback(caseCloseButton)

local caseSubtitle = new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 44),
	Size = UDim2.new(1, -40, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextScaled = true,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Roll for Cash or a boost - $150 Cash per roll",
	ZIndex = 46,
}, caseCard)
addTextConstraint(caseSubtitle, 12, 8)

local caseBody = new("ScrollingFrame", {
	Name = "CaseBody",
	Position = UDim2.new(0, 20, 0, 64),
	Size = UDim2.new(1, -40, 1, -62),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = COLORS.purple,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 46,
}, caseCard)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 8),
}, caseBody)

local caseVisual = new("Frame", {
	Name = "CaseVisual",
	Size = UDim2.new(0, 190, 0, 116),
	BackgroundTransparency = 1,
	LayoutOrder = 1,
	ZIndex = 47,
}, caseBody)

local caseBox = new("Frame", {
	Name = "CaseBox",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 150, 0, 92),
	BackgroundColor3 = Color3.fromRGB(48, 50, 64),
	BorderSizePixel = 0,
	ZIndex = 48,
}, caseVisual)
addCorner(caseBox, 12)
addStroke(caseBox, COLORS.gold, 2.5, 0.1)

local caseLidVisual = new("Frame", {
	Name = "CaseLidVisual",
	Position = UDim2.new(0, -5, 0, -14),
	Size = UDim2.new(1, 10, 0, 34),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	ZIndex = 49,
}, caseBox)
addCorner(caseLidVisual, 8)

for _, bandX in ipairs({ 0.2, 0.76 }) do
	new("Frame", {
		Position = UDim2.new(bandX, 0, 0, 0),
		Size = UDim2.new(0, 12, 1, 0),
		BackgroundColor3 = COLORS.gold,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 49,
	}, caseBox)
end

local caseLockVisual = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 4),
	Size = UDim2.new(0, 36, 0, 36),
	BackgroundColor3 = COLORS.cyan,
	BorderSizePixel = 0,
	ZIndex = 50,
}, caseBox)
addCorner(caseLockVisual, 18)
addStroke(caseLockVisual, COLORS.ink, 2, 0.2)
local caseLockCore = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 12, 0, 12),
	BackgroundColor3 = COLORS.white,
	BorderSizePixel = 0,
	ZIndex = 51,
}, caseLockVisual)
addCorner(caseLockCore, 6)

local caseRollButton = new("TextButton", {
	Name = "CaseRollButton",
	Size = UDim2.new(0, 280, 0, 46),
	BackgroundColor3 = COLORS.gold,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextScaled = true,
	TextColor3 = COLORS.ink,
	Text = "ROLL - $150",
	LayoutOrder = 2,
	ZIndex = 47,
}, caseBody)
addCorner(caseRollButton, 12)
addStroke(caseRollButton, COLORS.white, 1.5, 0.55)
addPressFeedback(caseRollButton, 1.03)
addTextConstraint(caseRollButton, 16, 12)

local caseResultBanner = new("Frame", {
	Name = "CaseResultBanner",
	Size = UDim2.new(1, -8, 0, 58),
	BackgroundColor3 = COLORS.row,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Visible = false,
	LayoutOrder = 3,
	ZIndex = 47,
}, caseBody)
addCorner(caseResultBanner, 12)
local caseResultStroke = addStroke(caseResultBanner, COLORS.gold, 1.6, 0.25)
local caseResultTitle = new("TextLabel", {
	Name = "CaseResultTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 6),
	Size = UDim2.new(1, -20, 0, 22),
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	Text = "YOU GOT: CASH",
	ZIndex = 48,
}, caseResultBanner)
addTextConstraint(caseResultTitle, 18, 12)
local caseResultSub = new("TextLabel", {
	Name = "CaseResultSub",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 29),
	Size = UDim2.new(1, -20, 0, 20),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextScaled = true,
	TextColor3 = COLORS.white,
	Text = "+$200",
	ZIndex = 48,
}, caseResultBanner)
addTextConstraint(caseResultSub, 13, 9)

local caseBoosts = new("TextLabel", {
	Name = "CaseBoosts",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -8, 0, 20),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = COLORS.purple,
	Text = "Lucky Charms: 0  |  Time Boosts: 0",
	LayoutOrder = 4,
	ZIndex = 47,
}, caseBody)

local caseRewardsHeader = new("TextLabel", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -8, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "POSSIBLE REWARDS",
	LayoutOrder = 5,
	ZIndex = 47,
}, caseBody)

for index, reward in ipairs(Shared.Case.Rewards) do
	local row = new("Frame", {
		Size = UDim2.new(1, -8, 0, 32),
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		LayoutOrder = 5 + index,
		ZIndex = 47,
	}, caseBody)
	addCorner(row, 8)
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.new(0, 10, 0, 10),
		BackgroundColor3 = reward.Color,
		BorderSizePixel = 0,
		ZIndex = 48,
	}, row)
	addCorner(dot, 5)
	local text = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 28, 0, 0),
		Size = UDim2.new(1, -92, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextScaled = true,
		TextColor3 = COLORS.text,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.format(
			'<font color="%s"><b>%s</b></font>  -  %s',
			colorToHex(reward.Color),
			reward.Name,
			reward.Blurb
		),
		ZIndex = 48,
	}, row)
	addTextConstraint(text, 13, 9)
	local odds = new("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 56, 1, 0),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = tostring(reward.Weight) .. "%",
		ZIndex = 48,
	}, row)
end

local caseFooter = new("TextLabel", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.new(1, -40, 0, 16),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = COLORS.muted,
	Text = "Step out of the circle or press X to close",
	ZIndex = 46,
}, caseCard)

-- ===========================================================================
-- Pickaxe Workshop overlay (permanent grades, paid with lobby Cash)
-- ===========================================================================

local pickMenuOverlay = new("Frame", {
	Name = "PickaxeOverlay",
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Visible = false,
	Active = true,
	ZIndex = 42,
}, hud)

local pickMenuCard = new("Frame", {
	Name = "PickaxeCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 640, 0, 600),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	ZIndex = 43,
}, pickMenuOverlay)
addCorner(pickMenuCard, 22)
addStroke(pickMenuCard, COLORS.gold, 1.8, 0.3)
addPanelGradient(pickMenuCard, 22)

local pickMenuTitle = new("TextLabel", {
	Name = "PickaxeTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 12),
	Size = UDim2.new(1, -200, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextScaled = true,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "PICKAXE WORKSHOP",
	ZIndex = 44,
}, pickMenuCard)
addTextConstraint(pickMenuTitle, 26, 16)

local pickMenuCash = new("TextLabel", {
	Name = "PickaxeCash",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -58, 0, 15),
	Size = UDim2.new(0, 150, 0, 26),
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = COLORS.gold,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "$0 CASH",
	ZIndex = 44,
}, pickMenuCard)

local pickMenuCloseButton = new("TextButton", {
	Name = "PickaxeCloseButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 12),
	Size = UDim2.new(0, 34, 0, 34),
	BackgroundColor3 = COLORS.row,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = COLORS.white,
	Text = "X",
	ZIndex = 44,
}, pickMenuCard)
addCorner(pickMenuCloseButton, 17)
addPressFeedback(pickMenuCloseButton)

local pickMenuSubtitle = new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 42),
	Size = UDim2.new(1, -40, 0, 15),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextScaled = true,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Permanent grades, Power Tools and earned gear from lobby Cash. Temporary Wooden-to-Diamond tiers are bought with Coins at the mountain Forge each run.",
	ZIndex = 44,
}, pickMenuCard)
addTextConstraint(pickMenuSubtitle, 12, 8)

local pickMenuBody = new("ScrollingFrame", {
	Name = "PickaxeBody",
	Position = UDim2.new(0, 20, 0, 64),
	Size = UDim2.new(1, -40, 1, -108),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = COLORS.gold,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 44,
}, pickMenuCard)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 8),
}, pickMenuBody)

local pickMenuRows = {}
for tierIndex, base in ipairs(Shared.Pickaxes) do
	local card = new("Frame", {
		Name = "PickaxeRow" .. tierIndex,
		Size = UDim2.new(1, -8, 0, 102),
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = tierIndex,
		ZIndex = 45,
		ClipsDescendants = true,
	}, pickMenuBody)
	addCorner(card, 12)
	local accent = new("Frame", {
		Name = "Accent",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, 6, 1, 0),
		BackgroundColor3 = base.HeadColor,
		BorderSizePixel = 0,
		ZIndex = 46,
	}, card)
	local nameLabel = new("TextLabel", {
		Name = "Name",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 6),
		Size = UDim2.new(1, -190, 0, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextScaled = true,
		TextColor3 = COLORS.white,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 46,
	}, card)
	addTextConstraint(nameLabel, 15, 11)
	local badgeLabel = new("TextLabel", {
		Name = "Badge",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.new(0, 156, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 46,
	}, card)
	local statsLabel = new("TextLabel", {
		Name = "Stats",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 27),
		Size = UDim2.new(1, -28, 0, 15),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 46,
	}, card)
	local previewLabel = new("TextLabel", {
		Name = "Preview",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 43),
		Size = UDim2.new(1, -28, 0, 14),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 46,
	}, card)
	local actionButton = new("TextButton", {
		Name = "Action",
		Position = UDim2.new(0, 16, 0, 64),
		Size = UDim2.new(1, -32, 0, 30),
		BackgroundColor3 = COLORS.gold,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		TextScaled = true,
		TextColor3 = COLORS.ink,
		Text = "REINFORCE - $60 CASH",
		ZIndex = 46,
	}, card)
	addCorner(actionButton, 9)
	addTextConstraint(actionButton, 13, 9)

	local rowRef = {
		card = card,
		accent = accent,
		nameLabel = nameLabel,
		badgeLabel = badgeLabel,
		statsLabel = statsLabel,
		previewLabel = previewLabel,
		actionButton = actionButton,
		actionKind = "none",
	}
	actionButton.Activated:Connect(function()
		if rowRef.actionKind == "upgrade" then
			PickaxeActionEvent:FireServer("upgrade", tierIndex)
		end
	end)
	pickMenuRows[tierIndex] = rowRef
end

-- Endgame power tools: permanent one-time buys that sit in the hotbar next
-- to the Pickaxe. Both beat the strongest pickaxe (Military Grade Diamond).
local powerToolRows = {}
for orderIndex, key in ipairs(Shared.PowerToolOrder) do
	local def = Shared.PowerTools[key]
	local card = new("Frame", {
		Name = "PowerToolRow" .. key,
		Size = UDim2.new(1, -8, 0, 102),
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = 100 + orderIndex,
		ZIndex = 45,
		ClipsDescendants = true,
	}, pickMenuBody)
	addCorner(card, 12)
	local accent = new("Frame", {
		Name = "Accent",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, 6, 1, 0),
		BackgroundColor3 = def.Color,
		BorderSizePixel = 0,
		ZIndex = 46,
	}, card)
	local nameLabel = new("TextLabel", {
		Name = "Name",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 6),
		Size = UDim2.new(1, -190, 0, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextScaled = true,
		TextColor3 = COLORS.white,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = def.Name,
		ZIndex = 46,
	}, card)
	addTextConstraint(nameLabel, 15, 11)
	local badgeLabel = new("TextLabel", {
		Name = "Badge",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.new(0, 156, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "ENDGAME",
		ZIndex = 46,
	}, card)
	local statsLabel = new("TextLabel", {
		Name = "Stats",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 27),
		Size = UDim2.new(1, -28, 0, 15),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = def.StatsLine,
		ZIndex = 46,
	}, card)
	local previewLabel = new("TextLabel", {
		Name = "Preview",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 43),
		Size = UDim2.new(1, -28, 0, 14),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = def.Blurb,
		ZIndex = 46,
	}, card)
	local actionButton = new("TextButton", {
		Name = "Action",
		Position = UDim2.new(0, 16, 0, 64),
		Size = UDim2.new(1, -32, 0, 30),
		BackgroundColor3 = COLORS.gold,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		TextScaled = true,
		TextColor3 = COLORS.ink,
		Text = "BUY - $" .. formatNumber(def.Cost) .. " CASH",
		ZIndex = 46,
	}, card)
	addCorner(actionButton, 9)
	addTextConstraint(actionButton, 13, 9)

	local rowRef = {
		card = card,
		accent = accent,
		nameLabel = nameLabel,
		badgeLabel = badgeLabel,
		statsLabel = statsLabel,
		previewLabel = previewLabel,
		actionButton = actionButton,
		actionKind = "none",
		toolKey = key,
	}
	actionButton.Activated:Connect(function()
		if rowRef.actionKind == "buy_tool" then
			PickaxeActionEvent:FireServer("buy_tool", rowRef.toolKey)
		end
	end)
	powerToolRows[key] = rowRef
end

-- v11 passive equipment earned from later mountains' Mountain Hearts. Not a
-- hotbar tool: once owned it quietly boosts every run forever.
local equipmentRows = {}
for orderIndex, key in ipairs(Shared.EquipmentOrder) do
	local def = Shared.Equipment[key]
	local card = new("Frame", {
		Name = "EquipmentRow" .. key,
		Size = UDim2.new(1, -8, 0, 102),
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = 200 + orderIndex,
		ZIndex = 45,
		ClipsDescendants = true,
	}, pickMenuBody)
	addCorner(card, 12)
	local accent = new("Frame", {
		Name = "Accent",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, 6, 1, 0),
		BackgroundColor3 = def.Color,
		BorderSizePixel = 0,
		ZIndex = 46,
	}, card)
	local nameLabel = new("TextLabel", {
		Name = "Name",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 6),
		Size = UDim2.new(1, -190, 0, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextScaled = true,
		TextColor3 = COLORS.white,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = def.Name,
		ZIndex = 46,
	}, card)
	addTextConstraint(nameLabel, 15, 11)
	local badgeLabel = new("TextLabel", {
		Name = "Badge",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.new(0, 156, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "EQUIPMENT",
		ZIndex = 46,
	}, card)
	local statsLabel = new("TextLabel", {
		Name = "Stats",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 27),
		Size = UDim2.new(1, -28, 0, 15),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.format("Passive: +%d%% Coins on every run, forever", math.floor(def.CoinBonus * 100 + 0.5)),
		ZIndex = 46,
	}, card)
	local previewLabel = new("TextLabel", {
		Name = "Preview",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 43),
		Size = UDim2.new(1, -28, 0, 14),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = def.Blurb,
		ZIndex = 46,
	}, card)
	local actionButton = new("TextButton", {
		Name = "Action",
		Position = UDim2.new(0, 16, 0, 64),
		Size = UDim2.new(1, -32, 0, 30),
		BackgroundColor3 = COLORS.row,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		TextScaled = true,
		TextColor3 = COLORS.muted,
		Text = "LOCKED",
		ZIndex = 46,
	}, card)
	addCorner(actionButton, 9)
	addTextConstraint(actionButton, 13, 9)

	equipmentRows[key] = {
		card = card,
		accent = accent,
		nameLabel = nameLabel,
		badgeLabel = badgeLabel,
		statsLabel = statsLabel,
		previewLabel = previewLabel,
		actionButton = actionButton,
		equipKey = key,
	}
end

local pickMenuRule = new("Frame", {
	Name = "FooterRule",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 1, -40),
	Size = UDim2.new(1, -40, 0, 1),
	BackgroundColor3 = COLORS.white,
	BackgroundTransparency = 0.86,
	BorderSizePixel = 0,
	ZIndex = 44,
}, pickMenuCard)

local pickMenuFooter = new("TextLabel", {
	Name = "PickaxeFooter",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -8),
	Size = UDim2.new(1, -40, 0, 28),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = COLORS.muted,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "Grades apply whenever you reach a tier in a run. Power Tools are permanent and sit in your hotbar next to your Pickaxe.",
	ZIndex = 44,
}, pickMenuCard)

-- ===========================================================================
-- Miner Pass overlay: daily streak, daily contracts and 24 reward tiers
-- ===========================================================================

local passOverlay
local passCard
local refreshPassMini
local refreshPassUI

do
	local function compactReward(reward, includePassXp)
		if type(reward) ~= "table" then
			return ""
		end
		local bits = {}
		if (reward.Cash or 0) > 0 then
			table.insert(bits, "$" .. formatNumber(reward.Cash) .. " Cash")
		end
		if (reward.Charms or 0) > 0 then
			table.insert(bits, tostring(reward.Charms) .. " Charm" .. (reward.Charms == 1 and "" or "s"))
		end
		if (reward.TimeBoosts or 0) > 0 then
			table.insert(bits, tostring(reward.TimeBoosts) .. " Boost" .. (reward.TimeBoosts == 1 and "" or "s"))
		end
		if includePassXp and (reward.PassXp or 0) > 0 then
			table.insert(bits, tostring(reward.PassXp) .. " Pass XP")
		end
		return table.concat(bits, " + ")
	end

	local confettiColors = { COLORS.gold, COLORS.purple, COLORS.cyan, COLORS.green, COLORS.pink, COLORS.white }

	local function spawnConfetti(count)
		count = count or 24
		for index = 1, count do
			local color = confettiColors[((index - 1) % #confettiColors) + 1]
			local piece = new("Frame", {
				Name = "PassConfetti",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, math.random(-180, 180), 0.3, math.random(-24, 24)),
				Size = UDim2.new(0, math.random(5, 9), 0, math.random(9, 16)),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				Rotation = math.random(0, 360),
				ZIndex = 62,
			}, hud)
			addCorner(piece, 2)
			local drift = math.random(-280, 280)
			TweenService
				:Create(
					piece,
					TweenInfo.new(math.random(70, 120) / 100, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{
						Position = UDim2.new(0.5, drift, 0.9, math.random(-20, 40)),
						Rotation = piece.Rotation + math.random(-260, 260),
						BackgroundTransparency = 1,
					}
				)
				:Play()
			Debris:AddItem(piece, 1.7)
		end
	end

	passOverlay = new("Frame", {
		Name = "PassOverlay",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 52,
	}, hud)

	passCard = new("Frame", {
		Name = "PassCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 740, 0, 640),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		ZIndex = 53,
	}, passOverlay)
	addCorner(passCard, 22)
	local passCardStroke = addStroke(passCard, COLORS.purple, 1.8, 0.3)
	addPanelGradient(passCard, 22)

	local passTitle = new("TextLabel", {
		Name = "PassTitle",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 20, 0, 12),
		Size = UDim2.new(1, -150, 0, 32),
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextScaled = true,
		TextColor3 = COLORS.purple,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "MINER PASS",
		ZIndex = 54,
	}, passCard)
	addTextConstraint(passTitle, 26, 18)

	local passSubtitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 20, 0, 44),
		Size = UDim2.new(1, -40, 0, 16),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Earn XP from every block, run, summit and the Mountain Heart. Free rewards across 24 tiers.",
		ZIndex = 54,
	}, passCard)

	local passTierLabel = new("TextLabel", {
		Name = "PassTierLabel",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 20, 0, 66),
		Size = UDim2.new(0, 190, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "TIER 0 / 24",
		ZIndex = 54,
	}, passCard)

	local passXpText = new("TextLabel", {
		Name = "PassXpText",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 66),
		Size = UDim2.new(0, 320, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "0 / 36 XP to Tier 1",
		ZIndex = 54,
	}, passCard)

	local passXpBarBg = new("Frame", {
		Name = "PassXpBar",
		Position = UDim2.new(0, 20, 0, 88),
		Size = UDim2.new(1, -40, 0, 10),
		BackgroundColor3 = Color3.fromRGB(12, 12, 20),
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 54,
	}, passCard)
	addCorner(passXpBarBg, 5)
	local passXpFill = new("Frame", {
		Name = "PassXpFill",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = COLORS.purple,
		BorderSizePixel = 0,
		ZIndex = 55,
	}, passXpBarBg)
	addCorner(passXpFill, 5)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(140, 96, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 210)),
		}),
	}, passXpFill)

	local passCloseButton = new("TextButton", {
		Name = "PassCloseButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 12),
		Size = UDim2.new(0, 34, 0, 34),
		BackgroundColor3 = COLORS.row,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		TextColor3 = COLORS.white,
		Text = "X",
		ZIndex = 55,
	}, passCard)
	addCorner(passCloseButton, 17)
	addPressFeedback(passCloseButton)

	local passBody = new("ScrollingFrame", {
		Name = "PassBody",
		Position = UDim2.new(0, 16, 0, 106),
		Size = UDim2.new(1, -32, 1, -166),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = COLORS.purple,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 54,
	}, passCard)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, passBody)

	local function pulsePassCard(color)
		local tint = color or COLORS.gold
		passCardStroke.Color = tint
		passCardStroke.Transparency = 0
		TweenService:Create(
			passCardStroke,
			TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Transparency = 0.3 }
		):Play()
		task.delay(0.6, function()
			if passCardStroke.Transparency >= 0.29 then
				passCardStroke.Color = COLORS.purple
			end
		end)
	end

	local function celebratePassTier(tier)
		local message = string.format("Tier %d unlocked - open your Miner Pass to claim the reward!", tier)
		if bannerFrame.Visible then
			-- Never steal a summit / clear banner; just toast over it.
			showToast("Miner Pass: " .. message, "pass")
		else
			showBanner("MINER PASS", message, "pass")
		end
		spawnConfetti(26)
		pulsePassCard(COLORS.purple)
	end

	-- Daily login streak card -------------------------------------------------
	local dailyCard = new("Frame", {
		Name = "DailyCard",
		Size = UDim2.new(1, -8, 0, 136),
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		ZIndex = 54,
	}, passBody)
	addCorner(dailyCard, 14)
	addStroke(dailyCard, COLORS.gold, 1.4, 0.55)
	addPanelGradient(dailyCard, 14)

	local dailyTitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 10),
		Size = UDim2.new(0, 220, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "DAILY LOGIN STREAK",
		ZIndex = 55,
	}, dailyCard)

	local dailyStreakLabel = new("TextLabel", {
		Name = "DailyStreakLabel",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.new(0, 240, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "Streak: 1 day",
		ZIndex = 55,
	}, dailyCard)

	local dailyTiles = {}
	for day = 1, Shared.Daily.CycleDays do
		local reward = Shared.dailyReward(day)
		local tile = new("Frame", {
			Name = "DailyTile" .. day,
			Position = UDim2.new((day - 1) / 7, 4, 0, 32),
			Size = UDim2.new(1 / 7, -8, 0, 50),
			BackgroundColor3 = COLORS.panel,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 55,
		}, dailyCard)
		addCorner(tile, 9)
		local stroke = addStroke(tile, COLORS.white, 1.2, 0.7)
		local dayLabel = new("TextLabel", {
			Name = "DailyTileDay",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 3),
			Size = UDim2.new(1, 0, 0, 12),
			Font = Enum.Font.GothamBold,
			TextSize = 9,
			TextColor3 = COLORS.muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = "DAY " .. day,
			ZIndex = 56,
		}, tile)
		local mainLabel = new("TextLabel", {
			Name = "DailyTileMain",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 14),
			Size = UDim2.new(1, 0, 0, 18),
			Font = Enum.Font.GothamBlack,
			TextSize = 13,
			TextScaled = true,
			TextColor3 = COLORS.gold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = "$" .. formatNumber(reward.Cash or 0),
			ZIndex = 56,
		}, tile)
		addTextConstraint(mainLabel, 13, 7)
		local bonusBits = {}
		if (reward.Charms or 0) > 0 then
			table.insert(bonusBits, tostring(reward.Charms) .. " CHARM" .. (reward.Charms == 1 and "" or "S"))
		end
		if (reward.TimeBoosts or 0) > 0 then
			table.insert(bonusBits, tostring(reward.TimeBoosts) .. " BOOST" .. (reward.TimeBoosts == 1 and "" or "S"))
		end
		local bonusLabel = new("TextLabel", {
			Name = "DailyTileBonus",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 32),
			Size = UDim2.new(1, 0, 0, 13),
			Font = Enum.Font.GothamBold,
			TextSize = 8,
			TextScaled = true,
			TextColor3 = (reward.Charms or 0) > 0 and COLORS.pink or COLORS.cyan,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = table.concat(bonusBits, " + "),
			ZIndex = 56,
		}, tile)
		addTextConstraint(bonusLabel, 9, 6)
		dailyTiles[day] = {
			tile = tile,
			stroke = stroke,
			dayLabel = dayLabel,
			mainLabel = mainLabel,
			bonusLabel = bonusLabel,
		}
	end

	local dailyHint = new("TextLabel", {
		Name = "DailyHint",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 92),
		Size = UDim2.new(1, -210, 0, 32),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "Claim your daily reward!",
		ZIndex = 55,
	}, dailyCard)

	local dailyClaimButton = new("TextButton", {
		Name = "DailyClaimButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 90),
		Size = UDim2.new(0, 170, 0, 36),
		BackgroundColor3 = COLORS.gold,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		TextScaled = true,
		TextColor3 = COLORS.ink,
		Text = "CLAIM",
		ZIndex = 56,
	}, dailyCard)
	addCorner(dailyClaimButton, 12)
	addStroke(dailyClaimButton, COLORS.white, 1.2, 0.6)
	addPressFeedback(dailyClaimButton)
	addTextConstraint(dailyClaimButton, 13, 9)

	-- Daily contracts card ----------------------------------------------------
	local contractsCard = new("Frame", {
		Name = "ContractsCard",
		Size = UDim2.new(1, -8, 0, 196),
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		ZIndex = 54,
	}, passBody)
	addCorner(contractsCard, 14)
	addStroke(contractsCard, COLORS.cyan, 1.4, 0.55)
	addPanelGradient(contractsCard, 14)

	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 10),
		Size = UDim2.new(0, 220, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = COLORS.cyan,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "DAILY CONTRACTS",
		ZIndex = 55,
	}, contractsCard)

	new("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.new(0, 260, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "3 new contracts at 00:00 UTC",
		ZIndex = 55,
	}, contractsCard)

	local contractRows = {}
	for index = 1, Shared.Contracts.Count do
		local ref = {}
		local row = new("Frame", {
			Name = "ContractRow" .. index,
			Position = UDim2.new(0, 8, 0, 30 + (index - 1) * 52),
			Size = UDim2.new(1, -16, 0, 50),
			BackgroundColor3 = COLORS.panel,
			BackgroundTransparency = 0.22,
			BorderSizePixel = 0,
			ZIndex = 55,
		}, contractsCard)
		addCorner(row, 10)
		local questName = new("TextLabel", {
			Name = "QuestName",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 5),
			Size = UDim2.new(1, -132, 0, 16),
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextScaled = true,
			TextColor3 = COLORS.white,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Loading today's contracts...",
			ZIndex = 56,
		}, row)
		addTextConstraint(questName, 12, 9)
		local questReward = new("TextLabel", {
			Name = "QuestReward",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 21),
			Size = UDim2.new(1, -132, 0, 14),
			Font = Enum.Font.Gotham,
			TextSize = 10,
			TextScaled = true,
			TextColor3 = COLORS.muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
			ZIndex = 56,
		}, row)
		addTextConstraint(questReward, 10, 7)
		local barBg = new("Frame", {
			Name = "QuestBar",
			Position = UDim2.new(0, 10, 0, 40),
			Size = UDim2.new(1, -126, 0, 5),
			BackgroundColor3 = Color3.fromRGB(12, 12, 20),
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 56,
		}, row)
		addCorner(barBg, 3)
		local fill = new("Frame", {
			Name = "QuestFill",
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = COLORS.cyan,
			BorderSizePixel = 0,
			ZIndex = 57,
		}, barBg)
		addCorner(fill, 3)
		local button = new("TextButton", {
			Name = "QuestClaimButton",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.new(0, 104, 0, 32),
			BackgroundColor3 = COLORS.row,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Font = Enum.Font.GothamBlack,
			TextSize = 11,
			TextScaled = true,
			TextColor3 = COLORS.muted,
			Text = "WAIT",
			Active = false,
			ZIndex = 56,
		}, row)
		addCorner(button, 10)
		addPressFeedback(button, 1.03)
		addTextConstraint(button, 11, 8)

		ref.row = row
		ref.name = questName
		ref.reward = questReward
		ref.barBg = barBg
		ref.fill = fill
		ref.button = button
		ref.questId = nil
		ref.lastFrac = -1
		contractRows[index] = ref

		button.Activated:Connect(function()
			if ref.questId and button.Active then
				ProgressionActionEvent:FireServer("claim_quest", ref.questId)
				playSound(SOUND_COIN, 0.3, 1.12)
				spawnConfetti(18)
				pulsePassCard(COLORS.cyan)
			end
		end)
	end

	-- Miner Pass reward track ------------------------------------------------
	local trackHeader = new("TextLabel", {
		Name = "PassTrackHeader",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -8, 0, 22),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = COLORS.purple,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 3,
		Text = "MINER PASS REWARDS  -  24 TIERS",
		ZIndex = 54,
	}, passBody)

	local passRows = {}
	for tier = 1, Shared.Pass.TierCount do
		local reward = Shared.PassRewards[tier]
		local row = new("Frame", {
			Name = "PassRow" .. tier,
			Size = UDim2.new(1, -8, 0, 56),
			BackgroundColor3 = COLORS.row,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			LayoutOrder = 10 + tier,
			ZIndex = 54,
		}, passBody)
		addCorner(row, 10)
		local accent = new("Frame", {
			Name = "Accent",
			Size = UDim2.new(0, 3, 0, 56),
			BackgroundColor3 = COLORS.muted,
			BorderSizePixel = 0,
			ZIndex = 55,
		}, row)
		addCorner(accent, 1)
		local badge = new("TextLabel", {
			Name = "PassTierTag",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 8),
			Size = UDim2.new(0, 80, 0, 16),
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextColor3 = COLORS.gold,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "TIER " .. tier,
			ZIndex = 55,
		}, row)
		local need = new("TextLabel", {
			Name = "PassXpNeed",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 26),
			Size = UDim2.new(0, 80, 0, 14),
			Font = Enum.Font.Gotham,
			TextSize = 10,
			TextColor3 = COLORS.muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = formatNumber(reward.TotalXp or 0) .. " XP",
			ZIndex = 55,
		}, row)
		local rewardLabel = new("TextLabel", {
			Name = "PassRewardText",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 100, 0, 8),
			Size = UDim2.new(1, -220, 0, 20),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextScaled = true,
			TextColor3 = COLORS.white,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = compactReward(reward),
			ZIndex = 55,
		}, row)
		addTextConstraint(rewardLabel, 13, 8)
		local stateLabel = new("TextLabel", {
			Name = "PassStateText",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 100, 0, 28),
			Size = UDim2.new(1, -220, 0, 16),
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextScaled = true,
			TextColor3 = COLORS.muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
			ZIndex = 55,
		}, row)
		addTextConstraint(stateLabel, 10, 7)
		local button = new("TextButton", {
			Name = "PassClaimButton",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0, 100, 0, 32),
			BackgroundColor3 = COLORS.row,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Font = Enum.Font.GothamBlack,
			TextSize = 11,
			TextScaled = true,
			TextColor3 = COLORS.muted,
			Text = "LOCKED",
			Active = false,
			ZIndex = 56,
		}, row)
		addCorner(button, 10)
		addPressFeedback(button, 1.04)
		addTextConstraint(button, 11, 8)

		local ref = {
			row = row,
			accent = accent,
			badge = badge,
			need = need,
			rewardLabel = rewardLabel,
			stateLabel = stateLabel,
			button = button,
		}
		passRows[tier] = ref
		button.Activated:Connect(function()
			if button.Active then
				ProgressionActionEvent:FireServer("claim_pass", tier)
				playSound(SOUND_COIN, 0.3, 1.08)
				spawnConfetti(20)
				pulsePassCard(COLORS.purple)
			end
		end)
	end

	-- Fixed footer: claim-all shortcut.
	local footerRule = new("Frame", {
		Name = "PassFooterRule",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -56),
		Size = UDim2.new(1, -40, 0, 1),
		BackgroundColor3 = COLORS.white,
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		ZIndex = 54,
	}, passCard)

	local passClaimAllButton = new("TextButton", {
		Name = "PassClaimAll",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(0, 280, 0, 38),
		BackgroundColor3 = COLORS.gold,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 15,
		TextScaled = true,
		TextColor3 = COLORS.ink,
		Text = "CLAIM ALL READY",
		ZIndex = 55,
	}, passCard)
	addCorner(passClaimAllButton, 12)
	addStroke(passClaimAllButton, COLORS.white, 1.5, 0.55)
	addPressFeedback(passClaimAllButton, 1.02)
	addTextConstraint(passClaimAllButton, 15, 11)

	-- Claim buttons -----------------------------------------------------------
	dailyClaimButton.Activated:Connect(function()
		if not dailyClaimButton.Active then
			return
		end
		ProgressionActionEvent:FireServer("claim_daily")
		playSound(SOUND_COIN, 0.32, 1.1)
		spawnConfetti(22)
		pulsePassCard(COLORS.gold)
	end)

	passClaimAllButton.Activated:Connect(function()
		if not passClaimAllButton.Active then
			return
		end
		ProgressionActionEvent:FireServer("claim_pass_all")
		playSound(SOUND_UPGRADE, 0.35, 1.08)
		spawnConfetti(30)
		pulsePassCard(COLORS.purple)
	end)

	-- Refresh helpers ---------------------------------------------------------
	local progression = nil
	local progressionVersion = 0
	local passMiniKey = ""
	local passTierKnown = false
	local knownPassTier = 0
	local passUiKey = ""

	refreshPassMini = function(force)
		local xpAttr = player:GetAttribute("PassXp")
		local tier = player:GetAttribute("PassTier") or 0
		local xp = xpAttr or 0
		local xpNext = player:GetAttribute("PassXpNext") or 0
		local claimable = player:GetAttribute("PassClaimable") or 0
		local dailyReady = player:GetAttribute("DailyReady") == true
		local questReady = player:GetAttribute("QuestClaimable") or 0

		if xpAttr ~= nil then
			if not passTierKnown then
				passTierKnown = true
				knownPassTier = tier
			elseif tier > knownPassTier then
				knownPassTier = tier
				celebratePassTier(tier)
			elseif tier < knownPassTier then
				knownPassTier = tier
			end
		end

		local key = table.concat({ tostring(claimable), dailyReady and "1" or "0", tostring(questReady) }, "|")
		if not force and key == passMiniKey then
			return
		end
		passMiniKey = key

		-- Red "!" on the MINERS PASS button whenever anything is ready to claim.
		passMiniUI.badge.Visible = claimable > 0 or dailyReady or questReady > 0
	end

	refreshPassUI = function(force)
		local snap = progression
		local xp = player:GetAttribute("PassXp") or (snap and snap.PassXp) or 0
		local tier = player:GetAttribute("PassTier") or (snap and snap.PassTier) or 0
		local version = progressionVersion
		local key = table.concat({ xp, tier, version, passOverlay.Visible and 1 or 0 }, "|")
		if not force and key == passUiKey then
			return
		end
		passUiKey = key

		local maxTier = Shared.Pass.TierCount
		passTierLabel.Text = string.format("TIER %d / %d", tier, maxTier)
		if tier >= maxTier then
			passXpText.Text = string.format("%s XP  -  MAX TIER!", formatNumber(xp))
			tweenBar(passXpFill, "pass", UDim2.new(1, 0, 1, 0), 0.35)
		else
			local prev = Shared.passXpForTier(tier)
			local nextAt = Shared.passXpForTier(tier + 1)
			local need = math.max(1, nextAt - prev)
			local into = math.clamp(xp - prev, 0, need)
			passXpText.Text = string.format("%s / %s XP to Tier %d", formatNumber(into), formatNumber(need), tier + 1)
			tweenBar(passXpFill, "pass", UDim2.new(into / need, 0, 1, 0), 0.35)
		end

		local claimedMap = (snap and snap.PassClaimed) or {}
		local readyCount = 0
		for t = 1, tier do
			if not claimedMap[t] then
				readyCount += 1
			end
		end
		if readyCount > 0 then
			passClaimAllButton.Active = true
			passClaimAllButton.BackgroundColor3 = COLORS.gold
			passClaimAllButton.TextColor3 = COLORS.ink
			passClaimAllButton.Text = string.format("CLAIM ALL READY (%d)", readyCount)
		else
			passClaimAllButton.Active = false
			passClaimAllButton.BackgroundColor3 = COLORS.row
			passClaimAllButton.TextColor3 = COLORS.muted
			passClaimAllButton.Text = tier >= maxTier and "ALL 24 TIERS CLAIMED" or "NOTHING READY TO CLAIM YET"
		end

		local dailyReady = snap and snap.DailyReady == true
			or (snap == nil and player:GetAttribute("DailyReady") == true)
		local cycle = math.clamp(tonumber(snap and snap.DailyPreviewDay) or 1, 1, Shared.Daily.CycleDays)
		local streakShown = math.max(1, tonumber(snap and snap.DailyPreviewStreak) or 1)
		dailyStreakLabel.Text = string.format("Streak: %d day%s", streakShown, streakShown == 1 and "" or "s")
		for day = 1, Shared.Daily.CycleDays do
			local tileRef = dailyTiles[day]
			local active = day == cycle
			tileRef.dayLabel.Text = active and (dailyReady and "TODAY" or "CLAIMED") or ("DAY " .. day)
			tileRef.dayLabel.TextColor3 = active and (dailyReady and COLORS.gold or COLORS.green) or COLORS.muted
			tileRef.stroke.Color = active and (dailyReady and COLORS.gold or COLORS.green) or COLORS.white
			tileRef.stroke.Transparency = active and 0.1 or 0.72
			tileRef.tile.BackgroundColor3 = active and Color3.fromRGB(48, 42, 62) or COLORS.panel
			tileRef.tile.BackgroundTransparency = active and 0.05 or 0.15
		end
		local todayReward = Shared.dailyReward(cycle)
		if dailyReady then
			dailyClaimButton.Active = true
			dailyClaimButton.BackgroundColor3 = COLORS.gold
			dailyClaimButton.TextColor3 = COLORS.ink
			dailyClaimButton.Text = string.format("CLAIM DAY %d", cycle)
			dailyHint.Text = string.format("Day %d reward: %s", cycle, compactReward(todayReward, true))
		else
			dailyClaimButton.Active = false
			dailyClaimButton.BackgroundColor3 = COLORS.row
			dailyClaimButton.TextColor3 = COLORS.muted
			dailyClaimButton.Text = "CLAIMED TODAY"
			dailyHint.Text = string.format("Day %d claimed! Come back tomorrow for Day %d.", cycle, cycle % 7 + 1)
		end

		local contracts = snap and snap.Contracts or nil
		for index = 1, #contractRows do
			local ref = contractRows[index]
			local def = contracts and contracts[index] or nil
			if not def then
				ref.questId = nil
				ref.name.Text = "Loading today's contracts..."
				ref.name.TextColor3 = COLORS.white
				ref.reward.Text = "Waiting for your profile..."
				ref.reward.TextColor3 = COLORS.muted
				ref.button.Active = false
				ref.button.BackgroundColor3 = COLORS.row
				ref.button.TextColor3 = COLORS.muted
				ref.button.Text = "WAIT"
			else
				ref.questId = def.Id
				local goal = math.max(1, def.Goal or 1)
				local progress = math.clamp(def.Progress or 0, 0, goal)
				local frac = progress / goal
				local complete = progress >= goal
				ref.name.Text = def.Name or def.Id
				ref.name.TextColor3 = def.Claimed and COLORS.muted or COLORS.white
				local rewardBit = string.format("+$%s Cash + %d Pass XP", formatNumber(def.Cash or 0), def.PassXp or 0)
				if def.Claimed then
					ref.reward.Text = rewardBit .. "  |  CLAIMED"
					ref.reward.TextColor3 = COLORS.green
				else
					ref.reward.Text =
						string.format("%s  |  %s / %s", rewardBit, formatNumber(progress), formatNumber(goal))
					ref.reward.TextColor3 = complete and COLORS.green or COLORS.muted
				end
				ref.fill.BackgroundColor3 = complete and COLORS.green or COLORS.cyan
				if ref.lastFrac ~= frac then
					ref.lastFrac = frac
					tweenBar(ref.fill, "quest" .. index, UDim2.new(frac, 0, 1, 0), 0.3)
				end
				if def.Claimed then
					ref.button.Active = false
					ref.button.BackgroundColor3 = COLORS.row
					ref.button.TextColor3 = COLORS.green
					ref.button.Text = "CLAIMED"
				elseif complete then
					ref.button.Active = true
					ref.button.BackgroundColor3 = COLORS.gold
					ref.button.TextColor3 = COLORS.ink
					ref.button.Text = "CLAIM"
				else
					ref.button.Active = false
					ref.button.BackgroundColor3 = COLORS.row
					ref.button.TextColor3 = COLORS.muted
					ref.button.Text = "IN PROGRESS"
				end
			end
		end

		for t = 1, Shared.Pass.TierCount do
			local rowRef = passRows[t]
			local reward = Shared.PassRewards[t]
			local unlocked = t <= tier
			local claimed = claimedMap[t] == true
			if claimed then
				rowRef.accent.BackgroundColor3 = COLORS.green
				rowRef.stateLabel.Text = "CLAIMED - reward added"
				rowRef.stateLabel.TextColor3 = COLORS.green
				rowRef.button.Text = "CLAIMED"
				rowRef.button.Active = false
				rowRef.button.BackgroundColor3 = COLORS.row
				rowRef.button.TextColor3 = COLORS.green
			elseif unlocked then
				rowRef.accent.BackgroundColor3 = COLORS.purple
				rowRef.stateLabel.Text = "READY TO CLAIM!"
				rowRef.stateLabel.TextColor3 = COLORS.gold
				rowRef.button.Text = "CLAIM"
				rowRef.button.Active = true
				rowRef.button.BackgroundColor3 = COLORS.gold
				rowRef.button.TextColor3 = COLORS.ink
			else
				rowRef.accent.BackgroundColor3 = COLORS.muted
				local remaining = math.max(0, (reward.TotalXp or 0) - xp)
				rowRef.stateLabel.Text =
					string.format("Needs %s XP (%s to go)", formatNumber(reward.TotalXp or 0), formatNumber(remaining))
				rowRef.stateLabel.TextColor3 = COLORS.muted
				rowRef.button.Text = "LOCKED"
				rowRef.button.Active = false
				rowRef.button.BackgroundColor3 = COLORS.row
				rowRef.button.TextColor3 = COLORS.muted
			end
			rowRef.badge.TextColor3 = (unlocked or claimed) and COLORS.gold or COLORS.muted
			rowRef.rewardLabel.TextColor3 = (unlocked or claimed) and COLORS.white or COLORS.muted
		end
	end

	local function openPassMenu()
		passOverlay.Visible = true
		modalOverlay.Visible = false
		caseOverlay.Visible = false
		pickMenuOverlay.Visible = false
		skillsOverlay.Visible = false
		closeVehicleMenu()
		closeMountainsPanel()
		ProgressionActionEvent:FireServer("sync")
		refreshPassUI(true)
		playSound(SOUND_HIT, 0.16, 1.2)
	end

	local function togglePassMenu()
		if passOverlay.Visible then
			passOverlay.Visible = false
		else
			openPassMenu()
		end
	end

	ProgressionEvent.OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then
			return
		end
		progression = data
		progressionVersion += 1
		refreshPassMini(false)
		if passOverlay.Visible then
			refreshPassUI(true)
		end
	end)

	passMiniUI.openButton.Activated:Connect(togglePassMenu)
	passCloseButton.Activated:Connect(function()
		passOverlay.Visible = false
	end)

	ProgressionActionEvent:FireServer("sync")
end

-- ===========================================================================
-- Crystal Skill Tree overlay: permanent upgrades bought with Crystals
-- ===========================================================================

local CRYSTAL_BLUE = Color3.fromRGB(106, 176, 255)
local CRYSTAL_LIGHT = Color3.fromRGB(160, 232, 255)

-- No `local` here: openPassMenu/togglePassMenu above run before this line is
-- reached at load time and would otherwise read a nil global.
skillsOverlay = new("Frame", {
	Name = "SkillsOverlay",
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Visible = false,
	Active = true,
	ZIndex = 52,
}, hud)

local skillsCard = new("Frame", {
	Name = "SkillsCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 760, 0, 640),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	ZIndex = 53,
}, skillsOverlay)
addCorner(skillsCard, 22)
addStroke(skillsCard, CRYSTAL_BLUE, 1.8, 0.3)
addPanelGradient(skillsCard, 22)

local skillsTitle = new("TextLabel", {
	Name = "SkillsTitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 12),
	Size = UDim2.new(1, -160, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = CRYSTAL_LIGHT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "CRYSTAL SKILL TREE",
	ZIndex = 54,
}, skillsCard)
addTextConstraint(skillsTitle, 26, 16)

local skillsSubtitle = new("TextLabel", {
	Name = "SkillsSubtitle",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 20, 0, 42),
	Size = UDim2.new(1, -160, 0, 16),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Crystals dug out of the mountain buy permanent upgrades. Every skill goes I to V.",
	ZIndex = 54,
}, skillsCard)

local skillsCrystalCount = new("TextLabel", {
	Name = "SkillsCrystalCount",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -44, 0, 14),
	Size = UDim2.new(0, 130, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = CRYSTAL_LIGHT,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "0 CRYSTALS",
	ZIndex = 54,
}, skillsCard)

local skillsCloseButton = new("TextButton", {
	Name = "SkillsCloseButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 12),
	Size = UDim2.new(0, 26, 0, 26),
	BackgroundColor3 = COLORS.row,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = COLORS.text,
	Text = "X",
	ZIndex = 54,
}, skillsCard)
addCorner(skillsCloseButton, 13)
addPressFeedback(skillsCloseButton, 1.06)

local skillsBody = new("ScrollingFrame", {
	Name = "SkillsBody",
	Position = UDim2.new(0, 16, 0, 66),
	Size = UDim2.new(1, -32, 1, -176),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 850),
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = CRYSTAL_BLUE,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 54,
}, skillsCard)

-- The tree: a golden spine down the middle with diamond skill nodes branching
-- left and right, connected by little arms (our own crystal-constellation take
-- on classic RPG skill trees).
local treeCanvas = new("Frame", {
	Name = "TreeCanvas",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.new(0, 560, 0, 840),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 55,
}, skillsBody)

local spine = new("Frame", {
	Name = "Spine",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 26),
	Size = UDim2.new(0, 4, 0, 788),
	BackgroundColor3 = Color3.fromRGB(255, 196, 70),
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	ZIndex = 56,
}, treeCanvas)
addCorner(spine, 2)

local skillRows = {}
local selectedSkillKey = nil

for index, def in ipairs(Shared.Skills) do
	local side = (index % 2 == 1) and -1 or 1 -- nodes alternate sides of the spine
	local nodeY = 24 + (index - 1) * 76
	local nodeX = side < 0 and 88 or 336 -- node centre
	local connectorStart = side < 0 and 148 or 264 -- inner edge of the node
	local connectorEnd = side < 0 and 280 or 296 -- spine edge
	local connector = new("Frame", {
		Name = "Connector",
		Position = UDim2.new(0, math.min(connectorStart, connectorEnd), 0, nodeY + 29),
		Size = UDim2.new(0, math.abs(connectorEnd - connectorStart), 0, 3),
		BackgroundColor3 = Color3.fromRGB(255, 196, 70),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ZIndex = 56,
	}, treeCanvas)

	local button = new("TextButton", {
		Name = "SkillNode" .. def.Key,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0, nodeX, 0, nodeY),
		Size = UDim2.new(0, 148, 0, 58),
		BackgroundColor3 = COLORS.row,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 57,
	}, treeCanvas)
	addCorner(button, 14)
	local rowStroke = addStroke(button, def.IconColor, 1.5, 0.45)

	local icon = new("Frame", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 26, 0.5, 0),
		Size = UDim2.new(0, 28, 0, 28),
		BackgroundColor3 = def.IconColor,
		BorderSizePixel = 0,
		Rotation = 45,
		ZIndex = 58,
	}, button)
	addCorner(icon, 5)
	addStroke(icon, COLORS.white, 1.2, 0.4)
	local iconCore = new("Frame", {
		Name = "IconCore",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 10, 0, 10),
		BackgroundColor3 = COLORS.white,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Rotation = 45,
		ZIndex = 59,
	}, icon)
	addCorner(iconCore, 2)

	local nameLabel = new("TextLabel", {
		Name = "Name",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 50, 0, 8),
		Size = UDim2.new(1, -56, 0, 17),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextScaled = true,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = def.Name,
		ZIndex = 58,
	}, button)
	addTextConstraint(nameLabel, 12, 9)

	local levelLabel = new("TextLabel", {
		Name = "Level",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 50, 0, 26),
		Size = UDim2.new(1, -56, 0, 12),
		Font = Enum.Font.Gotham,
		TextSize = 9,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "LEVEL 0 / 5",
		ZIndex = 58,
	}, button)

	local costLabel = new("TextLabel", {
		Name = "Cost",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 50, 0, 39),
		Size = UDim2.new(1, -56, 0, 12),
		Font = Enum.Font.GothamBold,
		TextSize = 9,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "0",
		ZIndex = 58,
	}, button)

	skillRows[def.Key] = {
		button = button,
		stroke = rowStroke,
		icon = icon,
		nameLabel = nameLabel,
		levelLabel = levelLabel,
		costLabel = costLabel,
	}
end

-- Bottom-middle description bar with the CANCEL (red) and UPGRADE (vibrant
-- green) buttons.
local skillsFooter = new("Frame", {
	Name = "SkillsFooter",
	Position = UDim2.new(0, 16, 1, -92),
	Size = UDim2.new(1, -32, 0, 78),
	BackgroundColor3 = COLORS.row,
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
	ZIndex = 54,
}, skillsCard)
addCorner(skillsFooter, 14)
addStroke(skillsFooter, CRYSTAL_BLUE, 1.2, 0.5)

local skillsDesc = new("TextLabel", {
	Name = "SkillsDesc",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 14, 0, 8),
	Size = UDim2.new(1, -276, 1, -16),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextScaled = true,
	TextColor3 = COLORS.text,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	Text = "Choose a skill on the tree to see what it does.",
	ZIndex = 55,
}, skillsFooter)
addTextConstraint(skillsDesc, 12, 9)

local skillsCancelButton = new("TextButton", {
	Name = "SkillsCancel",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(1, -174, 0.5, 0),
	Size = UDim2.new(0, 76, 0, 46),
	BackgroundColor3 = COLORS.red,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 13,
	TextColor3 = COLORS.ink,
	Text = "CANCEL",
	ZIndex = 55,
}, skillsFooter)
addCorner(skillsCancelButton, 12)
addStroke(skillsCancelButton, COLORS.white, 1.4, 0.4)
addPressFeedback(skillsCancelButton, 1.04)

local skillsUpgradeButton = new("TextButton", {
	Name = "SkillsUpgrade",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(1, -86, 0.5, 0),
	Size = UDim2.new(0, 76, 0, 46),
	BackgroundColor3 = Color3.fromRGB(86, 240, 130),
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 13,
	TextColor3 = COLORS.ink,
	Text = "UPGRADE",
	ZIndex = 55,
}, skillsFooter)
addCorner(skillsUpgradeButton, 12)
addStroke(skillsUpgradeButton, COLORS.white, 1.4, 0.4)
addPressFeedback(skillsUpgradeButton, 1.04)

-- "Current -> next level" description for each skill, in plain numbers.
local function skillEffectText(def, level)
	if def.Key == "SwiftBoots" then
		return string.format("Walk speed %d -> %d", 16 + level * def.Effect, 16 + (level + 1) * def.Effect)
	elseif def.Key == "MountainLegs" then
		return string.format("Jump power %d -> %d", 66 + level * def.Effect, 66 + (level + 1) * def.Effect)
	elseif def.Key == "MinersRhythm" then
		return string.format("Pickaxe swing cooldown -%d%% -> -%d%%", level * 8, (level + 1) * 8)
	elseif def.Key == "StrongArm" then
		return string.format("Pickaxe damage +%d%% -> +%d%%", level * 12, (level + 1) * 12)
	elseif def.Key == "DeepPockets" then
		return string.format("Backpack capacity +%d -> +%d ore slots", level * def.Effect, (level + 1) * def.Effect)
	elseif def.Key == "SmeltersFavor" then
		return string.format("Selling ore pays +%d%% -> +%d%% Coins", level * 8, (level + 1) * 8)
	elseif def.Key == "RigMechanic" then
		return string.format("Excavator & Drill speed +%d%% -> +%d%%", level * 6, (level + 1) * 6)
	elseif def.Key == "TimeKeeper" then
		return string.format("Runs you start last +%ds -> +%ds", level * def.Effect, (level + 1) * def.Effect)
	elseif def.Key == "ProspectorsEye" then
		return string.format("Crystals per crystal found %d -> %d", 1 + level, 2 + level)
	elseif def.Key == "TitanDrill" then
		if level == 0 then
			return "Unlocks AUTO-DRILL: the Giant Drill bores while driving with no trigger held"
		end
		return string.format("Drill damage +%d%% -> +%d%% (it also bores on its own)", level * 12, (level + 1) * 12)
	end
	return def.Blurb
end

local skillsCacheKey = ""

local function refreshSkillsUI(force)
	local crystals = player:GetAttribute("Crystals") or 0
	local parts = { tostring(crystals) }
	local levels = {}
	for _, def in ipairs(Shared.Skills) do
		local level = player:GetAttribute("Skill" .. def.Key) or 0
		levels[def.Key] = level
		parts[#parts + 1] = def.Key .. "=" .. tostring(level)
	end
	local key = table.concat(parts, "|")
	if not force and key == skillsCacheKey then
		return
	end
	skillsCacheKey = key

	skillsCrystalCount.Text = formatNumber(crystals) .. " CRYSTALS"
	for _, def in ipairs(Shared.Skills) do
		local row = skillRows[def.Key]
		if row then
			local level = levels[def.Key] or 0
			local maxed = level >= Shared.SkillMaxLevel
			local cost = maxed and nil or Shared.skillCost(def.Key, level + 1)
			local affordable = cost ~= nil and crystals >= cost
			row.nameLabel.Text = level > 0 and (def.Name .. " " .. Shared.roman(level)) or def.Name
			row.levelLabel.Text = maxed and "MAX LEVEL" or string.format("LEVEL %d / %d", level, Shared.SkillMaxLevel)
			row.costLabel.Text = maxed and "MAXED" or ("\226\151\134 " .. tostring(cost) .. " Crystals")
			row.costLabel.TextColor3 = maxed and COLORS.green or (affordable and COLORS.gold or COLORS.red)
			row.icon.BackgroundColor3 = maxed and COLORS.green
				or (affordable and def.IconColor or def.IconColor:Lerp(COLORS.row, 0.55))
			row.icon.BackgroundTransparency = maxed and 0 or (affordable and 0 or 0.45)
			row.stroke.Color = selectedSkillKey == def.Key and COLORS.white or def.IconColor
			row.stroke.Thickness = selectedSkillKey == def.Key and 2.2 or 1.5
		end
	end

	if selectedSkillKey then
		local def = Shared.skill(selectedSkillKey)
		if def then
			local level = levels[def.Key] or 0
			local cost = Shared.skillCost(def.Key, level + 1)
			if cost then
				skillsDesc.Text = def.Blurb
					.. "\n"
					.. skillEffectText(def, level)
					.. "\nCost: "
					.. tostring(cost)
					.. " Crystals"
				local affordable = crystals >= cost
				skillsUpgradeButton.Active = affordable
				skillsUpgradeButton.BackgroundColor3 = affordable and Color3.fromRGB(86, 240, 130) or COLORS.red
				skillsUpgradeButton.TextColor3 = affordable and COLORS.ink or COLORS.white
				skillsUpgradeButton.Text = affordable and "UPGRADE" or ("NEED " .. tostring(cost - crystals) .. " MORE")
			else
				skillsDesc.Text = def.Blurb
					.. "\n"
					.. skillEffectText(def, level - 1)
					.. "\nThis skill is fully upgraded (V)."
				skillsUpgradeButton.Active = false
				skillsUpgradeButton.BackgroundColor3 = COLORS.green
				skillsUpgradeButton.TextColor3 = COLORS.ink
				skillsUpgradeButton.Text = "MAXED"
			end
		end
	else
		skillsDesc.Text =
			"Choose a skill on the tree to see what it does. Crystals are dug out of the mountain, fly to your wallet, and never reset."
		skillsUpgradeButton.Active = false
		skillsUpgradeButton.BackgroundColor3 = COLORS.row
		skillsUpgradeButton.TextColor3 = COLORS.muted
		skillsUpgradeButton.Text = "UPGRADE"
	end
end

for key, row in pairs(skillRows) do
	row.button.Activated:Connect(function()
		selectedSkillKey = key
		refreshSkillsUI(true)
	end)
end

skillsCancelButton.Activated:Connect(function()
	selectedSkillKey = nil
	refreshSkillsUI(true)
end)

skillsUpgradeButton.Activated:Connect(function()
	if selectedSkillKey then
		SkillActionEvent:FireServer("upgrade", selectedSkillKey)
	end
end)

local function openSkillsMenu()
	local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local inLobby = (phase == "Lobby" or phase == "Results") and root ~= nil and root.Position.Z >= 150
	if not inLobby then
		showToast("The Crystal Skill Tree is in the lobby - spend Crystals there between runs!", "info")
		return
	end
	skillsOverlay.Visible = true
	modalOverlay.Visible = false
	caseOverlay.Visible = false
	pickMenuOverlay.Visible = false
	passOverlay.Visible = false
	closeVehicleMenu()
	closeMountainsPanel()
	SkillActionEvent:FireServer("sync")
	refreshSkillsUI(true)
	playSound(SOUND_HIT, 0.16, 1.2)
end

skillsButton.Activated:Connect(function()
	if skillsOverlay.Visible then
		skillsOverlay.Visible = false
	else
		openSkillsMenu()
	end
end)
skillsCloseButton.Activated:Connect(function()
	skillsOverlay.Visible = false
end)
OpenSkillMenuEvent.OnClientEvent:Connect(openSkillsMenu)

-- ===========================================================================
-- Responsive layout
-- ===========================================================================

local layoutCamera = nil
local layoutBinding = nil

local function updateLayout()
	if not layoutCamera then
		return
	end
	local vp = layoutCamera.ViewportSize
	if vp.X < 10 or vp.Y < 10 then
		return
	end

	local walletW = math.clamp(math.floor(vp.X * 0.335), 238, 300)
	walletPanel.Size = UDim2.new(0, walletW, 0, 92)
	crystalWallet.Size = UDim2.new(0, vp.X >= 760 and walletW or math.min(walletW, 180), 0, 42)

	local progressW = math.clamp(math.floor(vp.X * 0.34), 210, 300)
	progressPanel.Size = UDim2.new(0, progressW, 0, 76)
	helpButton.Position = UDim2.new(1, -14, 0, 94)

	-- Timer pill sits between the two top panels on wide screens and drops
	-- below them on narrow phones so nothing overlaps.
	local wideTop = vp.X >= 760
	timerPill.Position = wideTop and UDim2.new(0.5, 0, 0, 14) or UDim2.new(0.5, 0, 0, 94)
	eventPill.Position = wideTop and UDim2.new(0.5, 0, 0, 76) or UDim2.new(0.5, 0, 0, 156)

	toastWidth = math.clamp(vp.X - 32, 280, 460)
	toastContainer.Size = UDim2.new(0, toastWidth, 0, 10)
	toastContainer.Position = UDim2.new(0.5, 0, 0, wideTop and 102 or 142)

	local reserve = touchControls and 236 or 24
	local centerShift = touchControls and -48 or 0
	local centerX = UDim2.new(0.5, centerShift, 1, -94)

	hintPill.Size = UDim2.new(0, math.min(460, vp.X - reserve), 0, 38)
	hintPill.Position = centerX
	exitRigButton.Position = UDim2.new(0.5, centerShift, 1, -148)
	targetPanel.Position = centerX
	targetPanel.Size = UDim2.new(0, math.min(400, vp.X - reserve), 0, 66)
	stationPanel.Size = UDim2.new(0, math.min(356, vp.X - reserve), 0, 80)
	stationPanel.Position = UDim2.new(0, 16, 1, -94)

	bannerFrame.Size = UDim2.new(0, math.min(800, vp.X - 28), 0, 112)

	modalCard.Size = UDim2.new(0, math.min(620, vp.X - 28), 0, math.min(560, vp.Y - 24))
	modalTitle.TextSize = vp.X < 620 and 22 or 26

	local cardHeight = math.min(560, vp.Y - 24)
	modalFootnote.Visible = cardHeight >= 420
	modalBody.Size = UDim2.new(1, -40, 1, cardHeight >= 420 and -200 or -140)

	local resultsHeight = math.min(520, vp.Y - 24)
	resultsCard.Size = UDim2.new(0, math.min(560, vp.X - 28), 0, resultsHeight)
	resultsTitle.TextSize = vp.X < 620 and 24 or 28
	caseCard.Size = UDim2.new(0, math.min(620, vp.X - 28), 0, math.min(560, vp.Y - 24))
	pickMenuCard.Size = UDim2.new(0, math.min(640, vp.X - 28), 0, math.min(600, vp.Y - 24))
	passCard.Size = UDim2.new(0, math.min(740, vp.X - 28), 0, math.min(640, vp.Y - 24))
	skillsCard.Size = UDim2.new(0, math.min(760, vp.X - 28), 0, math.min(640, vp.Y - 24))
	-- v13.3 menus are created further down; updateLayout also runs once at load.
	if vehicleMenuUI then
		vehicleMenuUI.card.Size = UDim2.new(0, math.min(540, vp.X - 28), 0, math.min(440, vp.Y - 24))
	end
	if mountainMenuUI then
		mountainMenuUI.panel.Size = UDim2.new(0, math.min(336, vp.X - 24), 0, math.min(480, vp.Y - 24))
	end
end

local function bindLayoutCamera()
	local camera = workspace.CurrentCamera
	if not camera or camera == layoutCamera then
		return
	end
	if layoutBinding then
		layoutBinding:Disconnect()
	end
	layoutCamera = camera
	layoutBinding = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateLayout)
	updateLayout()
end

bindLayoutCamera()

-- ===========================================================================
-- Client-side visual effects
-- ===========================================================================

local fxFolder = Instance.new("Folder")
fxFolder.Name = "MineFX_Client"
fxFolder.Parent = workspace
FXFolder = fxFolder -- global alias: makeFxHolder below is a global function

-- v15 performance: every effect below reuses long-lived pooled parts instead
-- of creating fresh Parts (and Debris-removing them) on every hit/break. An
-- area swing can break 30+ blocks at once, so new instances would otherwise
-- pile up in the hundreds. (Pools live in globals: local limit.)
function makeFxHolder(name)
	local holder = Instance.new("Part")
	holder.Name = name
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Parent = FXFolder
	return holder
end

-- Round-robin pool of a few reusable particle emitters.
burstRigs = { index = 0, rigs = {} }
local function burst(position, color, count, speedMin, speedMax, size, lifeMin, lifeMax)
	local index = burstRigs.index % 4 + 1
	burstRigs.index = index
	local rig = burstRigs.rigs[index]
	if not rig then
		local holder = makeFxHolder("FXBurstRig")
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 0
		emitter.SpreadAngle = Vector2.new(75, 75)
		emitter.Acceleration = Vector3.new(0, -28, 0)
		emitter.LightEmission = 0.55
		emitter.Parent = holder
		rig = { holder = holder, emitter = emitter }
		burstRigs.rigs[index] = rig
	end
	rig.holder.CFrame = CFrame.new(position)
	local emitter = rig.emitter
	emitter.Lifetime = NumberRange.new(lifeMin or 0.25, lifeMax or 0.5)
	emitter.Speed = NumberRange.new(speedMin or 8, speedMax or 16)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size or 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(color)
	emitter:Emit(math.min(count, 30))
end

-- A short point-light flash: the block "lights up" for a moment.
flashPool = { index = 0, slots = {} }
local function flash(position, color, range, duration)
	flashPool.index = flashPool.index % 8 + 1
	local slot = flashPool.slots[flashPool.index]
	if not slot then
		local holder = makeFxHolder("FXFlash")
		local light = Instance.new("PointLight")
		light.Shadows = false
		light.Brightness = 0
		light.Parent = holder
		slot = { holder = holder, light = light, tween = nil }
		flashPool.slots[flashPool.index] = slot
	end
	slot.holder.CFrame = CFrame.new(position)
	if slot.tween then
		slot.tween:Cancel()
	end
	local light = slot.light
	light.Color = color
	light.Range = range
	light.Brightness = 2.2
	local tween = TweenService:Create(
		light,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Brightness = 0 }
	)
	slot.tween = tween
	tween:Play()
end

-- An expanding neon disc that faces the camera: the "thump" of a break.
shockPool = { index = 0, slots = {} }
local function shockwave(position, color, maxSize, duration)
	local camera = workspace.CurrentCamera
	local look = camera and camera.CFrame.LookVector or Vector3.new(0, 0, -1)
	shockPool.index = shockPool.index % 8 + 1
	local slot = shockPool.slots[shockPool.index]
	if not slot then
		local ring = Instance.new("Part")
		ring.Name = "FXShockwave"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Parent = fxFolder
		slot = { ring = ring, tween = nil }
		shockPool.slots[shockPool.index] = slot
	end
	local ring = slot.ring
	ring.Color = color
	ring.Transparency = 0.45
	ring.Size = Vector3.new(0.1, 1.2, 1.2)
	ring.CFrame = CFrame.lookAt(position, position + look) * CFrame.Angles(0, math.rad(90), 0)
	if slot.tween then
		slot.tween:Cancel()
	end
	local tween = TweenService:Create(
		ring,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.1, maxSize, maxSize), Transparency = 1 }
	)
	slot.tween = tween
	tween:Play()
end

-- A soft dust cloud for plain stone, dirt and coal (one reusable emitter).
local function dustPuff(position, color)
	if not dustRig then
		local holder = makeFxHolder("FXDustRig")
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(0.5, 0.95)
		emitter.Speed = NumberRange.new(2, 5)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, 1.4, 0)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(1, 2.6),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.LightEmission = 0
		emitter.LightInfluence = 0.8
		emitter.Parent = holder
		dustRig = { holder = holder, emitter = emitter }
	end
	dustRig.holder.CFrame = CFrame.new(position)
	dustRig.emitter.Color = ColorSequence.new(color:Lerp(Color3.fromRGB(214, 214, 220), 0.55))
	dustRig.emitter:Emit(6)
end

local function smokeBurst(position)
	if not smokeRig then
		local holder = makeFxHolder("SmeltSmokeRig")
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(1.1, 2.2)
		emitter.Speed = NumberRange.new(4, 8)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.Acceleration = Vector3.new(0, 5, 0)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.5, 2.0),
			NumberSequenceKeypoint.new(1, 3.6),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Color = ColorSequence.new(Color3.fromRGB(214, 218, 228))
		emitter.LightEmission = 0
		emitter.LightInfluence = 0.6
		emitter.Parent = holder
		smokeRig = { holder = holder, emitter = emitter }
	end
	smokeRig.holder.CFrame = CFrame.new(position)
	smokeRig.emitter:Emit(20)
end

-- Physical debris chips, capped at a fixed pool of 40 parts: never more than
-- that alive at once, and no new instances after the first few breaks.
chipPool = { free = {}, total = 0, max = 40 }
local function spawnChips(center, baseColor, oreKey, count)
	local def = Blocks[oreKey]
	local accent = def and def.Accent or baseColor
	local pool = chipPool
	for index = 1, count do
		local chip
		if #pool.free > 0 then
			chip = table.remove(pool.free)
		elseif pool.total < pool.max then
			pool.total += 1
			chip = Instance.new("Part")
			chip.Name = "Chip"
			chip.CanCollide = false
			chip.CanQuery = false
			chip.CanTouch = false
			chip.CastShadow = false
			chip.TopSurface = Enum.SurfaceType.Smooth
			chip.BottomSurface = Enum.SurfaceType.Smooth
		else
			break
		end
		local size = math.random(45, 95) / 100
		chip.Size = Vector3.new(size, size * math.random(70, 100) / 100, size)
		chip.Anchored = false
		chip.Material = def and def.Material or Enum.Material.Slate

		local color = (index % 3 == 0) and accent or baseColor
		local shade = 0.86 + math.random() * 0.22
		chip.Color = Color3.new(
			math.clamp(color.R * shade, 0, 1),
			math.clamp(color.G * shade, 0, 1),
			math.clamp(color.B * shade, 0, 1)
		)

		local offset = Vector3.new(math.random(-18, 18) / 10, math.random(-18, 18) / 10, math.random(-18, 18) / 10)
		chip.Parent = fxFolder
		chip.CFrame = CFrame.new(center + offset)
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		local direction = offset.Magnitude > 0.1 and offset.Unit or Vector3.new(0, 1, 0)
		chip.AssemblyLinearVelocity = direction * math.random(8, 16) + Vector3.new(0, math.random(10, 17), 0)
		chip.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
		task.delay(1.8 + math.random() * 0.6, function()
			chip.Parent = nil
			chip.Anchored = true
			chip.AssemblyLinearVelocity = Vector3.zero
			chip.AssemblyAngularVelocity = Vector3.zero
			table.insert(pool.free, chip)
		end)
	end
end

local function floatingText(position, text, color, textSize, riseHeight)
	local anchor = Instance.new("Part")
	anchor.Name = "FloatingTextAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = fxFolder

	local gui = Instance.new("BillboardGui")
	gui.Name = "FloatingText"
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 130
	gui.Size = UDim2.new(0, 280, 0, 42)
	gui.StudsOffset = Vector3.new(0, 0, 0)
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = textSize or 18
	label.TextColor3 = color or COLORS.white
	label.TextStrokeColor3 = Color3.fromRGB(10, 10, 16)
	label.TextStrokeTransparency = 0.15
	label.Text = text
	label.Parent = gui

	local pop = Instance.new("UIScale")
	pop.Scale = 0.6
	pop.Parent = label
	TweenService:Create(pop, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	TweenService:Create(
		gui,
		TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffset = Vector3.new(0, riseHeight or 5, 0) }
	):Play()
	task.delay(0.6, function()
		if label.Parent then
			TweenService
				:Create(
					label,
					TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ TextTransparency = 1 }
				)
				:Play()
		end
	end)
	Debris:AddItem(anchor, 1.5)
end

-- Crystals found in the mountain fly from the spot they broke out of into the
-- top-left crystals wallet: small blue gem frames tween from the world point's
-- screen position into the wallet and vanish.
local function flyCrystalsToWallet(worldPos, count)
	if not layoutCamera then
		return
	end
	local screenPos, onScreen = layoutCamera:WorldToScreenPoint(worldPos)
	if not onScreen then
		return
	end
	local goalX = crystalWallet.AbsolutePosition.X + 24
	local goalY = crystalWallet.AbsolutePosition.Y + crystalWallet.AbsoluteSize.Y * 0.5
	for i = 1, count do
		task.spawn(function()
			task.wait(i * 0.05)
			local gem = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(
					0,
					screenPos.X + (math.random() - 0.5) * 46,
					0,
					screenPos.Y + (math.random() - 0.5) * 46
				),
				Size = UDim2.new(0, 15, 0, 15),
				BackgroundColor3 = CRYSTAL_BLUE,
				BorderSizePixel = 0,
				Rotation = math.random(0, 45),
				ZIndex = 70,
			}, hud)
			addCorner(gem, 3)
			addStroke(gem, Color3.fromRGB(200, 235, 255), 1, 0.35)
			local tween =
				TweenService:Create(gem, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = UDim2.new(0, goalX, 0, goalY),
					Rotation = 135,
				})
			tween:Play()
			tween.Completed:Connect(function()
				gem:Destroy()
			end)
		end)
	end
end

-- ===========================================================================
-- v15: client copy of the pure-data mountain grid
-- ===========================================================================
-- The server sends the whole block grid as packed byte strings whenever a
-- mountain is generated: Ore holds an index into Ores (0 = empty), Hp and
-- MaxHp hold 0-255. Cells are keyed exactly like the server's cellKey:
-- (ix + R) + W * ((iz + R) + W * k). Targeting, the swing-area preview, the
-- target panel HP and the underground check all read this data - no Parts.
-- (Globals: the main chunk is at Luau's 200-local limit. The helper functions
-- live on the global M15 table so they stay closures over the chunk's locals
-- such as player, Config, Shared and COLORS.)
M15 = {}
mOreBuf = nil
mHpBuf = nil
mMaxBuf = nil
mOres = {}
mVersion = -1
mGridRev = 0
mW = 0
mR = 0
mPeak = 0
mCX = 0
mCZ = 0
mB = Config.BlockSize
bagWarned = false
headlamp = { light = nil }

function M15.mCellIdx(ix, iz, k)
	if not mOreBuf then
		return nil
	end
	if ix < -mR or ix > mR or iz < -mR or iz > mR or k < 0 or k >= mPeak then
		return nil
	end
	return (ix + mR) + mW * ((iz + mR) + mW * k)
end

function M15.mOreAt(ix, iz, k)
	local idx = M15.mCellIdx(ix, iz, k)
	if not idx then
		return nil
	end
	local oreIndex = buffer.readu8(mOreBuf, idx)
	if oreIndex == 0 then
		return nil
	end
	return mOres[oreIndex]
end

function M15.applyMountainPayload(data)
	if
		type(data) ~= "table"
		or type(data.Ore) ~= "string"
		or type(data.Hp) ~= "string"
		or type(data.MaxHp) ~= "string"
	then
		return
	end
	if type(data.Version) == "number" and data.Version < mVersion then
		return
	end
	local ok = pcall(function()
		mOreBuf = buffer.fromstring(data.Ore)
		mHpBuf = buffer.fromstring(data.Hp)
		mMaxBuf = buffer.fromstring(data.MaxHp)
	end)
	if not ok then
		return
	end
	mOres = type(data.Ores) == "table" and data.Ores or {}
	mVersion = tonumber(data.Version) or 0
	mW = tonumber(data.W) or 0
	mR = tonumber(data.R) or 0
	mPeak = tonumber(data.Peak) or 0
	mCX = tonumber(data.CX) or 0
	mCZ = tonumber(data.CZ) or 0
	mB = tonumber(data.B) or Config.BlockSize
	mGridRev += 1
end

MountainDataEvent.OnClientEvent:Connect(M15.applyMountainPayload)

task.spawn(function()
	local ok, data = pcall(function()
		return MountainDataRequest:InvokeServer()
	end)
	if ok and data then
		M15.applyMountainPayload(data)
	end
end)

local function handleFX(data)
	if type(data) ~= "table" then
		return
	end
	local kind = data.Kind

	if kind == "Hit" then
		-- v15: keep the client's copy of the block grid's HP in sync so the
		-- target panel updates instantly even without a Part to read from.
		if mOreBuf and data.V == mVersion and type(data.Ix) == "number" then
			local idx = M15.mCellIdx(data.Ix, data.Iz, data.K)
			if idx and buffer.readu8(mOreBuf, idx) ~= 0 then
				buffer.writeu8(mHpBuf, idx, math.clamp(math.floor((tonumber(data.Hp) or 0) + 0.5), 0, 255))
			end
		end
		local now = os.clock()
		-- Area swings fire several Hits in the same frame: show one sparkle
		-- and one sound per tick instead of stacking dozens.
		if now >= (fxHitAt or 0) then
			fxHitAt = now + 0.03
			local def = Blocks[data.Ore]
			local color = def and def.Accent or COLORS.white
			if typeof(data.Position) == "Vector3" then
				burst(data.Position, color, 8, 7, 13, 0.32, 0.18, 0.35)
				flash(data.Position, color, 6, 0.1)
			end
			local pitch = 0.88 + math.random() * 0.25
			if data.Ore == "Stone" or data.Ore == "Dirt" then
				pitch *= 0.78
			elseif data.Ore == "Heart" then
				pitch *= 1.15
			end
			playSound(SOUND_HIT, 0.2, pitch)
		end
	elseif kind == "Break" then
		if mOreBuf and data.V == mVersion and type(data.Ix) == "number" then
			local idx = M15.mCellIdx(data.Ix, data.Iz, data.K)
			if idx then
				buffer.writeu8(mOreBuf, idx, 0)
				mGridRev = (mGridRev or 0) + 1
			end
		end
		local def = Blocks[data.Ore]
		local center = data.Position
		if typeof(center) ~= "Vector3" then
			return
		end
		local baseColor = typeof(data.Color) == "Color3" and data.Color
			or (def and def.Color or Color3.fromRGB(140, 140, 150))
		local accent = def and def.Accent or COLORS.white
		-- v15 FX budget: 30 credits of "full" break FX per second (burst cap 8).
		-- A 37-block area swing gives the first 8 breaks the full show and the
		-- rest a tiny sparkle, so visuals stay crisp and cheap.
		local now = os.clock()
		local elapsed = now - (fxBreakAt or now)
		fxBreakAt = now
		fxBreakCredits = math.min(8, (fxBreakCredits or 8) + elapsed * 30)
		local heavy = fxBreakCredits >= 1 or data.Ore == "Heart"
		if heavy and fxBreakCredits >= 1 then
			fxBreakCredits -= 1
		end
		if heavy then
			burst(center, accent, 24, 10, 22, 0.42, 0.3, 0.6)
			flash(center, accent, 11, 0.18)
			shockwave(center, accent, data.Ore == "Heart" and 16 or 8.5, 0.34)
			if data.Ore == "Stone" or data.Ore == "Dirt" or data.Ore == "Coal" then
				dustPuff(center, baseColor)
			else
				burst(center, COLORS.white, 8, 12, 24, 0.22, 0.2, 0.45)
			end
			spawnChips(center, baseColor, data.Ore, data.Ore == "Heart" and 16 or 8)
			if now >= (fxBreakTextAt or 0) or data.Ore == "Heart" or data.Ore == "Crystal" then
				fxBreakTextAt = now + 0.06
				floatingText(
					center + Vector3.new(0, 2.6, 0),
					"+1 " .. (def and def.Name or "Block"),
					def and def.IconColor or COLORS.gold,
					data.Ore == "Heart" and 24 or 18,
					4.8
				)
			end
		else
			burst(center, accent, 4, 8, 16, 0.3, 0.2, 0.4)
		end
		if now >= (fxBreakSoundAt or 0) then
			fxBreakSoundAt = now + 0.05
			local pitch = 0.88 + math.random() * 0.22
			if data.Ore == "Dirt" or data.Ore == "Stone" then
				pitch *= 0.8
			elseif data.Ore == "Heart" then
				pitch = 0.65
			end
			playSound(SOUND_BREAK, 0.28, pitch)
		end
	elseif kind == "Sell" then
		local position = data.Position
		if typeof(position) == "Vector3" then
			floatingText(position, "+" .. formatNumber(data.Amount or 0) .. " Coins", COLORS.green, 22, 4)
			burst(position, COLORS.gold, 14, 6, 12, 0.3, 0.35, 0.7)
			flash(position, COLORS.gold, 9, 0.2)
		end
		playSound(SOUND_COIN, 0.45, 1)
	elseif kind == "Upgrade" then
		local color = typeof(data.Color) == "Color3" and data.Color or COLORS.gold
		if typeof(data.Position) == "Vector3" then
			burst(data.Position, color, 24, 10, 20, 0.4, 0.35, 0.75)
			shockwave(data.Position, color, 9, 0.4)
		end
	elseif kind == "HeartBurst" then
		local position = data.Position
		if typeof(position) == "Vector3" then
			burst(position, COLORS.pink, 28, 14, 28, 0.58, 0.5, 0.95)
			burst(position, COLORS.gold, 24, 10, 22, 0.46, 0.5, 0.95)
			shockwave(position, COLORS.pink, 22, 0.6)
			flash(position, COLORS.pink, 24, 0.5)
		end
	elseif kind == "SummitBurst" then
		local position = data.Position
		if typeof(position) == "Vector3" then
			burst(position, COLORS.gold, 26, 14, 26, 0.52, 0.5, 0.95)
			burst(position, COLORS.cyan, 20, 10, 20, 0.44, 0.5, 0.95)
			shockwave(position, COLORS.gold, 18, 0.55)
			flash(position, COLORS.gold, 20, 0.4)
		end
	elseif kind == "Smelt" then
		if typeof(data.Position) == "Vector3" then
			smokeBurst(data.Position)
		end
		playSound(SOUND_BREAK, 0.22, 0.5)
	elseif kind == "CaseBurst" then
		local color = typeof(data.Color) == "Color3" and data.Color or COLORS.gold
		if typeof(data.Position) == "Vector3" then
			burst(data.Position, color, 28, 12, 24, 0.5, 0.45, 0.85)
			shockwave(data.Position, color, 12, 0.45)
		end
	elseif kind == "CrystalBurst" then
		-- Crystals pop out of the spot they were found and fly to the wallet.
		local position = data.Position
		if typeof(position) == "Vector3" then
			burst(position, CRYSTAL_BLUE, 20, 10, 22, 0.5, 0.4, 0.8)
			burst(position, CRYSTAL_LIGHT, 12, 8, 16, 0.4, 0.35, 0.7)
			shockwave(position, CRYSTAL_BLUE, 12, 0.5)
			floatingText(
				position + Vector3.new(0, 2.5, 0),
				"+" .. tostring(data.Amount or 1) .. " Crystal",
				CRYSTAL_LIGHT,
				20,
				7
			)
			flyCrystalsToWallet(position, math.min(8, (data.Amount or 1) + 3))
		end
		playSound(SOUND_UPGRADE, 0.42, 1.25)
	elseif kind == "RelicBurst" then
		-- v11: a unique Relic unearthed on a later mountain.
		local position = data.Position
		local color = typeof(data.Color) == "Color3" and data.Color or COLORS.amber
		if typeof(position) == "Vector3" then
			burst(position, color, 34, 14, 30, 0.62, 0.55, 1.0)
			burst(position, COLORS.gold, 24, 10, 24, 0.5, 0.5, 0.95)
			shockwave(position, color, 20, 0.6)
			flash(position, color, 24, 0.5)
			floatingText(position + Vector3.new(0, 3.4, 0), "RELIC! " .. (data.Name or ""), COLORS.gold, 24, 7.5)
		end
		playSound(SOUND_UPGRADE, 0.5, 0.92)
	elseif kind == "EventDrop" then
		-- v13 Gold Rush: a bonus Gold Ore pops into the backpack.
		local position = data.Position
		if typeof(position) == "Vector3" then
			local color = typeof(data.Color) == "Color3" and data.Color or COLORS.gold
			floatingText(position, "BONUS " .. (data.Name or ""), color, 17, 5)
			burst(position, color, 10, 6, 12, 0.34, 0.35, 0.7)
		end
		playSound(SOUND_COIN, 0.3, 1.15)
	elseif kind == "Celebrate" then
		local color = typeof(data.Color) == "Color3" and data.Color or COLORS.gold
		local position = data.Position
		if typeof(position) == "Vector3" then
			burst(position, color, 34, 12, 26, 0.56, 0.55, 1.0)
			burst(position, COLORS.white, 18, 8, 20, 0.42, 0.5, 0.95)
			shockwave(position, color, 24, 0.6)
			flash(position, color, 26, 0.5)
			if type(data.Text) == "string" and data.Text ~= "" then
				floatingText(position + Vector3.new(0, 4.5, 0), data.Text, color, 26, 8)
			end
		end
		playSound(SOUND_UPGRADE, 0.38, 1.08)
	elseif kind == "Banner" then
		showBanner(data.Title, data.Subtitle, data.Theme)
	end
end

FXEvent.OnClientEvent:Connect(handleFX)
NotifyEvent.OnClientEvent:Connect(function(text, kind)
	if type(text) == "string" then
		showToast(text, kind)
	end
end)

-- ===========================================================================
-- Input: desktop hold-to-mine, mobile MINE button, gamepad X
-- ===========================================================================

local mouseHeld = false
local touchHeld = false
local gamepadHeld = false

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseHeld = true
	elseif input.KeyCode == Enum.KeyCode.ButtonX or input.KeyCode == Enum.KeyCode.ButtonR2 then
		gamepadHeld = true
	elseif input.KeyCode == Enum.KeyCode.ButtonB and player:GetAttribute("DrivingExcavator") == true then
		-- Gamepad B hops out of the Excavator cab.
		ExcavatorActionEvent:FireServer("exit")
	elseif input.KeyCode == Enum.KeyCode.ButtonB and player:GetAttribute("DrivingDrill") == true then
		-- Gamepad B hops out of the Giant Drill cab.
		DrillRigActionEvent:FireServer("exit")
	elseif input.KeyCode == Enum.KeyCode.ButtonB and player:GetAttribute("DrivingMoleTank") == true then
		-- Gamepad B hops out of the Mole Tank cab.
		MoleTankActionEvent:FireServer("exit")
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseHeld = false
	end
	if input.KeyCode == Enum.KeyCode.ButtonX or input.KeyCode == Enum.KeyCode.ButtonR2 then
		gamepadHeld = false
	end
end)

local function releaseMineButton()
	touchHeld = false
	if mineButton then
		mineButton.BackgroundColor3 = COLORS.gold
	end
end

mineButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		touchHeld = true
		mineButton.BackgroundColor3 = COLORS.amber
	end
end)
mineButton.InputEnded:Connect(releaseMineButton)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		releaseMineButton()
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	mouseHeld = false
	gamepadHeld = false
	releaseMineButton()
end)

helpButton.Activated:Connect(function()
	-- toggleHelpCard is defined with the other help-card helpers after the
	-- menu builders; it opens or closes the same card the lobby kiosk uses.
	toggleHelpCard()
end)
modalButton.Activated:Connect(function()
	modalOverlay.Visible = false
end)
exitRigButton.Activated:Connect(function()
	if player:GetAttribute("DrivingExcavator") == true then
		ExcavatorActionEvent:FireServer("exit")
	elseif player:GetAttribute("DrivingDrill") == true then
		DrillRigActionEvent:FireServer("exit")
	elseif player:GetAttribute("DrivingMoleTank") == true then
		MoleTankActionEvent:FireServer("exit")
	end
end)

-- v15 QoL: "Return to camp" / unstuck button. Mirrors the server's 25-second
-- cooldown locally so the label counts down and repeat clicks do nothing.
returnCampButton.Activated:Connect(function()
	local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	if phase ~= "Running" then
		return
	end
	local now = os.clock()
	if returnState.readyAt > now then
		return
	end
	returnState.readyAt = now + 25
	ReturnToCampEvent:FireServer()
end)

-- ===========================================================================
-- Target highlight + HUD state
-- ===========================================================================

-- v14: mountain blocks are invisible terrain hitboxes now, and Highlight needs
-- a visible mesh to wrap. The target marker is instead a small local glowing
-- box placed over the targeted block cell, with a selection outline around it.
-- (One table local, not two: this script is at Luau's 200-local limit.)
local targetMarker = {}
targetMarker.box = Instance.new("Part")
targetMarker.box.Name = "MineTargetMarker"
targetMarker.box.Anchored = true
targetMarker.box.CanCollide = false
targetMarker.box.CanQuery = false
targetMarker.box.CanTouch = false
targetMarker.box.CastShadow = false
targetMarker.box.Material = Enum.Material.SmoothPlastic
targetMarker.box.Transparency = 0.68
targetMarker.box.Size = Vector3.new(Config.BlockSize, Config.BlockSize, Config.BlockSize)
targetMarker.box.Visible = false
targetMarker.box.Parent = workspace

targetMarker.outline = Instance.new("SelectionBox")
targetMarker.outline.Name = "MineTargetOutline"
targetMarker.outline.Adornee = targetMarker.box
targetMarker.outline.LineThickness = 0.09
targetMarker.outline.SurfaceTransparency = 1
targetMarker.outline.Transparency = 0.1
targetMarker.outline.Color3 = COLORS.cyan
targetMarker.outline.Parent = targetMarker.box

local defaultHintText
if preferTouch then
	defaultHintText = "Aim with the center dot and hold MINE to dig"
elseif isGamepad and not hasKeyboard then
	defaultHintText = "Hold X while looking at a block to mine"
else
	defaultHintText = "Hold left click on a block to mine  |  Use E at camp stations"
end
local equipHintText
if preferTouch then
	equipHintText = "Tap your Pickaxe or a power tool in the hotbar to equip it"
else
	equipHintText = "Equip your Pickaxe or a power tool from the hotbar to mine"
end
local fullHintText = "Backpack full! Walk to the Ore Smelter at camp to sell."
local lobbyHintText = "Press M for the Mountains menu  |  Pick a difficulty pad to start a run"
local driveHintText
if preferTouch then
	driveHintText =
		"Thumbstick drives the Excavator - push the bucket into the mountain - tap EXIT EXCAVATOR to hop out"
elseif isGamepad and not hasKeyboard then
	driveHintText = "Left stick drives the Excavator - push the bucket into the mountain - B or EXIT hops out"
else
	driveHintText = "DRIVING: W/S drive  |  A/D steer  |  push the bucket into the mountain  |  E hops out"
end
local drillHintText
if preferTouch then
	drillHintText = "Thumbstick drives the Giant Drill - HOLD the MINE button to drill - tap EXIT DRILL to hop out"
elseif isGamepad and not hasKeyboard then
	drillHintText = "Left stick drives the Giant Drill - HOLD X to drill - B or EXIT hops out"
else
	drillHintText = "DRIVING: W/S drive  |  A/D steer  |  HOLD LEFT CLICK to drill  |  E hops out"
end

local lastHintText = ""
local lastTargetKey = ""
local lastStationKey = ""

local hudCache = {
	wallet = -1,
	walletKind = "",
	crystals = -1,
	ore = -1,
	capacity = -1,
	pick = -1,
	pickGrade = -1,
	bagTier = -1,
	boots = -1,
	blocksLeft = -1,
	blocksTotal = -1,
	heartFound = nil,
	mountain = nil,
}

-- Returns lobby Cash, mountain Coins and backpack ore count.
local function getWallet()
	local stats = player:FindFirstChild("leaderstats")
	local cash, coins, ore = 0, 0, 0
	if stats then
		local cashValue = stats:FindFirstChild("Cash")
		local coinsValue = stats:FindFirstChild("Coins")
		local oreValue = stats:FindFirstChild("Ore")
		if cashValue and cashValue:IsA("IntValue") then
			cash = cashValue.Value
		end
		if coinsValue and coinsValue:IsA("IntValue") then
			coins = coinsValue.Value
		end
		if oreValue and oreValue:IsA("IntValue") then
			ore = oreValue.Value
		end
	end
	return cash, coins, ore
end

-- The single Tool currently held by the character (Pickaxe, Excavator or
-- Drill). Every mining tool carries a ToolKind attribute plus DisplayName and
-- SwingCooldown, so the HUD and hold-to-mine logic work for all of them.
local function getEquippedTool(character)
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

local function refreshTopHud()
	local cash, coins, ore = getWallet()
	local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	local showCoins = phase == "Running"
	local shown = showCoins and coins or cash
	local kind = showCoins and "COINS" or "CASH"
	local pickTier = player:GetAttribute("PickTier") or 1
	local pickGrade = player:GetAttribute("PickGrade") or 1
	local equippedTool = getEquippedTool(player.Character)
	local equippedName = equippedTool and equippedTool:GetAttribute("DisplayName") or nil
	local heldName = (type(equippedName) == "string" and equippedName ~= "") and equippedName
		or Shared.pickaxeName(pickTier, pickGrade)
	local bagTier = player:GetAttribute("BagTier") or 1
	local bootsTier = player:GetAttribute("BootsTier") or 1
	local bagDef = Shared.Backpacks[bagTier] or Shared.Backpacks[1]
	local capacity = player:GetAttribute("BagCapacity") or bagDef.Capacity
	local crystals = player:GetAttribute("Crystals") or 0

	if hudCache.wallet ~= shown or hudCache.walletKind ~= kind then
		hudCache.wallet = shown
		hudCache.walletKind = kind
		coinLabel.Text = "$" .. formatNumber(shown)
		walletKindLabel.Text = kind
		walletKindLabel.TextColor3 = showCoins and COLORS.green or COLORS.gold
		walletAccent.BackgroundColor3 = showCoins and COLORS.green or COLORS.gold
		cashIcon.Visible = not showCoins
		coinsIcon.Visible = showCoins
		pulseScale(coinScale, 1.14, 0.24)
	end
	if hudCache.crystals ~= crystals then
		hudCache.crystals = crystals
		crystalLabel.Text = formatNumber(crystals)
		pulseScale(crystalScale, 1.15, 0.24)
	end
	if hudCache.ore ~= ore or hudCache.capacity ~= capacity then
		hudCache.ore = ore
		hudCache.capacity = capacity
		local ratio = capacity > 0 and ore / capacity or 0
		if capacity > 0 and ore >= capacity then
			oreLabel.Text = string.format("BACKPACK FULL  %d / %d", ore, capacity)
			oreLabel.TextColor3 = COLORS.red
		elseif ratio >= 0.8 then
			-- v15 QoL: amber warning from 80% full (flashes in the run loop below).
			oreLabel.Text = string.format("BACKPACK %d%% FULL  %d / %d", math.floor(ratio * 100 + 0.5), ore, capacity)
			oreLabel.TextColor3 = COLORS.amber
		else
			oreLabel.Text = string.format("ORE %d / %d", ore, capacity)
			oreLabel.TextColor3 = COLORS.cyan
		end
		tweenBar(oreBarFill, "ore", UDim2.new(capacity > 0 and math.clamp(ratio, 0, 1) or 0, 0, 1, 0), 0.18)
	end
	-- v15 QoL: the 80%-full label flashes, plus a single toast when you cross
	-- the threshold (and the waypoint arrow switches to the Smelter at 100%).
	local phaseNow = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	if hudCache.capacity > 0 then
		local ratio = hudCache.ore / hudCache.capacity
		if ratio >= 0.8 and ratio < 1 and phaseNow == "Running" then
			oreLabel.TextColor3 = (math.floor(os.clock() * 3) % 2 == 0) and COLORS.amber or COLORS.white
		end
		if phaseNow == "Running" then
			if ratio < 0.8 then
				bagWarned = false
			elseif ratio < 1 and not bagWarned then
				bagWarned = true
				showToast("Backpack 80% full - head to the Ore Smelter soon!", "warn")
			end
		end
	end
	if hudCache.pick ~= pickTier or hudCache.pickGrade ~= pickGrade or hudCache.heldName ~= heldName then
		hudCache.pick = pickTier
		hudCache.pickGrade = pickGrade
		hudCache.heldName = heldName
		pickLabel.Text = heldName
	end
	if hudCache.bagTier ~= bagTier then
		hudCache.bagTier = bagTier
	end
	if hudCache.boots ~= bootsTier then
		hudCache.boots = bootsTier
		local boots = Shared.Boots[bootsTier] or Shared.Boots[1]
		bootsLabel.Text = boots.Name
	end

	-- v11: the top-right panel names whichever mountain is being dug, in its
	-- own accent colour, so every mountain reads as its own place.
	local mountainKey = ReplicatedStorage:GetAttribute("ActiveMountain") or "Verdant"
	if hudCache.mountain ~= mountainKey then
		hudCache.mountain = mountainKey
		local mdef = Shared.Mountains[mountainKey] or Shared.Mountains.Verdant
		progressTitle.Text = string.upper(mdef.Name) .. " EXCAVATED"
		progressTitle.TextColor3 = mdef.Accent
	end

	local blocksLeft = ReplicatedStorage:GetAttribute("BlocksLeft") or 0
	local blocksTotal = ReplicatedStorage:GetAttribute("BlocksTotal") or 0
	local heartFound = ReplicatedStorage:GetAttribute("HeartFound") == true

	if hudCache.blocksLeft ~= blocksLeft or hudCache.blocksTotal ~= blocksTotal then
		hudCache.blocksLeft = blocksLeft
		hudCache.blocksTotal = blocksTotal
		local frac = blocksTotal > 0 and math.clamp(1 - blocksLeft / blocksTotal, 0, 1) or 0
		tweenBar(progressBarFill, "progress", UDim2.new(frac, 0, 1, 0), 0.35)
		progressPercent.Text = string.format("%d%%", math.floor(frac * 100 + 0.5))
		blocksLeftLabel.Text = formatNumber(blocksLeft) .. " blocks left"
	end
	if hudCache.heartFound ~= heartFound then
		hudCache.heartFound = heartFound
		heartLabel.Text = heartFound and "Heart: FOUND" or "Heart: hidden"
		heartLabel.TextColor3 = heartFound and COLORS.gold or COLORS.pink
	end
end

local cachedCharacter = nil
local rayParams = nil

local function getRayParams(character)
	if character ~= cachedCharacter or not rayParams then
		cachedCharacter = character
		rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.IgnoreWater = true
		if character then
			rayParams.FilterDescendantsInstances = { character, fxFolder }
		else
			rayParams.FilterDescendantsInstances = { fxFolder }
		end
	end
	return rayParams
end

-- v15 swing-area preview + target cache. The preview is a pool of invisible
-- parts (with thin SelectionBox outlines) reused every frame - nothing is
-- allocated per swing. (Globals: the main chunk is at Luau's 200-local limit.)
areaPreview = { pool = {}, shown = 0, count = 0 }
areaRefreshKey = ""
targetState = { ix = nil, iz = nil, k = nil, center = nil, hitPos = nil, nextAt = 0 }

-- Integer (dx, dz) offsets of every block the equipped tool will hit on the
-- target's layer, or nil for single-target tools. Pickaxes shrink with height
-- exactly like the server's onMine; power tools keep a fixed square patch.
function M15.swingOffsetsFor(tool, k)
	if not tool then
		return nil
	end
	local kind = tool:GetAttribute("ToolKind")
	local toolDef = kind and Shared.PowerTools[kind] or nil
	if toolDef then
		local radius = toolDef.AreaRadius or 0
		if radius > 0 then
			return Shared.squareAreaOffsets(radius)
		end
		return nil
	end
	local tierIndex = player:GetAttribute("PickTier") or 1
	local elevation = mPeak > 1 and math.clamp(k / (mPeak - 1), 0, 1) or 0
	return Shared.discAreaOffsets(Shared.pickaxeAreaRadius(tierIndex, elevation))
end

-- Outlines every live block in the swing patch; returns how many there are.
function M15.setAreaPreview(target, offsets)
	local pool = areaPreview.pool
	local shown = 0
	local B = mB
	if target and target.ix and mOreBuf then
		local list = offsets or { { dx = 0, dz = 0 } }
		for _, off in ipairs(list) do
			local ix, iz, k = target.ix + off.dx, target.iz + off.dz, target.k
			if M15.mOreAt(ix, iz, k) then
				shown += 1
				local part = pool[shown]
				if not part then
					if shown > 48 then
						break
					end
					part = Instance.new("Part")
					part.Name = "MineAreaCell"
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.CastShadow = false
					part.Transparency = 1
					part.Size = Vector3.new(B - 0.16, B - 0.16, B - 0.16)
					local box = Instance.new("SelectionBox")
					box.Name = "Outline"
					box.Adornee = part
					box.LineThickness = 0.04
					box.SurfaceTransparency = 1
					box.Transparency = 0.25
					box.Color3 = COLORS.cyan
					box.Parent = part
					part.Parent = workspace
					pool[shown] = part
				end
				part.CFrame = CFrame.new(mCX + ix * B, k * B + B * 0.5, mCZ + iz * B)
				local box = part:FindFirstChild("Outline")
				if box then
					-- The aimed block stays white; the rest of the patch is cyan.
					-- (Parts have no Visible property: hide an unused slot by
					-- making its SelectionBox fully transparent.)
					box.Transparency = 0.25
					box.Color3 = (off.dx == 0 and off.dz == 0) and COLORS.white or COLORS.cyan
				end
			end
		end
	end
	for i = shown + 1, areaPreview.shown do
		local part = pool[i]
		local box = part and part:FindFirstChild("Outline")
		if box and box.Transparency < 1 then
			box.Transparency = 1
		end
	end
	areaPreview.shown = shown
	return shown
end

-- v15: turns a terrain hit point into a grid cell. The probe is nudged back
-- along the ray a fraction of a stud so hitting a face dead-on still lands
-- inside the voxel it belongs to (top faces sit exactly on the cell border).
function M15.hitToCell(origin, direction)
	local probe = origin - direction * 0.35
	local ix = math.floor((probe.X - mCX) / mB + 0.5)
	local iz = math.floor((probe.Z - mCZ) / mB + 0.5)
	local k = math.floor(probe.Y / mB)
	if M15.mOreAt(ix, iz, k) then
		return ix, iz, k
	end
	-- Edge cases (voxel corners, the smoothed top face): try the raw hit point
	-- and the nearest neighbouring cells in the same column.
	local candidates = {
		{ math.floor((origin.X - mCX) / mB + 0.5), math.floor((origin.Z - mCZ) / mB + 0.5), math.floor(origin.Y / mB) },
		{ ix, iz, k - 1 },
		{ ix - 1, iz, k },
		{ ix + 1, iz, k },
		{ ix, iz - 1, k },
		{ ix, iz + 1, k },
	}
	for _, c in ipairs(candidates) do
		if M15.mOreAt(c[1], c[2], c[3]) then
			return c[1], c[2], c[3]
		end
	end
	return nil
end

-- Returns { ix, iz, k, center, hitPos } for the live mountain block under the
-- crosshair/mouse, or nil. v15: the mountain is Roblox Terrain now, so the ray
-- hits the terrain and the hit position is looked up in the data grid.
local function findTarget(character, useCenterAim)
	local camera = layoutCamera
	if not camera or not mOreBuf then
		return nil
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end

	local ray
	if useCenterAim then
		local vp = camera.ViewportSize
		ray = camera:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
	else
		local mousePos = UserInputService:GetMouseLocation()
		ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
	end

	local result = workspace:Raycast(ray.Origin, ray.Direction * 110, getRayParams(character))
	if not result then
		return nil
	end
	-- Normal case: the mountain is Roblox Terrain. If the terrain write ever
	-- fails, the server's fallback cubes carry a MineBlock attribute instead.
	local hitInstance = result.Instance
	local okHit = hitInstance == workspace.Terrain
		or (hitInstance:IsA("BasePart") and hitInstance:GetAttribute("MineBlock") == true)
	if not okHit then
		return nil
	end
	local dir = ray.Direction
	if dir.Magnitude < 1e-4 then
		return nil
	end
	local ix, iz, k = M15.hitToCell(result.Position, dir.Unit)
	if not ix then
		return nil
	end
	local center = Vector3.new(mCX + ix * mB, k * mB + mB * 0.5, mCZ + iz * mB)
	if (root.Position - center).Magnitude > Config.Reach + 5.0 then
		return nil
	end
	return { ix = ix, iz = iz, k = k, center = center, hitPos = result.Position }
end

-- Picks the nearest camp station and describes what it offers right now.
local function describeStation(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local position = root.Position
	local _, coins = getWallet() -- mountain Coins, used at every camp station
	local best = nil
	local bestDistance = math.huge

	local function near(location)
		local dx = position.X - location.X
		local dz = position.Z - location.Z
		return math.sqrt(dx * dx + dz * dz), math.abs(position.Y - location.Y) < 16
	end

	-- Forge: temporary regular-tier upgrades for this run, paid with Coins.
	local forgeDistance, forgeNear = near(Shared.Locations.Forge)
	if forgeNear and forgeDistance <= 12.5 then
		bestDistance = forgeDistance
		local pickTier = player:GetAttribute("PickTier") or 1
		local pickGrade = player:GetAttribute("PickGrade") or 1
		local nextTier = Shared.Pickaxes[pickTier + 1]
		if nextTier then
			local cost = nextTier.Cost
			local affordable = coins >= cost
			-- v15 QoL: show how wide the next pickaxe's swing is before you buy.
			local nextBase = Shared.discBlockCount(Shared.pickaxeAreaRadius(pickTier + 1, 0))
			local nextTop = Shared.discBlockCount(Shared.pickaxeAreaRadius(pickTier + 1, 1))
			best = {
				key = string.format("Forge:%d:%d:%s", pickTier, pickGrade, affordable and "y" or "n"),
				title = "PICKAXE FORGE",
				accent = COLORS.gold,
				detail = Shared.pickaxeName(pickTier, pickGrade),
				cost = formatNumber(cost) .. " Coins",
				costColor = affordable and COLORS.green or COLORS.red,
				status = affordable and string.format("Next: %s - temporary, resets after this run.", nextTier.Name)
					or string.format("Next: %s - %s Coins short.", nextTier.Name, formatNumber(cost - coins)),
				area = string.format("Next tier: %d blocks at base  ·  %d at summit", nextBase, nextTop),
			}
		else
			local curBase = Shared.discBlockCount(Shared.pickaxeAreaRadius(pickTier, 0))
			local curTop = Shared.discBlockCount(Shared.pickaxeAreaRadius(pickTier, 1))
			best = {
				key = "Forge:max:" .. pickGrade,
				title = "PICKAXE FORGE",
				accent = COLORS.gold,
				detail = Shared.pickaxeName(pickTier, pickGrade),
				cost = "MAX",
				costColor = COLORS.muted,
				status = "Top tier for this run - resets to Wooden (with its permanent grade) after the run.",
				area = string.format("Top tier: %d blocks at base  ·  %d at summit", curBase, curTop),
			}
		end
	end

	-- Backpack Tent and Boots Stand: permanent upgrades, still paid with run Coins.
	local upgrades = {
		{
			key = "Backpacks",
			location = Shared.Locations.Backpacks,
			title = "BACKPACK TENT",
			accent = COLORS.cyan,
			attr = "BagTier",
			list = Shared.Backpacks,
		},
		{
			key = "Boots",
			location = Shared.Locations.Boots,
			title = "BOOTS STAND",
			accent = COLORS.green,
			attr = "BootsTier",
			list = Shared.Boots,
		},
	}
	for _, station in ipairs(upgrades) do
		local distance, closeEnough = near(station.location)
		if closeEnough and distance <= 12.5 and distance < bestDistance then
			bestDistance = distance
			local tier = player:GetAttribute(station.attr) or 1
			local nextTier = station.list[tier + 1]
			if nextTier then
				local affordable = coins >= nextTier.Cost
				best = {
					key = string.format("%s:%d:%s", station.key, tier, affordable and "y" or "n"),
					title = station.title,
					accent = station.accent,
					detail = "Next: " .. nextTier.Name,
					cost = formatNumber(nextTier.Cost) .. " Coins",
					costColor = affordable and COLORS.green or COLORS.red,
					status = affordable and "Affordable - use the station prompt to upgrade."
						or string.format("Mine more ore - %s Coins short.", formatNumber(nextTier.Cost - coins)),
				}
			else
				local current = station.list[tier] or station.list[1]
				best = {
					key = string.format("%s:%d:max", station.key, tier),
					title = station.title,
					accent = station.accent,
					detail = current.Name .. " (maxed)",
					cost = "MAX",
					costColor = COLORS.muted,
					status = "Fully upgraded - nothing left to buy here.",
				}
			end
		end
	end

	-- The Smelter pays Coins for your backpack.
	local smelterDistance, smelterNear = near(Shared.Locations.Smelter)
	if smelterNear and smelterDistance <= 12.5 and smelterDistance < bestDistance then
		local _, _, ore = getWallet()
		local bagValue = player:GetAttribute("BagValue") or 0
		if ore > 0 then
			best = {
				key = string.format("Smelter:full:%d", bagValue),
				title = "ORE SMELTER",
				accent = COLORS.amber,
				detail = string.format("Sell %d ore", ore),
				cost = "+" .. formatNumber(bagValue) .. " Coins",
				costColor = COLORS.green,
				status = "Step onto the glowing grate to sell for Coins automatically.",
			}
		else
			best = {
				key = "Smelter:empty",
				title = "ORE SMELTER",
				accent = COLORS.amber,
				detail = "Backpack is empty",
				cost = "",
				costColor = COLORS.muted,
				status = "Mine some blocks on the mountain, then come back here.",
			}
		end
	end

	return best
end

local function updateStationPanel(station)
	if not station then
		if lastStationKey ~= "" then
			lastStationKey = ""
			stationPanel.Visible = false
		end
		return
	end
	if station.key ~= lastStationKey then
		lastStationKey = station.key
		stationPanel.Visible = true
		stationTitle.Text = station.title
		stationTitle.TextColor3 = station.accent
		stationStroke.Color = station.accent
		stationDetail.Text = station.detail
		stationCost.Text = station.cost
		stationCost.TextColor3 = station.costColor
		stationArea.Text = station.area or ""
		stationStatus.Text = station.status
	end
end

local function updateHintPill(text)
	if text ~= lastHintText then
		lastHintText = text
		hintLabel.Text = text
	end
end

-- v15: reads the target's ore, HP and swing-area count straight from the data
-- grid, outlines every block a swing hits, and updates the panel. Returns true
-- while a live block is targeted.
local function updateTargetPanel(target, tool)
	local idx = nil
	local oreKey = nil
	if target and target.ix and mOreBuf then
		idx = M15.mCellIdx(target.ix, target.iz, target.k)
		if idx then
			local oreIndex = buffer.readu8(mOreBuf, idx)
			if oreIndex ~= 0 then
				oreKey = mOres[oreIndex]
			end
		end
	end
	local def = oreKey and Blocks[oreKey] or nil
	if not target or not target.ix or not def or not idx then
		if lastTargetKey ~= "" then
			lastTargetKey = ""
			targetPanel.Visible = false
		end
		targetMarker.box.Visible = false
		if areaPreview.shown > 0 then
			areaRefreshKey = ""
			areaPreview.count = 0
			M15.setAreaPreview(nil)
		end
		return false
	end

	local hp = buffer.readu8(mHpBuf, idx)
	local maxHp = math.max(1, buffer.readu8(mMaxBuf, idx))
	local toolKind = tool and tostring(tool:GetAttribute("ToolKind")) or "Pickaxe"
	local tierKey = toolKind == "Pickaxe" and tostring(player:GetAttribute("PickTier") or 1) or ""
	-- Re-outline when the aimed cell, the tool, or the grid (breaks) changes.
	local areaKey = string.format("%d:%d:%d:%s:%s:%d", target.ix, target.iz, target.k, toolKind, tierKey, mGridRev)
	if areaKey ~= areaRefreshKey then
		areaRefreshKey = areaKey
		areaPreview.count = M15.setAreaPreview(target, M15.swingOffsetsFor(tool, target.k))
	end
	local areaShown = areaPreview.count or 1

	local key = string.format("%s:%d:%d:%d", oreKey, hp, maxHp, areaShown)
	if key ~= lastTargetKey then
		lastTargetKey = key
		targetPanel.Visible = true
		local iconColor = def.IconColor or def.Accent
		local panelColor = iconColor:Lerp(COLORS.white, 0.25)
		targetStroke.Color = panelColor
		targetIcon.BackgroundColor3 = iconColor
		targetName.Text = def.Name
		if oreKey == "Crystal" then
			targetMeta.Text = string.format("1 Crystal  ·  Area: %d blocks", areaShown)
		else
			targetMeta.Text = string.format("$%s  ·  Area: %d blocks", formatNumber(def.Value), areaShown)
		end
		targetHpLabel.Text = string.format("HP %d / %d", math.max(0, math.floor(hp + 0.5)), maxHp)
		targetHpFill.BackgroundColor3 = panelColor
		tweenBar(targetHpFill, "targetHp", UDim2.new(math.clamp(hp / maxHp, 0, 1), 0, 1, 0), 0.12)
		targetMarker.box.Color = iconColor
		targetMarker.outline.Color3 = panelColor
	end
	targetMarker.box.Size = Vector3.new(mB + 0.24, mB + 0.24, mB + 0.24)
	targetMarker.box.CFrame = CFrame.new(target.center)
	targetMarker.box.Visible = true
	return true
end

-- ===========================================================================
-- Timer pill, Mystery Case overlay and Results overlay logic
-- ===========================================================================

local timerKey = ""
local caseRollBusy = false
local resultsVisible = false

local function difficultyStyle(key)
	return Shared.Difficulties[key] or { Name = "RUN", Color = COLORS.cyan, Multiplier = 1 }
end

local function refreshTimerPill()
	local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	local timeLeft = ReplicatedStorage:GetAttribute("TimeLeft") or 0
	local diffKey = ReplicatedStorage:GetAttribute("RunDifficulty") or ""
	local timeBonus = ReplicatedStorage:GetAttribute("TimeBonus") or 0
	local runCharm = player:GetAttribute("RunCharm") or 0

	local title, value, sub, accent, valueColor
	if phase == "Running" then
		local diff = difficultyStyle(diffKey)
		title = diff.Name .. " RUN"
		value = formatTime(timeLeft)
		accent = diff.Color
		valueColor = COLORS.white
		local bits = {}
		if runCharm > 0 then
			table.insert(bits, string.format("Lucky +%d%%", math.floor(runCharm * 100 + 0.5)))
		end
		if timeBonus > 0 then
			table.insert(bits, "Time +" .. formatTime(timeBonus))
		end
		sub = #bits > 0 and table.concat(bits, "  |  ") or "Mine, sell, upgrade!"
		if timeLeft <= 60 then
			title = diff.Name .. " - HURRY!"
			accent = COLORS.red
			valueColor = COLORS.red
		end
	elseif phase == "Starting" then
		local diff = difficultyStyle(diffKey)
		title = "GET READY"
		value = formatTime(timeLeft)
		sub = diff.Name .. " run starting..."
		accent = diff.Color
		valueColor = COLORS.white
	elseif phase == "Results" then
		title = "RUN OVER"
		value = "0:00"
		sub = "Check your results!"
		accent = COLORS.gold
		valueColor = COLORS.gold
	else
		title = "LOBBY"
		value = "READY"
		sub = "Pick a difficulty pad"
		accent = COLORS.cyan
		valueColor = COLORS.white
	end

	local key = table.concat({ phase, tostring(timeLeft), diffKey, tostring(timeBonus), tostring(runCharm) }, "|")
	if key == timerKey then
		return
	end
	timerKey = key
	timerTitle.Text = title
	timerTitle.TextColor3 = accent
	timerStroke.Color = accent
	timerValue.Text = value
	timerValue.TextColor3 = valueColor
	timerSub.Text = sub
end

-- v13: the small pill under the run timer - "NEXT EVENT IN 1:12" between
-- events, then the live event's name and remaining time in its colour.
eventPillKey = ""

function refreshEventPill()
	local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	local eventName = ReplicatedStorage:GetAttribute("EventName")
	local eventColor = ReplicatedStorage:GetAttribute("EventColor")
	local eventLeft = ReplicatedStorage:GetAttribute("EventLeft") or 0
	local nextIn = ReplicatedStorage:GetAttribute("NextEventIn") or 0

	local text = ""
	local color = COLORS.muted
	local visible = false
	if phase == "Running" or phase == "Starting" then
		if type(eventName) == "string" and eventName ~= "" then
			visible = true
			text = string.upper(eventName) .. "  " .. formatTime(math.max(0, tonumber(eventLeft) or 0))
			color = typeof(eventColor) == "Color3" and eventColor or COLORS.gold
		elseif (tonumber(nextIn) or 0) > 0 then
			visible = true
			text = "NEXT EVENT IN " .. formatTime(math.max(0, tonumber(nextIn) or 0))
			color = COLORS.muted
		end
	end

	eventPill.Visible = visible
	if text ~= eventPillKey then
		eventPillKey = text
		eventPillLabel.Text = text
		eventPillLabel.TextColor3 = color
		eventPillStroke.Color = color
	end
end

local function refreshCaseUI()
	local cash = getWallet()
	local charms = player:GetAttribute("Charms") or 0
	local timeBoosts = player:GetAttribute("TimeBoosts") or 0
	local cost = Shared.Case.RollCost
	caseCash.Text = "$" .. formatNumber(cash)
	caseBoosts.Text = string.format(
		"Lucky Charms: %d (+%d%% Coins each next run)  |  Time Boosts: %d (+%ds next run)",
		charms,
		charms * 25,
		timeBoosts,
		timeBoosts * 60
	)
	if cash >= cost then
		caseRollButton.Text = string.format("ROLL - $%s CASH", formatNumber(cost))
		caseRollButton.BackgroundColor3 = COLORS.gold
		caseRollButton.TextColor3 = COLORS.ink
	else
		caseRollButton.Text = string.format("NEED $%s CASH TO ROLL", formatNumber(cost))
		caseRollButton.BackgroundColor3 = COLORS.row
		caseRollButton.TextColor3 = COLORS.muted
	end
end

local function attemptCaseRoll()
	if caseRollBusy then
		return
	end
	local cash = getWallet()
	local cost = Shared.Case.RollCost
	if cash < cost then
		showToast(string.format("Need $%d Cash to roll the Mystery Case (you have $%d Cash).", cost, cash), "warn")
		return
	end
	caseRollBusy = true
	CaseRollEvent:FireServer()
	task.delay(0.6, function()
		caseRollBusy = false
	end)
end

caseRollButton.Activated:Connect(attemptCaseRoll)
caseCloseButton.Activated:Connect(function()
	caseOverlay.Visible = false
end)

CaseOpenEvent.OnClientEvent:Connect(function()
	modalOverlay.Visible = false
	pickMenuOverlay.Visible = false
	passOverlay.Visible = false
	skillsOverlay.Visible = false
	closeVehicleMenu()
	closeMountainsPanel()
	caseOverlay.Visible = true
	caseResultBanner.Visible = false
	caseRollBusy = false
	refreshCaseUI()
	playSound(SOUND_HIT, 0.18, 1.3)
end)

CaseCloseEvent.OnClientEvent:Connect(function()
	caseOverlay.Visible = false
end)

CaseResultEvent.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then
		return
	end
	local color = typeof(data.Color) == "Color3" and data.Color or COLORS.gold
	caseResultBanner.Visible = true
	caseResultStroke.Color = color
	caseResultTitle.Text = "YOU GOT: " .. string.upper(data.Name or "REWARD")
	caseResultTitle.TextColor3 = color

	local blurb = data.Blurb or ""
	if data.Kind == "cash" then
		blurb = "+$" .. formatNumber(data.Amount or 0) .. " Cash added to your lobby wallet!"
	elseif data.Kind == "charm" then
		blurb = "Next run: +25% Coins from ore per charm!"
	elseif data.Kind == "time" then
		blurb = "Next run: +60 seconds per Time Boost when you start a run!"
	end
	caseResultSub.Text = blurb

	caseBox.Rotation = 7
	TweenService:Create(caseBox, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 })
		:Play()
	refreshCaseUI()
	playSound(data.Kind == "cash" and SOUND_COIN or SOUND_UPGRADE, 0.45, data.Kind == "ALotOfCash" and 1.2 or 1)
	showToast(string.format("Mystery Case: %s - %s", data.Name or "Reward", blurb), "info")
	caseRollBusy = false
end)

-- ===========================================================================
-- Pickaxe Workshop menu logic (permanent grades bought with lobby Cash)
-- ===========================================================================

local pickMenuKey = ""

local function refreshPickaxeMenu(force)
	local cash = getWallet()
	local parts = { tostring(cash) }
	for tier = 1, #Shared.Pickaxes do
		parts[tier + 1] = tostring(player:GetAttribute("Tier" .. tier .. "Grade") or 1)
	end
	for _, toolKey in ipairs(Shared.PowerToolOrder) do
		parts[#parts + 1] = tostring(player:GetAttribute("Owns" .. toolKey) == true)
	end
	for _, equipKey in ipairs(Shared.EquipmentOrder) do
		parts[#parts + 1] = tostring(player:GetAttribute("Owns" .. equipKey) == true)
	end
	local key = table.concat(parts, "|")
	if not force and key == pickMenuKey then
		return
	end
	pickMenuKey = key
	pickMenuCash.Text = "$" .. formatNumber(cash) .. " CASH"

	for tierIndex, rowRef in ipairs(pickMenuRows) do
		local grade = player:GetAttribute("Tier" .. tierIndex .. "Grade") or 1
		local gradeDef = Shared.PickaxeGrades[grade] or Shared.PickaxeGrades[1]
		local visual = Shared.pickaxeVisual(tierIndex, grade)
		local damage, cooldown = Shared.pickaxeStats(tierIndex, grade)
		local gradeColor = grade >= 3 and Color3.fromRGB(126, 222, 130) or (grade == 2 and COLORS.gold or COLORS.muted)

		rowRef.nameLabel.Text = Shared.pickaxeName(tierIndex, grade)
		rowRef.nameLabel.TextColor3 = grade >= 3 and Color3.fromRGB(126, 222, 130)
			or (grade == 2 and COLORS.gold or visual.HeadColor:Lerp(COLORS.white, 0.35))
		rowRef.accent.BackgroundColor3 = visual.HeadColor
		rowRef.badgeLabel.Text = string.upper(gradeDef.Name)
		rowRef.badgeLabel.TextColor3 = gradeColor
		local areaBase = Shared.discBlockCount(Shared.pickaxeAreaRadius(tierIndex, 0))
		local areaTop = Shared.discBlockCount(Shared.pickaxeAreaRadius(tierIndex, 1))
		rowRef.statsLabel.Text = string.format(
			"Damage %d  |  Swing %.2fs  |  Area %d blocks at base, %d at summit",
			damage,
			cooldown,
			areaBase,
			areaTop
		)

		local cost = Shared.pickaxeUpgradeCost(tierIndex, grade)
		if not cost then
			rowRef.previewLabel.Text = "Fully upgraded - top grade"
			rowRef.previewLabel.TextColor3 = COLORS.muted
			rowRef.actionKind = "none"
			rowRef.actionButton.Text = "MAXED - MILITARY GRADE"
			rowRef.actionButton.Active = false
			rowRef.actionButton.BackgroundColor3 = COLORS.row
			rowRef.actionButton.TextColor3 = COLORS.muted
		else
			local nextGrade = grade + 1
			local nextName = Shared.pickaxeName(tierIndex, nextGrade)
			local nextDamage, nextCooldown = Shared.pickaxeStats(tierIndex, nextGrade)
			local affordable = cash >= cost
			rowRef.previewLabel.Text = string.format(
				"Next: %s - Damage %d, swing %.2fs, area %d",
				nextName,
				nextDamage,
				nextCooldown,
				areaBase
			)
			rowRef.previewLabel.TextColor3 = affordable and COLORS.green or COLORS.red
			rowRef.actionKind = "upgrade"
			rowRef.actionButton.Text = (nextGrade == 2 and "REINFORCE - $" or "MILITARY GRADE - $")
				.. formatNumber(cost)
				.. " CASH"
			rowRef.actionButton.Active = true
			rowRef.actionButton.BackgroundColor3 = affordable and COLORS.gold or COLORS.row
			rowRef.actionButton.TextColor3 = affordable and COLORS.ink or COLORS.muted
		end
	end

	for _, toolKey in ipairs(Shared.PowerToolOrder) do
		local def = Shared.PowerTools[toolKey]
		local rowRef = powerToolRows[toolKey]
		if def and rowRef then
			local owned = player:GetAttribute("Owns" .. toolKey) == true
			rowRef.accent.BackgroundColor3 = def.Color
			rowRef.nameLabel.Text = def.Name
			rowRef.statsLabel.Text = def.StatsLine
			rowRef.badgeLabel.Text = owned and "OWNED" or "ENDGAME"
			rowRef.badgeLabel.TextColor3 = owned and COLORS.green or COLORS.gold
			if owned then
				rowRef.previewLabel.Text = def.Blurb .. " Permanent - sits in your hotbar next to the Pickaxe."
				rowRef.previewLabel.TextColor3 = COLORS.green
				rowRef.actionKind = "none"
				rowRef.actionButton.Text = "OWNED - IN YOUR HOTBAR"
				rowRef.actionButton.Active = false
				rowRef.actionButton.BackgroundColor3 = COLORS.row
				rowRef.actionButton.TextColor3 = COLORS.green
			elseif (def.Cost or 0) <= 0 then
				-- v11 progression tool: never sold - earned by breaking a mountain's Heart.
				local from = def.RequiredMountain and Shared.Mountains[def.RequiredMountain] or nil
				local fromName = from and from.Name or "a later mountain"
				rowRef.badgeLabel.Text = "MOUNTAIN REWARD"
				rowRef.badgeLabel.TextColor3 = COLORS.gold
				rowRef.previewLabel.Text =
					string.format("Locked - break the %s Mountain Heart on %s to earn it.", fromName, fromName)
				rowRef.previewLabel.TextColor3 = COLORS.muted
				rowRef.actionKind = "none"
				rowRef.actionButton.Text = "EARN ON " .. string.upper(fromName)
				rowRef.actionButton.Active = false
				rowRef.actionButton.BackgroundColor3 = COLORS.row
				rowRef.actionButton.TextColor3 = COLORS.muted
			else
				local affordable = cash >= def.Cost
				rowRef.previewLabel.Text = string.format("%s Beats Military Grade Diamond (35 dmg, 0.21s).", def.Blurb)
				rowRef.previewLabel.TextColor3 = affordable and COLORS.green or COLORS.muted
				rowRef.actionKind = "buy_tool"
				rowRef.actionButton.Text = "BUY - $" .. formatNumber(def.Cost) .. " CASH"
				rowRef.actionButton.Active = true
				rowRef.actionButton.BackgroundColor3 = affordable and COLORS.gold or COLORS.row
				rowRef.actionButton.TextColor3 = affordable and COLORS.ink or COLORS.muted
			end
		end
	end

	for _, equipKey in ipairs(Shared.EquipmentOrder) do
		local def = Shared.Equipment[equipKey]
		local rowRef = equipmentRows[equipKey]
		if def and rowRef then
			local owned = player:GetAttribute("Owns" .. equipKey) == true
			rowRef.accent.BackgroundColor3 = def.Color
			rowRef.nameLabel.Text = def.Name
			rowRef.badgeLabel.Text = owned and "EQUIPPED" or "MOUNTAIN REWARD"
			rowRef.badgeLabel.TextColor3 = owned and COLORS.green or COLORS.gold
			local from = def.RequiredMountain and Shared.Mountains[def.RequiredMountain] or nil
			local fromName = from and from.Name or "Emberforge"
			if owned then
				rowRef.previewLabel.Text = def.Blurb
				rowRef.previewLabel.TextColor3 = COLORS.green
				rowRef.actionButton.Text = "ACTIVE - +12% COINS ON EVERY RUN"
				rowRef.actionButton.Active = false
				rowRef.actionButton.BackgroundColor3 = COLORS.row
				rowRef.actionButton.TextColor3 = COLORS.green
			else
				rowRef.previewLabel.Text =
					string.format("Locked - break the %s Mountain Heart on %s to earn it.", fromName, fromName)
				rowRef.previewLabel.TextColor3 = COLORS.muted
				rowRef.actionButton.Text = "EARN ON " .. string.upper(fromName)
				rowRef.actionButton.Active = false
				rowRef.actionButton.BackgroundColor3 = COLORS.row
				rowRef.actionButton.TextColor3 = COLORS.muted
			end
		end
	end
end

local function openPickaxeMenu()
	local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local inLobby = (phase == "Lobby" or phase == "Results") and root ~= nil and root.Position.Z >= 150
	if not inLobby then
		showToast("The Pickaxe Workshop is in the lobby - spend Cash there between runs!", "info")
		return
	end
	pickMenuOverlay.Visible = true
	modalOverlay.Visible = false
	caseOverlay.Visible = false
	passOverlay.Visible = false
	skillsOverlay.Visible = false
	closeVehicleMenu()
	closeMountainsPanel()
	refreshPickaxeMenu(true)
end

pickMenuButton.Activated:Connect(function()
	if pickMenuOverlay.Visible then
		pickMenuOverlay.Visible = false
	else
		openPickaxeMenu()
	end
end)
pickMenuCloseButton.Activated:Connect(function()
	pickMenuOverlay.Visible = false
end)
OpenPickaxeMenuEvent.OnClientEvent:Connect(function()
	openPickaxeMenu()
end)

RunResultsEvent.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then
		return
	end
	resultsVisible = true
	modalOverlay.Visible = false
	caseOverlay.Visible = false
	pickMenuOverlay.Visible = false
	passOverlay.Visible = false
	skillsOverlay.Visible = false
	closeVehicleMenu()
	closeMountainsPanel()
	local cleared = data.Reason == "cleared"
	resultsTitle.Text = cleared and "MOUNTAIN CLEARED!" or "RUN COMPLETE!"
	resultsTitle.TextColor3 = cleared and COLORS.green or COLORS.gold
	resultsStroke.Color = cleared and COLORS.green or COLORS.gold
	resultsSubtitle.Text = string.format(
		"%s  -  %s RUN  -  %s  -  %sx Coins",
		data.Mountain or "Verdant Peak",
		data.Difficulty or "RUN",
		formatTime(data.Duration or 0),
		tostring(data.Multiplier or 1)
	)
	resultsCash.Text = "+$" .. formatNumber(data.Cash or 0)
	local percent = math.clamp(tonumber(data.Percent) or 0, 0, 100)
	resultsPercent.Text = string.format("%.1f%%", percent)
	tweenBar(resultsPercentFill, "results", UDim2.new(percent / 100, 0, 1, 0), 0.7)

	local lines = {}
	table.insert(lines, "Mountain: " .. tostring(data.Mountain or "Verdant Peak"))
	table.insert(lines, string.format("Coins earned in the mountain: %s", formatNumber(data.CoinsEarned or 0)))
	if (data.CoinsSpent or 0) > 0 then
		table.insert(lines, string.format("Spent on mountain upgrades: -%s Coins", formatNumber(data.CoinsSpent)))
	end
	if (data.AutoSold or 0) > 0 then
		table.insert(lines, string.format("Backpack auto-sold at finish: +%s Coins", formatNumber(data.AutoSold)))
	end
	table.insert(lines, string.format("Coins banked as lobby Cash: +$%s", formatNumber(data.CoinsBanked or 0)))
	if (data.ClearBonus or 0) > 0 then
		table.insert(lines, string.format("Mountain clear bonus: +$%s Cash", formatNumber(data.ClearBonus)))
	end
	if (data.CoreBonus or 0) > 0 then
		table.insert(
			lines,
			string.format("Ember Core bonus: +$%s Cash (+12%% Coins forever)", formatNumber(data.CoreBonus))
		)
	end
	if (data.CharmBonus or 0) > 0 then
		table.insert(
			lines,
			string.format("Lucky Charm bonus: +%d%% Coins from ore", math.floor(data.CharmBonus * 100 + 0.5))
		)
	end
	if (data.TimeBonus or 0) > 0 then
		table.insert(lines, string.format("Time Boost added: +%s", formatTime(data.TimeBonus)))
	end
	table.insert(lines, string.format("Blocks mined by you: %s", formatNumber(data.BlocksMined or 0)))
	table.insert(lines, string.format("Mountain size: %s blocks", formatNumber(data.BlocksTotal or 0)))
	table.insert(lines, cleared and "Result: 100% cleared - bonus paid!" or "Result: timer ran out.")
	resultsBreakdown.Text = table.concat(lines, "\n")
	resultsBreakdown.Size = UDim2.new(1, -8, 0, 26 * #lines + 14)

	resultsOverlay.Visible = true
	playSound(cleared and SOUND_UPGRADE or SOUND_BREAK, 0.45, cleared and 1.05 or 0.65)
end)

ResultsCloseEvent.OnClientEvent:Connect(function()
	resultsVisible = false
	resultsOverlay.Visible = false
end)

resultsButton.Activated:Connect(function()
	resultsVisible = false
	resultsOverlay.Visible = false
	ReturnToLobbyEvent:FireServer()
end)

-- ===========================================================================
-- v13.3: Lobby-only Mountains side menu
-- The floating billboards above the Mountain Stones are gone for good; this
-- tab on the left edge (or the M key) opens a side panel with every mountain,
-- its state (LOCKED / UNLOCKED / SELECTED) and a Select button.
-- Built inside its own function so its local variables do not count against
-- Luau's 200-register limit for the main script chunk.
-- ===========================================================================

function buildMountainsMenu()
	local tab = new("TextButton", {
		Name = "MountainsTab",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, -20),
		Size = UDim2.new(0, 150, 0, 44),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextScaled = true,
		TextColor3 = COLORS.cyan,
		Text = "MOUNTAINS  [M]",
		Visible = false,
		ZIndex = 30,
	}, hud)
	addCorner(tab, 12)
	addStroke(tab, COLORS.cyan, 1.5, 0.35)
	addPressFeedback(tab)
	addTextConstraint(tab, 12, 9)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 6),
	}, tab)

	local panel = new("Frame", {
		Name = "MountainsPanel",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.new(0, 336, 0, 480),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 32,
	}, hud)
	addCorner(panel, 18)
	addStroke(panel, COLORS.cyan, 1.6, 0.35)
	addPanelGradient(panel, 18)

	local panelTitle = new("TextLabel", {
		Name = "MountainsTitle",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 18, 0, 14),
		Size = UDim2.new(1, -70, 0, 28),
		Font = Enum.Font.GothamBlack,
		TextSize = 22,
		TextScaled = true,
		TextColor3 = COLORS.cyan,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "MOUNTAINS",
		ZIndex = 34,
	}, panel)
	addTextConstraint(panelTitle, 22, 15)

	local panelClose = new("TextButton", {
		Name = "MountainsCloseButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.new(0, 32, 0, 32),
		BackgroundColor3 = COLORS.row,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 15,
		TextColor3 = COLORS.white,
		Text = "X",
		ZIndex = 34,
	}, panel)
	addCorner(panelClose, 16)
	addPressFeedback(panelClose)

	local panelSubtitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 18, 0, 44),
		Size = UDim2.new(1, -36, 0, 30),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "Choose what your server digs next. Unlock the next peak by reaching the current summit and breaking its Mountain Heart.",
		ZIndex = 34,
	}, panel)

	local body = new("ScrollingFrame", {
		Name = "MountainsBody",
		Position = UDim2.new(0, 14, 0, 82),
		Size = UDim2.new(1, -28, 1, -96),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = COLORS.cyan,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 34,
	}, panel)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, body)

	local mountainRows = {}
	for orderIndex, key in ipairs(Shared.MountainOrder) do
		local def = Shared.Mountains[key]
		local row = new("Frame", {
			Name = "MountainRow" .. key,
			Size = UDim2.new(1, -6, 0, 88),
			BackgroundColor3 = COLORS.row,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			LayoutOrder = orderIndex,
			ZIndex = 35,
		}, body)
		addCorner(row, 12)
		local accent = new("Frame", {
			Name = "Accent",
			Position = UDim2.new(0, 0, 0, 0),
			Size = UDim2.new(0, 5, 1, 0),
			BackgroundColor3 = def.Accent,
			BorderSizePixel = 0,
			ZIndex = 36,
		}, row)
		local rowStroke = addStroke(row, def.Accent, 1.4, 0.7)
		local nameLabel = new("TextLabel", {
			Name = "Name",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 5),
			Size = UDim2.new(1, -120, 0, 18),
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextScaled = true,
			TextColor3 = COLORS.white,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = def.Name,
			ZIndex = 36,
		}, row)
		addTextConstraint(nameLabel, 15, 11)
		local badgeLabel = new("TextLabel", {
			Name = "Badge",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 7),
			Size = UDim2.new(0, 100, 0, 14),
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextColor3 = COLORS.muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "",
			ZIndex = 36,
		}, row)
		local infoLabel = new("TextLabel", {
			Name = "Info",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 23),
			Size = UDim2.new(1, -24, 0, 28),
			Font = Enum.Font.Gotham,
			TextSize = 10,
			TextColor3 = COLORS.muted,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = def.Tagline or "",
			ZIndex = 36,
		}, row)
		local button = new("TextButton", {
			Name = "Action",
			Position = UDim2.new(0, 14, 0, 54),
			Size = UDim2.new(1, -26, 0, 28),
			BackgroundColor3 = COLORS.gold,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Font = Enum.Font.GothamBlack,
			TextSize = 12,
			TextScaled = true,
			TextColor3 = COLORS.ink,
			Text = "SELECT",
			ZIndex = 36,
		}, row)
		addCorner(button, 8)
		addTextConstraint(button, 12, 9)

		local rowRef = {
			key = key,
			def = def,
			row = row,
			accent = accent,
			stroke = rowStroke,
			nameLabel = nameLabel,
			badgeLabel = badgeLabel,
			infoLabel = infoLabel,
			button = button,
			mode = "none",
		}
		button.Activated:Connect(function()
			if rowRef.mode == "select" then
				MountainActionEvent:FireServer("select", key)
			end
		end)
		mountainRows[key] = rowRef
	end

	mountainMenuUI = {
		tab = tab,
		panel = panel,
		body = body,
		rows = mountainRows,
		cacheKey = "",
	}

	-- The client only has its own attributes, so unlocking is checked with the
	-- same rule as Shared.isMountainUnlocked: previous peak summitted + Heart broken.
	local function unlockedOnClient(key)
		local def = Shared.Mountains[key]
		if not def then
			return false
		end
		if not def.UnlockAfter then
			return true
		end
		local prev = def.UnlockAfter
		return player:GetAttribute("Mountain_" .. prev .. "_Summit") == true
			and player:GetAttribute("Mountain_" .. prev .. "_Heart") == true
	end

	function refreshMountainsPanel(force)
		local selected = ReplicatedStorage:GetAttribute("SelectedMountain") or "Verdant"
		local parts = { tostring(selected) }
		for _, key in ipairs(Shared.MountainOrder) do
			parts[#parts + 1] = key .. ":" .. tostring(unlockedOnClient(key))
		end
		local cache = table.concat(parts, "|")
		if not force and cache == mountainMenuUI.cacheKey then
			return
		end
		mountainMenuUI.cacheKey = cache

		for _, key in ipairs(Shared.MountainOrder) do
			local rowRef = mountainMenuUI.rows[key]
			local def = rowRef.def
			local unlocked = unlockedOnClient(key)
			local isSelected = key == selected
			if isSelected then
				rowRef.badgeLabel.Text = "SELECTED"
				rowRef.badgeLabel.TextColor3 = COLORS.green
				rowRef.stroke.Color = COLORS.green
				rowRef.stroke.Transparency = 0.15
				rowRef.row.BackgroundTransparency = 0.15
				rowRef.infoLabel.Text = def.Tagline or ""
				rowRef.infoLabel.TextColor3 = COLORS.text
				rowRef.button.Text = "SELECTED - PICK A DIFFICULTY PAD TO DIG"
				rowRef.button.BackgroundColor3 = COLORS.row
				rowRef.button.TextColor3 = COLORS.green
				rowRef.mode = "none"
			elseif unlocked then
				rowRef.badgeLabel.Text = "UNLOCKED"
				rowRef.badgeLabel.TextColor3 = COLORS.gold
				rowRef.stroke.Color = def.Accent
				rowRef.stroke.Transparency = 0.7
				rowRef.row.BackgroundTransparency = 0.35
				rowRef.infoLabel.Text = string.format(
					"%s  Summit +%s  |  Heart %s Coins",
					def.Tagline or "",
					formatNumber(def.SummitReward or 0),
					formatNumber(def.HeartValue or 0)
				)
				rowRef.infoLabel.TextColor3 = COLORS.muted
				rowRef.button.Text = "SELECT " .. string.upper(def.Name)
				rowRef.button.BackgroundColor3 = COLORS.gold
				rowRef.button.TextColor3 = COLORS.ink
				rowRef.mode = "select"
			else
				rowRef.badgeLabel.Text = "LOCKED"
				rowRef.badgeLabel.TextColor3 = COLORS.muted
				rowRef.stroke.Color = COLORS.row
				rowRef.stroke.Transparency = 0.4
				rowRef.row.BackgroundTransparency = 0.5
				rowRef.infoLabel.Text = "Locked - " .. (def.UnlockText or "Break the previous Mountain Heart.")
				rowRef.infoLabel.TextColor3 = COLORS.muted
				rowRef.button.Text = "LOCKED - " .. (def.LockText or "Clear the earlier mountain first")
				rowRef.button.BackgroundColor3 = COLORS.row
				rowRef.button.TextColor3 = COLORS.muted
				rowRef.mode = "none"
			end
		end
	end

	function closeMountainsPanel()
		panel.Visible = false
		-- The per-frame loop shows the tab again whenever the lobby is open and
		-- no other overlay is covering it.
	end

	function openMountainsPanel()
		local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
		if phase ~= "Lobby" then
			showToast("The Mountains menu is only available in the lobby.", "info")
			return
		end
		modalOverlay.Visible = false
		caseOverlay.Visible = false
		pickMenuOverlay.Visible = false
		passOverlay.Visible = false
		skillsOverlay.Visible = false
		closeVehicleMenu()
		tab.Visible = false
		panel.Visible = true
		mountainMenuUI.cacheKey = ""
		refreshMountainsPanel(true)
		playSound(SOUND_HIT, 0.16, 1.2)
	end

	function toggleMountainsPanel()
		local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
		if phase ~= "Lobby" then
			return
		end
		if panel.Visible then
			closeMountainsPanel()
		else
			openMountainsPanel()
		end
	end

	tab.Activated:Connect(toggleMountainsPanel)
	panelClose.Activated:Connect(closeMountainsPanel)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			toggleMountainsPanel()
		end
	end)
end

buildMountainsMenu()

-- ===========================================================================
-- v13.3: Vehicle shop menu
-- Pressing E at the Excavator, Giant Drill or Mole Tank sends OpenVehicleMenu.
-- The card shows the vehicle's name, price and description, with a Buy button
-- for lobby Cash; once owned the button becomes DRIVE and hops you into the cab.
-- Built inside its own function for the same 200-register reason as above.
-- ===========================================================================

function buildVehicleMenu()
	local overlay = new("Frame", {
		Name = "VehicleOverlay",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 42,
	}, hud)

	local card = new("Frame", {
		Name = "VehicleCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 540, 0, 440),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		ZIndex = 43,
	}, overlay)
	addCorner(card, 22)
	local cardStroke = addStroke(card, COLORS.gold, 1.8, 0.3)
	addPanelGradient(card, 22)

	local badge = new("TextLabel", {
		Name = "VehicleBadge",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 18),
		Size = UDim2.new(1, -110, 0, 14),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "CAMP VEHICLE",
		ZIndex = 44,
	}, card)

	local title = new("TextLabel", {
		Name = "VehicleTitle",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 32),
		Size = UDim2.new(1, -110, 0, 38),
		Font = Enum.Font.GothamBlack,
		TextSize = 30,
		TextScaled = true,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Excavator",
		ZIndex = 44,
	}, card)
	addTextConstraint(title, 30, 18)

	local closeButton = new("TextButton", {
		Name = "VehicleCloseButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.new(0, 34, 0, 34),
		BackgroundColor3 = COLORS.row,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		TextColor3 = COLORS.white,
		Text = "X",
		ZIndex = 44,
	}, card)
	addCorner(closeButton, 17)
	addPressFeedback(closeButton)

	local desc = new("TextLabel", {
		Name = "VehicleDescription",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 84),
		Size = UDim2.new(1, -48, 0, 112),
		Font = Enum.Font.Gotham,
		TextSize = 15,
		TextColor3 = COLORS.text,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		ZIndex = 44,
	}, card)

	local priceLabel = new("TextLabel", {
		Name = "VehiclePrice",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 204),
		Size = UDim2.new(1, -48, 0, 30),
		Font = Enum.Font.GothamBlack,
		TextSize = 24,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "$0 CASH",
		ZIndex = 44,
	}, card)

	local status = new("TextLabel", {
		Name = "VehicleStatus",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 240),
		Size = UDim2.new(1, -48, 0, 70),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = COLORS.muted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		ZIndex = 44,
	}, card)

	local actionButton = new("TextButton", {
		Name = "VehicleAction",
		Position = UDim2.new(0, 24, 1, -74),
		Size = UDim2.new(1, -48, 0, 46),
		BackgroundColor3 = COLORS.gold,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 17,
		TextScaled = true,
		TextColor3 = COLORS.ink,
		Text = "BUY",
		ZIndex = 44,
	}, card)
	addCorner(actionButton, 12)
	addPressFeedback(actionButton, 1.03)
	addTextConstraint(actionButton, 17, 11)

	local footer = new("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -14),
		Size = UDim2.new(1, -48, 0, 14),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "Bought with lobby Cash - saved to your profile forever.",
		ZIndex = 44,
	}, card)

	vehicleMenuUI = {
		overlay = overlay,
		card = card,
		stroke = cardStroke,
		badge = badge,
		title = title,
		desc = desc,
		price = priceLabel,
		status = status,
		actionButton = actionButton,
		key = nil,
		cacheKey = "",
	}

	function refreshVehicleMenu(force)
		local key = vehicleMenuUI.key
		local def = key and Shared.Vehicles[key] or nil
		if not def then
			return
		end
		local cash = getWallet()
		local owned = player:GetAttribute("OwnsVehicle_" .. key) == true
		local cache = table.concat({ key, tostring(cash), tostring(owned) }, "|")
		if not force and cache == vehicleMenuUI.cacheKey then
			return
		end
		vehicleMenuUI.cacheKey = cache

		local accent = def.Accent or COLORS.gold
		vehicleMenuUI.title.Text = def.Name
		vehicleMenuUI.title.TextColor3 = accent
		vehicleMenuUI.stroke.Color = accent
		vehicleMenuUI.desc.Text = def.Description or ""
		if owned then
			vehicleMenuUI.badge.Text = "CAMP VEHICLE  -  OWNED"
			vehicleMenuUI.badge.TextColor3 = COLORS.green
			vehicleMenuUI.price.Text = "OWNED"
			vehicleMenuUI.price.TextColor3 = COLORS.green
			vehicleMenuUI.status.Text =
				"Press DRIVE to hop into the cab. E at the cab (or the EXIT button on screen) hops back out."
			vehicleMenuUI.actionButton.Text = "DRIVE"
			vehicleMenuUI.actionButton.BackgroundColor3 = COLORS.green
			vehicleMenuUI.actionButton.TextColor3 = COLORS.ink
		else
			local price = def.Price or 0
			local canAfford = cash >= price
			vehicleMenuUI.badge.Text = "CAMP VEHICLE  -  FOR SALE"
			vehicleMenuUI.badge.TextColor3 = COLORS.gold
			vehicleMenuUI.price.Text = "$" .. formatNumber(price) .. " CASH"
			vehicleMenuUI.price.TextColor3 = canAfford and COLORS.gold or COLORS.red
			if canAfford then
				vehicleMenuUI.status.Text = string.format(
					"You have $%s Cash. Buy it once and it stays in your bays forever.",
					formatNumber(cash)
				)
			else
				vehicleMenuUI.status.Text = string.format(
					"You have $%s Cash - bank $%s more Coins from runs to afford it.",
					formatNumber(cash),
					formatNumber(price - cash)
				)
			end
			vehicleMenuUI.actionButton.Text = "BUY - $" .. formatNumber(price) .. " CASH"
			vehicleMenuUI.actionButton.BackgroundColor3 = canAfford and COLORS.gold or COLORS.row
			vehicleMenuUI.actionButton.TextColor3 = canAfford and COLORS.ink or COLORS.muted
		end
	end

	function closeVehicleMenu()
		overlay.Visible = false
		vehicleMenuUI.key = nil
		vehicleMenuUI.cacheKey = ""
	end

	function openVehicleMenu(key)
		local def = type(key) == "string" and Shared.Vehicles[key] or nil
		if not def then
			return
		end
		vehicleMenuUI.key = key
		vehicleMenuUI.cacheKey = ""
		modalOverlay.Visible = false
		caseOverlay.Visible = false
		pickMenuOverlay.Visible = false
		passOverlay.Visible = false
		skillsOverlay.Visible = false
		closeMountainsPanel()
		overlay.Visible = true
		refreshVehicleMenu(true)
		playSound(SOUND_HIT, 0.16, 1.2)
	end

	closeButton.Activated:Connect(closeVehicleMenu)
	actionButton.Activated:Connect(function()
		local key = vehicleMenuUI.key
		local def = key and Shared.Vehicles[key] or nil
		if not def then
			return
		end
		if player:GetAttribute("OwnsVehicle_" .. key) == true then
			VehicleActionEvent:FireServer("drive", key)
			closeVehicleMenu()
		else
			local cash = getWallet()
			local price = def.Price or 0
			if cash >= price then
				-- The server re-sends OpenVehicleMenu after the purchase so the
				-- card flips to OWNED + DRIVE straight away.
				VehicleActionEvent:FireServer("buy", key)
			else
				showToast(
					string.format(
						"Need $%s Cash for the %s (you have $%s Cash).",
						formatNumber(price),
						def.Name,
						formatNumber(cash)
					),
					"warn"
				)
			end
		end
	end)

	OpenVehicleMenuEvent.OnClientEvent:Connect(function(key)
		if type(key) == "string" then
			openVehicleMenu(key)
		else
			closeVehicleMenu()
		end
	end)
end

buildVehicleMenu()

-- ===========================================================================
-- v13.4: "How to play" card openers
-- The top-right button, the "How to play" kiosk in the lobby (E when near it)
-- and the E shortcut in the open lobby all end up in openHelpCard().
-- ===========================================================================

function openHelpCard()
	modalOverlay.Visible = true
	passOverlay.Visible = false
	skillsOverlay.Visible = false
	closeVehicleMenu()
	closeMountainsPanel()
end

function toggleHelpCard()
	if modalOverlay.Visible then
		modalOverlay.Visible = false
	else
		openHelpCard()
	end
end

function bindHelpShortcuts()
	local promptService = game:GetService("ProximityPromptService")
	local activePrompts = 0
	promptService.PromptShown:Connect(function()
		activePrompts += 1
	end)
	promptService.PromptHidden:Connect(function()
		activePrompts = math.max(0, activePrompts - 1)
	end)

	-- E at the "How to play" kiosk: the server fires this when its prompt triggers.
	OpenHelpEvent.OnClientEvent:Connect(function()
		openHelpCard()
	end)

	-- E in the lobby with no prompt in reach opens the guide too. When a prompt is
	-- showing (difficulty pad, kiosk, workshop...), E belongs to that prompt.
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or input.KeyCode ~= Enum.KeyCode.E then
			return
		end
		if activePrompts > 0 or modalOverlay.Visible then
			return
		end
		local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
		if phase ~= "Lobby" then
			return
		end
		if caseOverlay.Visible or pickMenuOverlay.Visible or passOverlay.Visible or skillsOverlay.Visible then
			return
		end
		if vehicleMenuUI and vehicleMenuUI.overlay.Visible then
			return
		end
		if mountainMenuUI and mountainMenuUI.panel.Visible then
			return
		end
		openHelpCard()
	end)
end

bindHelpShortcuts()

-- First-time help card.
modalOverlay.Visible = true

-- ===========================================================================
-- v15 QoL helpers: altitude + waypoint, headlamp, Return to camp button
-- (Global functions so the main chunk keeps its locals for the 200-local cap.)
-- ===========================================================================

-- Altitude / summit readout + waypoint arrow: points at the summit, or at the
-- Smelter when the backpack is full. "Layer X / Y · Zm to summit" sits on the
-- bottom row of the top-right mountain panel.
function M15.updateAltitudeHud(character, running, alive, bagFull)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not running or not alive or not root then
		if altitudeShown then
			altitudeShown = false
			altitudeLabel.Visible = false
			altitudeArrow.Visible = false
		end
		return
	end
	if not altitudeShown then
		altitudeShown = true
		altitudeLabel.Visible = true
		altitudeArrow.Visible = true
	end
	local mKey = ReplicatedStorage:GetAttribute("ActiveMountain") or "Verdant"
	local mdef = Shared.Mountains[mKey] or Shared.Mountains.Verdant
	local peak = mdef.PeakHeight or Config.PeakHeight
	local B = Config.BlockSize
	local pos = root.Position
	local layer = math.clamp(math.floor(pos.Y / B + 0.5), 0, peak)
	local targetPos, targetName
	if bagFull then
		targetPos = Shared.Locations.Smelter + Vector3.new(0, 5, 0)
		targetName = "Smelter"
	else
		targetPos = Vector3.new(Config.CenterX, peak * B + 3, mdef.CenterZ or Config.CenterZ)
		targetName = "summit"
	end
	-- 20 studs = 5.6 m, so 1 stud = 0.28 m; rounded to whole metres.
	local metres = math.max(0, math.floor((pos - targetPos).Magnitude * 0.28 + 0.5))
	local label = string.format("Layer %d / %d  ·  %dm to %s", layer, peak, metres, targetName)
	if label ~= altitudeTextKey then
		altitudeTextKey = label
		altitudeLabel.Text = label
		local color = bagFull and COLORS.amber or COLORS.cyan
		altitudeLabel.TextColor3 = color
		altitudeArrowShaft.BackgroundColor3 = color
		altitudeArrowHead.BackgroundColor3 = color
	end
	-- Waypoint arrow: rotated to point from the screen centre toward the target.
	local camera = layoutCamera
	if camera then
		local vp = camera.ViewportSize
		local v = camera:WorldToViewportPoint(targetPos)
		local dx, dy
		if v.Z <= 0 then
			dx, dy = 0, 1 -- target behind the camera: arrow points down ("turn around")
		else
			dx, dy = v.X - vp.X * 0.5, v.Y - vp.Y * 0.5
			if math.abs(dx) < 10 and math.abs(dy) < 10 then
				dx, dy = 0, -1 -- staring straight at it
			end
		end
		altitudeArrow.Rotation = math.deg(math.atan2(dx, -dy))
	end
end

-- Headlamp: a single soft PointLight on the character while live mountain
-- blocks still sit above your head in this column (inside a tunnel or under
-- an overhang). Off in the open, in the lobby, or while driving a rig.
function M15.updateHeadlamp(character, running, alive, driving)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local light = headlamp.light
	if not running or not alive or driving or not root or not mOreBuf then
		if light and light.Enabled then
			light.Enabled = false
		end
		return
	end
	if light == nil or light.Parent ~= root then
		if light then
			light:Destroy()
		end
		light = Instance.new("PointLight")
		light.Name = "MinerHeadlamp"
		light.Color = Color3.fromRGB(255, 240, 214)
		light.Range = 24
		light.Brightness = 1.9
		light.Shadows = false
		light.Enabled = false
		light.Parent = root
		headlamp.light = light
	end
	local ix = math.floor((root.Position.X - mCX) / mB + 0.5)
	local iz = math.floor((root.Position.Z - mCZ) / mB + 0.5)
	local under = false
	if ix >= -mR and ix <= mR and iz >= -mR and iz <= mR then
		local k0 = math.max(0, math.floor((root.Position.Y + 5.2) / mB))
		for k = k0, mPeak - 1 do
			if M15.mOreAt(ix, iz, k) then
				under = true
				break
			end
		end
	end
	if light.Enabled ~= under then
		light.Enabled = under
	end
end

-- "Return to camp" / unstuck button: visible during runs, counts down the
-- 25-second cooldown mirrored from the server.
function M15.updateReturnCampButton(running)
	if returnCampButton.Visible ~= running then
		returnCampButton.Visible = running
	end
	if not running then
		return
	end
	local left = math.ceil(returnState.readyAt - os.clock())
	local label = left > 0 and string.format("CAMP IN %ds", left) or "RETURN TO CAMP"
	if returnCampButton.Text ~= label then
		returnCampButton.Text = label
	end
	returnCampButton.BackgroundColor3 = left > 0 and COLORS.muted or COLORS.cyan
end

-- ===========================================================================
-- Main per-frame loop
-- ===========================================================================

local mineCooldown = 0
local lastDrillSent = false -- last Giant Drill trigger state relayed to the server
local lastDrillSentAt = 0

RunService.RenderStepped:Connect(function(deltaTime)
	bindLayoutCamera()
	-- v13.2: the BUILDING label stays until the server finishes building the
	-- world (WorldBuilding flag) and the world folder exists.
	local pct = ReplicatedStorage:GetAttribute("BuildProgress")
	local serverBuilding = ReplicatedStorage:GetAttribute("WorldBuilding")
	if type(serverBuilding) ~= "boolean" then
		serverBuilding = true
	end
	local worldMissing = workspace:FindFirstChild("MineAMountainWorld") == nil
	local showBuilding = serverBuilding or worldMissing
	if buildingLabel.Visible ~= showBuilding then
		buildingLabel.Visible = showBuilding
	end
	if buildingLabel.Visible then
		local stage
		if type(pct) == "number" and pct >= 0 then
			stage = "BUILDING THE MOUNTAIN... " .. tostring(math.floor(pct)) .. "%"
		elseif pct == -1 then
			stage = "GETTING READY..."
		elseif pct == -2 then
			stage = "BUILDING THE VALLEY..."
		elseif pct == -3 then
			stage = "BUILDING THE CAMP..."
		elseif pct == -4 then
			stage = "BUILDING THE LOBBY AND VEHICLES..."
		else
			stage = "BUILDING THE MOUNTAIN..."
		end
		if stage ~= buildingStage then
			buildingStage = stage
			buildingLabel.Text = stage
		end
	end
	refreshTopHud()
	refreshPassMini(false)
	refreshTimerPill()
	refreshEventPill()
	if caseOverlay.Visible then
		refreshCaseUI()
	end
	if pickMenuOverlay.Visible then
		refreshPickaxeMenu()
	end
	if passOverlay.Visible then
		refreshPassUI(false)
	end
	if skillsOverlay.Visible then
		refreshSkillsUI(false)
	end
	if vehicleMenuUI and vehicleMenuUI.overlay.Visible then
		refreshVehicleMenu(false)
	end
	if mountainMenuUI and mountainMenuUI.panel.Visible then
		refreshMountainsPanel(false)
	end

	mineCooldown = math.max(0, mineCooldown - deltaTime)

	local phase = ReplicatedStorage:GetAttribute("Phase") or "Lobby"
	local running = phase == "Running"
	if pickMenuOverlay.Visible and not running and phase ~= "Lobby" and phase ~= "Results" then
		pickMenuOverlay.Visible = false
	end
	if skillsOverlay.Visible and phase ~= "Lobby" and phase ~= "Results" then
		skillsOverlay.Visible = false
	end
	-- v13.3: the Mountains side menu lives in the lobby only; the vehicle menu
	-- belongs to a run. Both close themselves as soon as their phase ends.
	if vehicleMenuUI and vehicleMenuUI.overlay.Visible and phase ~= "Running" and phase ~= "Starting" then
		closeVehicleMenu()
	end
	if mountainMenuUI then
		if phase ~= "Lobby" and mountainMenuUI.panel.Visible then
			closeMountainsPanel()
		end
		local covered = modalOverlay.Visible
			or caseOverlay.Visible
			or pickMenuOverlay.Visible
			or passOverlay.Visible
			or skillsOverlay.Visible
			or (vehicleMenuUI ~= nil and vehicleMenuUI.overlay.Visible)
		mountainMenuUI.tab.Visible = phase == "Lobby" and not mountainMenuUI.panel.Visible and not covered
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local alive = character ~= nil and humanoid ~= nil and humanoid.Health > 0
	local tool = getEquippedTool(character)
	local hasTool = alive and tool ~= nil
	local bagFull = hudCache.capacity > 0 and hudCache.ore >= hudCache.capacity
	-- The server flips these attributes while we sit in a rig's drive seat.
	local drivingExcavator = player:GetAttribute("DrivingExcavator") == true
	local drivingDrill = player:GetAttribute("DrivingDrill") == true
	local drivingMoleTank = player:GetAttribute("DrivingMoleTank") == true
	local driving = drivingExcavator or drivingDrill or drivingMoleTank
	local rigText = drivingExcavator and "EXIT EXCAVATOR"
		or (drivingDrill and "EXIT DRILL")
		or (drivingMoleTank and "EXIT MOLE TANK")
		or ""
	if rigText ~= "" and exitRigButton.Text ~= rigText then
		exitRigButton.Text = rigText
	end
	exitRigButton.Visible = driving

	local held = mouseHeld or touchHeld or gamepadHeld
	local useCenterAim = touchHeld or gamepadHeld or preferTouch

	-- Giant Drill trigger relay: the drill only bores while the mining input is
	-- held. The server re-checks freshness, so we re-send every half second.
	if drivingDrill and alive then
		local wantDrill = held
		if wantDrill ~= lastDrillSent or (wantDrill and os.clock() - lastDrillSentAt > 0.5) then
			lastDrillSent = wantDrill
			lastDrillSentAt = os.clock()
			DrillRigActionEvent:FireServer("drill", wantDrill)
		end
	elseif lastDrillSent ~= false then
		lastDrillSent = false
		lastDrillSentAt = os.clock()
		DrillRigActionEvent:FireServer("drill", false)
	end

	local station = nil
	if running and alive and character and character:FindFirstChild("HumanoidRootPart") then
		station = describeStation(character)
	end
	updateStationPanel(station)

	-- v15: terrain raycast targeting runs at ~25 Hz instead of every frame.
	-- Between probes the last cell is reused and its HP is re-read from the
	-- data grid, so the target panel still updates the instant a block breaks.
	local canTarget = running and alive and hasTool and not bagFull and not driving
	if canTarget then
		local now = os.clock()
		if now >= targetState.nextAt then
			targetState.nextAt = now + 0.04
			local found = findTarget(character, useCenterAim)
			if found then
				targetState.ix, targetState.iz, targetState.k = found.ix, found.iz, found.k
				targetState.center, targetState.hitPos = found.center, found.hitPos
			else
				targetState.ix, targetState.iz, targetState.k = nil, nil, nil
				targetState.center, targetState.hitPos = nil, nil
			end
		end
	elseif targetState.ix then
		targetState.ix, targetState.iz, targetState.k = nil, nil, nil
		targetState.center, targetState.hitPos = nil, nil
	end
	local hasTarget = updateTargetPanel(targetState, tool)
	if hasTarget then
		local beat = math.sin(os.clock() * 7)
		targetMarker.outline.Transparency = 0.08 + 0.12 * beat
		targetMarker.box.Transparency = 0.62 + 0.08 * beat
	end
	M15.updateAltitudeHud(character, running, alive, bagFull)
	M15.updateHeadlamp(character, running, alive, driving)
	M15.updateReturnCampButton(running)

	-- Bottom-centre messaging: target info wins, then camp station info, then hint.
	local hintText = nil
	if hasTarget then
		hintPill.Visible = false
	elseif station then
		hintPill.Visible = false
	elseif phase == "Results" then
		hintPill.Visible = false
	else
		hintPill.Visible = true
		if phase == "Lobby" then
			hintText = lobbyHintText
		elseif phase == "Starting" then
			hintText = "Get ready - the run starts in a moment!"
		elseif drivingDrill then
			hintText = drillHintText
		elseif drivingExcavator then
			hintText = driveHintText
		elseif bagFull and alive and hasTool then
			hintText = fullHintText
		else
			hintText = (alive and not hasTool) and equipHintText or defaultHintText
		end
	end
	if hintText then
		updateHintPill(hintText)
	end

	-- Hold-to-mine: fire at the equipped tool's swing rate; the server validates everything.
	-- (While driving the Excavator the bucket digs on its own, so hand mining pauses.)
	if running and held and hasTarget and hasTool and alive and not driving and mineCooldown <= 0 then
		local cooldown = tonumber(tool:GetAttribute("SwingCooldown"))
		if not cooldown then
			local tierIndex = player:GetAttribute("PickTier") or 1
			local gradeIndex = player:GetAttribute("PickGrade") or 1
			local _
			_, cooldown = Shared.pickaxeStats(tierIndex, gradeIndex)
		end
		MineEvent:FireServer(targetState.ix, targetState.iz, targetState.k, targetState.hitPos)
		mineCooldown = cooldown
	end
end)

-- v13.2: confirms in the Output window that the HUD built without errors.
print("[Mine a Mountain] HUD ready")
