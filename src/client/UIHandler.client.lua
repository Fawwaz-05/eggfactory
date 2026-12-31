-- UIHandler.client.lua
-- V10 SIMULATOR EDITION: Complete Main Menu (Image 1) + In-Game Gameplay HUD (Image 2)
--  * Live 3D Factory Camera Showcase behind Main Menu + smooth camera swoop on PLAY!
--  * Glossy sky-blue simulator panels, custom vector icons, emerald-green CTAs & golden bezels
--  * Full server-authoritative wiring to all existing & V10 systems (Coins, Gems, Golden Eggs,
--    Level/XP, Chickens & 8 Habitats, Mutant Pets & Eggpedia, Upgrades, Factory & Employees,
--    Lucky Spin Wheel, Timed Playtime Chests, 7-Day Login Calendar, Promo Codes, Inventory,
--    Trading, VIP Passes & Rebirth Lab, Settings, Overdrive Speed-Up & Quick-Sell)
--  * Responsive 1280x720 virtual UIScale + UserInputService.PreferredInput adaptation

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local UIFolder = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("UI")
local UITheme = require(UIFolder:WaitForChild("UITheme"))
local UIIcons = require(UIFolder:WaitForChild("UIIcons"))
local UIComponents = require(UIFolder:WaitForChild("UIComponents"))
local ModalViews = require(UIFolder:WaitForChild("ModalViews"))

local C = UITheme.Colors
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local RE_DataUpdate = remotes:WaitForChild("RE_DataUpdate")
local RE_Notify = remotes:WaitForChild("RE_Notify")
local RE_Popup = remotes:WaitForChild("RE_Popup")

-- ===== Safe Remote Invocation Lookup =====

local function invokeRemote(remoteName, ...)
	local rf = remotes:FindFirstChild(remoteName)
	if not rf then
		warn("[UIHandler] Missing remote:", remoteName)
		return false, "Missing remote"
	end
	local args = { ... }
	local ok, r1, r2 = pcall(function()
		return rf:InvokeServer(table.unpack(args))
	end)
	if not ok then
		warn("[UIHandler] Invoke error:", remoteName, r1)
		return false, tostring(r1)
	end
	return r1, r2
end

-- ===== Client UI State =====

local snap = nil
local inMainMenu = true
local transitioningCamera = false
local activeModal = nil -- "Shop"|"Pets"|"Chickens"|"Upgrades"|"Daily"|"SpinWheel"|"Quests"|"Codes"|"Inventory"|"Factory"|"Trade"|"Passes"|"Settings"
local lastModalSig = ""
local lbCache = { money = {}, rebirths = {} }
local lbFetchedAt = 0
local localClockAnchor = os.clock()

local viewState = {
	shopTab = "Gems",
	zoneTab = "Coop",
	petsTab = "Mutants",
	factoryTab = "Machines",
	dailyTab = "Calendar",
	questTab = "Quests",
	tradeTab = "Market",
	passesTab = "Passes",
	buyQty = 1,
	codeDraft = "",
	lastWheelResult = nil,
}

-- ===== Build Root ScreenGui with Proportional Responsive UIScale =====

local oldGui = playerGui:FindFirstChild("EggsFactoryHUD")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "EggsFactoryHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 10
gui.Parent = playerGui

local rootScale = Instance.new("UIScale")
rootScale.Name = "ResponsiveScale"
rootScale.Scale = 1
rootScale.Parent = gui

-- Virtual 1280x720 canvas centered inside safe area so every resolution keeps crisp proportions!
local canvas = Instance.new("Frame")
canvas.Name = "VirtualCanvas"
canvas.AnchorPoint = Vector2.new(0.5, 0.5)
canvas.Position = UDim2.new(0.5, 0, 0.5, 0)
canvas.Size = UDim2.new(0, 1280, 0, 720)
canvas.BackgroundTransparency = 1
canvas.Parent = gui

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then return end
	-- Leave room for Roblox topbar inset (~44px)
	local availY = math.max(240, vp.Y - 44)
	local s = math.min(vp.X / 1280, availY / 720)
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		s = math.clamp(s * 1.02, 0.44, 1.08)
	else
		s = math.clamp(s, 0.48, 1.15)
	end
	rootScale.Scale = s
	-- Stretch canvas width on ultrawide / tall screens so edge rails pin cleanly to screen edges!
	local virtualW = math.clamp(math.floor(vp.X / s + 0.5), 1180, 1620)
	local virtualH = math.clamp(math.floor(availY / s + 0.5), 680, 860)
	canvas.Size = UDim2.new(0, virtualW, 0, virtualH)
end

local function bindCameraResize()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		updateResponsiveScale()
	end
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraResize)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateResponsiveScale)
bindCameraResize()

-- ===== Forward Declarations =====

local openModal
local closeModal
local enterGameplay
local openMainMenu
local refreshAllUI

-- ===== 1. SHARED TOP BAR (Profile + XP on Left, 3 Currencies on Right) =====

local topLayer = Instance.new("Frame")
topLayer.Name = "SharedTopBar"
topLayer.Size = UDim2.new(1, 0, 0, 80)
topLayer.BackgroundTransparency = 1
topLayer.ZIndex = 20
topLayer.Parent = canvas

local profileWidget = UIComponents.CreateProfileCard(topLayer, function()
	openModal("Passes")
end)

local currencyWidget = UIComponents.CreateCurrencyCluster(
	topLayer,
	FormatNumber.fmt,
	function()
		viewState.shopTab = "Gems"
		openModal("Shop")
	end,
	function()
		viewState.shopTab = "Gems"
		openModal("Shop")
	end,
	function()
		viewState.passesTab = "Lab"
		openModal("Passes")
	end
)

-- ===== 2. MAIN MENU LAYER (IMAGE 1 DESIGN) =====

local menuLayer = Instance.new("Frame")
menuLayer.Name = "MainMenuLayer"
menuLayer.Size = UDim2.new(1, 0, 1, 0)
menuLayer.BackgroundTransparency = 1
menuLayer.Visible = true
menuLayer.ZIndex = 10
menuLayer.Parent = canvas

-- Subtle warm sky vignette frame so Main Menu buttons pop clearly over the live 3D factory!
local menuTint = Instance.new("Frame")
menuTint.Size = UDim2.new(1, 0, 1, 0)
menuTint.BackgroundColor3 = Color3.fromRGB(16, 38, 68)
menuTint.BackgroundTransparency = 0.84
menuTint.BorderSizePixel = 0
menuTint.Active = false
menuTint.Parent = menuLayer

-- Top-Center Stacked 3D Logo Emblem ("EGG FACTORY TYCOON")
local heroLogo = UIIcons.CreateLogoEmblem(menuLayer, false)
heroLogo.AnchorPoint = Vector2.new(0.5, 0)
heroLogo.Position = UDim2.new(0.5, 0, 0, 44)
TweenService:Create(heroLogo, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
	Position = UDim2.new(0.5, 0, 0, 52),
}):Play()

-- Left Vertical Sidebar (4 Buttons: SHOP, PETS, CHICKENS, UPGRADES)
local menuLeftRail = Instance.new("Frame")
menuLeftRail.Name = "MenuLeftRail"
menuLeftRail.Position = UDim2.new(0, 16, 0, 124)
menuLeftRail.Size = UDim2.new(0, 92, 0, 424)
menuLeftRail.BackgroundTransparency = 1
menuLeftRail.Parent = menuLayer

local menuLeftLayout = Instance.new("UIListLayout")
menuLeftLayout.Padding = UDim.new(0, 12)
menuLeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
menuLeftLayout.Parent = menuLeftRail

local MENU_LEFT_BTNS = {
	{ Id = "Shop",     Label = "SHOP",     Icon = "cart" },
	{ Id = "Pets",     Label = "PETS",     Icon = "paw" },
	{ Id = "Chickens", Label = "CHICKENS", Icon = "chick" },
	{ Id = "Upgrades", Label = "UPGRADES", Icon = "wrench" },
}
for idx, item in ipairs(MENU_LEFT_BTNS) do
	UIComponents.CreateGlossySquareButton(menuLeftRail, {
		Id = item.Id,
		Label = item.Label,
		Icon = item.Icon,
		Size = UDim2.new(0, 90, 0, 96),
		LayoutOrder = idx,
	}, function()
		openModal(item.Id)
	end)
end

-- Right Side: Quests Tracker + Spin Wheel + Playtime Chest + Egg Counter
local function handleQuestButton(questId, fallbackOpen)
	if questId == "__view__" then
		if fallbackOpen then fallbackOpen() end
		return
	end
	local ok = invokeRemote("RF_ClaimQuest", questId)
	if ok then UITheme.PlaySFX("reward") end
end

local menuQuests = UIComponents.CreateQuestsWidget(menuLayer, UDim2.new(1, -16, 0, 108), handleQuestButton, function()
	viewState.questTab = "Quests"
	openModal("Quests")
end)

local menuSpinChest = UIComponents.CreateSpinAndChestRail(
	menuLayer,
	UDim2.new(1, -18, 0, 310),
	function() openModal("SpinWheel") end,
	function()
		local sim = snap and snap.sim
		if sim and sim.chestReady then
			invokeRemote("RF_SimAction", "claimChest")
		else
			viewState.dailyTab = "Playtime"
			openModal("Daily")
		end
	end
)
menuSpinChest.SetChestLabel("REWARDS")

local menuEggCounter = UIComponents.CreateEggCollectionCard(menuLayer, {
	ShowSell = false,
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -126, 1, -126),
	Size = UDim2.new(0, 214, 0, 68),
})

-- Center-Bottom Main CTA Cluster: DAILY REWARDS + Giant PLAY! ▶ + CODES
local ctaRow = Instance.new("Frame")
ctaRow.Name = "MainCTACluster"
ctaRow.AnchorPoint = Vector2.new(0.5, 1)
ctaRow.Position = UDim2.new(0.5, -24, 1, -112)
ctaRow.Size = UDim2.new(0, 500, 0, 104)
ctaRow.BackgroundTransparency = 1
ctaRow.Parent = menuLayer

local _, menuDailyBadge, menuDailyBadgeTxt = UIComponents.CreateGlossySquareButton(ctaRow, {
	Id = "DailyRewards",
	Label = "DAILY\nREWARDS",
	Icon = "gift",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 0, 0.5, 0),
	Size = UDim2.new(0, 88, 0, 88),
	TextSize = 11,
	LabelHeight = 26,
	IconSize = UDim2.new(0, 42, 0, 42),
	IconPos = UDim2.new(0.5, 0, 0, 7),
	BadgeColor = C.RedMid,
}, function()
	viewState.dailyTab = "Calendar"
	openModal("Daily")
end)

UIComponents.CreateHeroPlayButton(ctaRow, function()
	enterGameplay()
end)

UIComponents.CreateGlossySquareButton(ctaRow, {
	Id = "Codes",
	Label = "CODES",
	Icon = "bird",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, 0, 0.5, 0),
	Size = UDim2.new(0, 88, 0, 88),
	TextSize = 13,
}, function()
	openModal("Codes")
end)

-- Bottom 6-Tab Sky-Blue Dock Tray (INVENTORY, FACTORY, TRADE, PETS, PASSES, SETTINGS)
local menuDock = Instance.new("Frame")
menuDock.Name = "MainMenuBottomDock"
menuDock.AnchorPoint = Vector2.new(0.5, 1)
menuDock.Position = UDim2.new(0.5, 0, 1, -10)
menuDock.Size = UDim2.new(0, 668, 0, 82)
menuDock.BackgroundColor3 = C.BlueMid
menuDock.BorderSizePixel = 0
UITheme.AddCorner(menuDock, 22)
UITheme.AddGradient(menuDock, C.BlueTrayTop, C.BlueTrayBot, 90)
UITheme.AddStroke(menuDock, C.BlueDark, 3)
menuDock.Parent = menuLayer

local menuDockLayout = Instance.new("UIListLayout")
menuDockLayout.FillDirection = Enum.FillDirection.Horizontal
menuDockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
menuDockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
menuDockLayout.Padding = UDim.new(0, 12)
menuDockLayout.SortOrder = Enum.SortOrder.LayoutOrder
menuDockLayout.Parent = menuDock

local MENU_DOCK_TABS = {
	{ Id = "Inventory", Label = "INVENTORY", Icon = "backpack" },
	{ Id = "Factory",   Label = "FACTORY",   Icon = "factory" },
	{ Id = "Trade",     Label = "TRADE",     Icon = "trade" },
	{ Id = "Pets",      Label = "PETS",      Icon = "paw" },
	{ Id = "Passes",    Label = "PASSES",    Icon = "vip" },
	{ Id = "Settings",  Label = "SETTINGS",  Icon = "gear" },
}

for idx, tab in ipairs(MENU_DOCK_TABS) do
	local itemBtn = Instance.new("TextButton")
	itemBtn.Name = "Dock_" .. tab.Id
	itemBtn.LayoutOrder = idx
	itemBtn.Size = UDim2.new(0, 96, 0, 70)
	itemBtn.BackgroundTransparency = 1
	itemBtn.Text = ""
	itemBtn.Parent = menuDock

	UIIcons.Create(itemBtn, tab.Icon, UDim2.new(0, 44, 0, 44), UDim2.new(0.5, 0, 0, 2), Vector2.new(0.5, 0))

	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, -2)
	lbl.Size = UDim2.new(1, 6, 0, 20)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.FontDisplay
	lbl.Text = tab.Label
	lbl.TextSize = 13
	lbl.TextColor3 = C.White
	UITheme.AddTextStroke(lbl, C.BlueDark, 1.8)
	lbl.Parent = itemBtn

	UIComponents.AttachButtonJuice(itemBtn, 1.08, 0.92)
	itemBtn.Activated:Connect(function()
		UITheme.PlaySFX("click")
		if tab.Id == "Pets" then
			viewState.petsTab = "Codex"
		elseif tab.Id == "Passes" then
			viewState.passesTab = "Passes"
		elseif tab.Id == "Factory" then
			viewState.factoryTab = "Machines"
		end
		openModal(tab.Id)
	end)
end

-- ===== 3. IN-GAME GAMEPLAY HUD LAYER (IMAGE 2 DESIGN) =====

local hudLayer = Instance.new("Frame")
hudLayer.Name = "GameplayHUDLayer"
hudLayer.Size = UDim2.new(1, 0, 1, 0)
hudLayer.BackgroundTransparency = 1
hudLayer.Visible = false
hudLayer.ZIndex = 10
hudLayer.Parent = canvas

-- Top-Center Mini Logo Emblem + Active Multiplier Event Pill ("X1.5 EVENT!")
local miniLogoBtn = Instance.new("TextButton")
miniLogoBtn.Name = "TopMiniLogo"
miniLogoBtn.AnchorPoint = Vector2.new(0.5, 0)
miniLogoBtn.Position = UDim2.new(0.5, -30, 0, 4)
miniLogoBtn.Size = UDim2.new(0, 196, 0, 74)
miniLogoBtn.BackgroundTransparency = 1
miniLogoBtn.Text = ""
miniLogoBtn.Parent = hudLayer
UIIcons.CreateLogoEmblem(miniLogoBtn, true)
UIComponents.AttachButtonJuice(miniLogoBtn, 1.05, 0.95)
miniLogoBtn.Activated:Connect(function()
	UITheme.PlaySFX("click")
	openMainMenu()
end)

local topMarketPill = Instance.new("TextButton")
topMarketPill.Name = "TopEventMultBadge"
topMarketPill.AnchorPoint = Vector2.new(0.5, 0)
topMarketPill.Position = UDim2.new(0.5, -30, 0, 78)
topMarketPill.Size = UDim2.new(0, 134, 0, 24)
topMarketPill.BackgroundColor3 = C.GoldMid
topMarketPill.BorderSizePixel = 0
topMarketPill.AutoButtonColor = false
topMarketPill.Font = UITheme.FontDisplay
topMarketPill.Text = "X1.15 MARKET!"
topMarketPill.TextSize = 12
topMarketPill.TextColor3 = C.White
UITheme.AddCorner(topMarketPill, 12)
UITheme.AddGradient(topMarketPill, C.OrangeTop, C.OrangeBot, 90)
UITheme.AddStroke(topMarketPill, C.OrangeStroke, 2)
UITheme.AddTextStroke(topMarketPill, C.OrangeStroke, 1.4)
topMarketPill.Parent = hudLayer
UIComponents.AttachButtonJuice(topMarketPill)
topMarketPill.Activated:Connect(function()
	UITheme.PlaySFX("click")
	viewState.questTab = "Events"
	openModal("Quests")
end)

-- Left Vertical Sidebar (5 Buttons: SHOP, PETS [2/6], CHICKENS, UPGRADES [NEW], INVENTORY)
local hudLeftRail = Instance.new("Frame")
hudLeftRail.Name = "HUDLeftRail"
hudLeftRail.Position = UDim2.new(0, 14, 0, 86)
hudLeftRail.Size = UDim2.new(0, 86, 0, 480)
hudLeftRail.BackgroundTransparency = 1
hudLeftRail.Parent = hudLayer

local hudLeftLayout = Instance.new("UIListLayout")
hudLeftLayout.Padding = UDim.new(0, 9)
hudLeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
hudLeftLayout.Parent = hudLeftRail

local _, petsBadge, petsBadgeLbl = nil, nil, nil
local _, upgBadge, upgBadgeLbl = nil, nil, nil

do
	UIComponents.CreateGlossySquareButton(hudLeftRail, {
		Id = "Shop", Label = "SHOP", Icon = "cart", Size = UDim2.new(0, 84, 0, 88), LayoutOrder = 1,
	}, function() openModal("Shop") end)

	_, petsBadge, petsBadgeLbl = UIComponents.CreateGlossySquareButton(hudLeftRail, {
		Id = "Pets", Label = "PETS", Icon = "paw", Size = UDim2.new(0, 84, 0, 88), LayoutOrder = 2,
		BadgeText = "0/6", BadgeColor = C.BlueMid,
	}, function()
		viewState.petsTab = "Mutants"
		openModal("Pets")
	end)

	UIComponents.CreateGlossySquareButton(hudLeftRail, {
		Id = "Chickens", Label = "CHICKENS", Icon = "chick", Size = UDim2.new(0, 84, 0, 88), LayoutOrder = 3,
	}, function() openModal("Chickens") end)

	_, upgBadge, upgBadgeLbl = UIComponents.CreateGlossySquareButton(hudLeftRail, {
		Id = "Upgrades", Label = "UPGRADES", Icon = "wrench", Size = UDim2.new(0, 84, 0, 88), LayoutOrder = 4,
		BadgeText = "NEW", BadgeColor = C.GreenMid,
	}, function() openModal("Upgrades") end)

	UIComponents.CreateGlossySquareButton(hudLeftRail, {
		Id = "Inventory", Label = "INVENTORY", Icon = "backpack", Size = UDim2.new(0, 84, 0, 88), LayoutOrder = 5, TextSize = 12,
	}, function() openModal("Inventory") end)
end

-- Right Column: Collapsible Quests + Spin Wheel + Daily Rewards Chest + Active Event Banner
local hudQuests = UIComponents.CreateQuestsWidget(hudLayer, UDim2.new(1, -14, 0, 82), handleQuestButton, function()
	viewState.questTab = "Quests"
	openModal("Quests")
end)

local hudSpinChest = UIComponents.CreateSpinAndChestRail(
	hudLayer,
	UDim2.new(1, -16, 0, 280),
	function() openModal("SpinWheel") end,
	function()
		local sim = snap and snap.sim
		if sim and sim.chestReady then
			invokeRemote("RF_SimAction", "claimChest")
		else
			viewState.dailyTab = "Playtime"
			openModal("Daily")
		end
	end
)

-- Active Event / Boost Timer Pill above Bottom-Right Utility Tray ("EVENT: X2 SPEED (05:12)")
local activeEventAction = nil
local eventBanner = Instance.new("TextButton")
eventBanner.Name = "ActiveEventBanner"
eventBanner.AnchorPoint = Vector2.new(1, 1)
eventBanner.Position = UDim2.new(1, -14, 1, -98)
eventBanner.Size = UDim2.new(0, 254, 0, 34)
eventBanner.BackgroundColor3 = C.GoldMid
eventBanner.BorderSizePixel = 0
eventBanner.AutoButtonColor = false
eventBanner.Font = UITheme.FontDisplay
eventBanner.Text = "EVENT: X2 SPEED (03:00)"
eventBanner.TextSize = 13
eventBanner.TextColor3 = C.White
eventBanner.Visible = false
UITheme.AddCorner(eventBanner, 17)
UITheme.AddGradient(eventBanner, C.OrangeTop, C.OrangeBot, 90)
UITheme.AddStroke(eventBanner, C.OrangeStroke, 2.2)
UITheme.AddTextStroke(eventBanner, C.OrangeStroke, 1.5)
eventBanner.Parent = hudLayer
UIComponents.AttachButtonJuice(eventBanner)
eventBanner.Activated:Connect(function()
	UITheme.PlaySFX("click")
	if activeEventAction then
		invokeRemote("RF_VehicleAction", activeEventAction)
	else
		viewState.questTab = "Events"
		openModal("Quests")
	end
end)

-- ===== BOTTOM FACTORY COMMAND BAR (5 Clean Widgets from Image 2!) =====

-- Widget 1 (Bottom-Left): AUTO-COLLECT Toggle Switch
local autoWrap = Instance.new("TextButton")
autoWrap.Name = "AutoCollectWidget"
autoWrap.AnchorPoint = Vector2.new(0, 1)
autoWrap.Position = UDim2.new(0, 16, 1, -12)
autoWrap.Size = UDim2.new(0, 134, 0, 72)
autoWrap.BackgroundTransparency = 1
autoWrap.Text = ""
autoWrap.Parent = hudLayer

local switchPill = Instance.new("Frame")
switchPill.AnchorPoint = Vector2.new(0.5, 0)
switchPill.Position = UDim2.new(0.5, 0, 0, 4)
switchPill.Size = UDim2.new(0, 88, 0, 40)
switchPill.BackgroundColor3 = C.SlateBg
switchPill.BorderSizePixel = 0
UITheme.AddCorner(switchPill, 20)
UITheme.AddStroke(switchPill, C.GreenMid, 2.6)
switchPill.Parent = autoWrap

UIIcons.Create(switchPill, "gear", UDim2.new(0, 26, 0, 26), UDim2.new(0, 7, 0.5, 0), Vector2.new(0, 0.5))

local switchKnob = Instance.new("Frame")
switchKnob.AnchorPoint = Vector2.new(0, 0.5)
switchKnob.Position = UDim2.new(1, -34, 0.5, 0)
switchKnob.Size = UDim2.new(0, 28, 0, 28)
switchKnob.BackgroundColor3 = C.GreenMid
switchKnob.BorderSizePixel = 0
UITheme.AddCorner(switchKnob, 14)
UITheme.AddGradient(switchKnob, C.GreenTop, C.GreenBot, 90)
UITheme.AddStroke(switchKnob, C.GreenStroke, 1.8)
switchKnob.Parent = switchPill

local autoLbl = Instance.new("TextLabel")
autoLbl.AnchorPoint = Vector2.new(0.5, 1)
autoLbl.Position = UDim2.new(0.5, 0, 1, -2)
autoLbl.Size = UDim2.new(1, 10, 0, 20)
autoLbl.BackgroundTransparency = 1
autoLbl.Font = UITheme.FontDisplay
autoLbl.Text = "AUTO-COLLECT"
autoLbl.TextSize = 13
autoLbl.TextColor3 = C.White
UITheme.AddTextStroke(autoLbl, C.BlueDark, 1.8)
autoLbl.Parent = autoWrap

UIComponents.AttachButtonJuice(autoWrap)
autoWrap.Activated:Connect(function()
	UITheme.PlaySFX("click")
	local cur = (snap and snap.sim and snap.sim.autoCollect ~= false)
	invokeRemote("RF_SimAction", "setAutoCollect", not cur)
end)

-- Widget 2 (Bottom-Center-Left): FACTORY MANAGEMENT Live Telemetry Card
local fmCard = Instance.new("Frame")
fmCard.Name = "FactoryManagementCard"
fmCard.AnchorPoint = Vector2.new(0, 1)
fmCard.Position = UDim2.new(0, 160, 1, -12)
fmCard.Size = UDim2.new(0, 274, 0, 88)
fmCard.BackgroundColor3 = C.SlateBg
fmCard.BackgroundTransparency = 0.08
fmCard.BorderSizePixel = 0
UITheme.AddCorner(fmCard, 15)
UITheme.AddStroke(fmCard, C.BlueDark, 2.8)
fmCard.Parent = hudLayer

local fmHead = Instance.new("Frame")
fmHead.Size = UDim2.new(1, 0, 0, 26)
fmHead.BackgroundColor3 = C.BlueMid
fmHead.BorderSizePixel = 0
UITheme.AddCorner(fmHead, 14)
UITheme.AddGradient(fmHead, C.BlueTop, C.BlueBot, 90)
fmHead.Parent = fmCard

local fmHeadTxt = Instance.new("TextLabel")
fmHeadTxt.Size = UDim2.new(1, -12, 1, 0)
fmHeadTxt.Position = UDim2.new(0, 6, 0, 0)
fmHeadTxt.BackgroundTransparency = 1
fmHeadTxt.Font = UITheme.FontDisplay
fmHeadTxt.Text = "FACTORY MANAGEMENT"
fmHeadTxt.TextSize = 13
fmHeadTxt.TextColor3 = C.White
UITheme.AddTextStroke(fmHeadTxt, C.BlueDark, 1.6)
fmHeadTxt.Parent = fmHead

local fmProdLbl = Instance.new("TextLabel")
fmProdLbl.Position = UDim2.new(0, 10, 0, 28)
fmProdLbl.Size = UDim2.new(1, -20, 0, 18)
fmProdLbl.BackgroundTransparency = 1
fmProdLbl.Font = UITheme.FontBody
fmProdLbl.Text = "PRODUCTION: 0.4/sec  ($10/s)"
fmProdLbl.TextSize = 11
fmProdLbl.TextXAlignment = Enum.TextXAlignment.Left
fmProdLbl.TextColor3 = C.White
fmProdLbl.Parent = fmCard

local fmTruckBtn = Instance.new("TextButton")
fmTruckBtn.Position = UDim2.new(0, 10, 0, 47)
fmTruckBtn.Size = UDim2.new(1, -20, 0, 18)
fmTruckBtn.BackgroundTransparency = 1
fmTruckBtn.Font = UITheme.FontBody
fmTruckBtn.RichText = true
fmTruckBtn.Text = 'DELIVERY TRUCK: <font color="#70EE58">READY! [SEND]</font>'
fmTruckBtn.TextSize = 11
fmTruckBtn.TextXAlignment = Enum.TextXAlignment.Left
fmTruckBtn.TextColor3 = C.White
fmTruckBtn.Parent = fmCard
fmTruckBtn.Activated:Connect(function()
	UITheme.PlaySFX("click")
	invokeRemote("RF_DepartLorry")
end)

local fmCapLbl = Instance.new("TextLabel")
fmCapLbl.Position = UDim2.new(0, 10, 0, 65)
fmCapLbl.Size = UDim2.new(1, -20, 0, 18)
fmCapLbl.BackgroundTransparency = 1
fmCapLbl.Font = UITheme.FontBody
fmCapLbl.Text = "CAPACITY: 0 / 220"
fmCapLbl.TextSize = 11
fmCapLbl.TextXAlignment = Enum.TextXAlignment.Left
fmCapLbl.TextColor3 = Color3.fromRGB(205, 224, 248)
fmCapLbl.Parent = fmCard

-- Widget 3 (Bottom-Center): Quick-Action Trio Tray (FEED CHICKENS, SPEED UP [⚡], MANAGE EMPLOYEES)
local quickTray = Instance.new("Frame")
quickTray.Name = "QuickActionsTray"
quickTray.AnchorPoint = Vector2.new(0, 1)
quickTray.Position = UDim2.new(0, 446, 1, -12)
quickTray.Size = UDim2.new(0, 284, 0, 86)
quickTray.BackgroundColor3 = C.BlueMid
quickTray.BorderSizePixel = 0
UITheme.AddCorner(quickTray, 18)
UITheme.AddGradient(quickTray, C.BlueTrayTop, C.BlueTrayBot, 90)
UITheme.AddStroke(quickTray, C.BlueDark, 2.8)
quickTray.Parent = hudLayer

local quickLayout = Instance.new("UIListLayout")
quickLayout.FillDirection = Enum.FillDirection.Horizontal
quickLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
quickLayout.VerticalAlignment = Enum.VerticalAlignment.Center
quickLayout.Padding = UDim.new(0, 8)
quickLayout.SortOrder = Enum.SortOrder.LayoutOrder
quickLayout.Parent = quickTray

local _, feedBadge, feedBadgeLbl = UIComponents.CreateGlossySquareButton(quickTray, {
	Id = "FeedChickens",
	Label = "FEED\nCHICKENS",
	Icon = "chick",
	Size = UDim2.new(0, 84, 0, 74),
	IconSize = UDim2.new(0, 34, 0, 34),
	IconPos = UDim2.new(0.5, 0, 0, 5),
	LabelHeight = 26,
	TextSize = 10,
	LayoutOrder = 1,
	BadgeText = "FED",
	BadgeColor = C.GreenMid,
}, function()
	invokeRemote("RF_FactoryAction", "refillFeed")
end)

local _, speedBadge, speedBadgeLbl, speedTitleLbl = UIComponents.CreateGlossySquareButton(quickTray, {
	Id = "SpeedUp",
	Label = "SPEED UP\n[⚡]",
	Icon = "bolt",
	Size = UDim2.new(0, 84, 0, 74),
	IconSize = UDim2.new(0, 34, 0, 34),
	IconPos = UDim2.new(0.5, 0, 0, 5),
	LabelHeight = 26,
	TextSize = 10,
	LayoutOrder = 2,
	BadgeText = "GO!",
	BadgeColor = C.GoldMid,
}, function()
	local sim = snap and snap.sim
	local onCd = sim and (tonumber(sim.overdriveCooldown) or 0) > 0 and (tonumber(sim.overdriveRemaining) or 0) <= 0
	invokeRemote("RF_SimAction", "speedUp", onCd)
end)

UIComponents.CreateGlossySquareButton(quickTray, {
	Id = "ManageEmployees",
	Label = "MANAGE\nEMPLOYEES",
	Icon = "staff",
	Size = UDim2.new(0, 84, 0, 74),
	IconSize = UDim2.new(0, 36, 0, 34),
	IconPos = UDim2.new(0.5, 0, 0, 5),
	LabelHeight = 26,
	TextSize = 10,
	LayoutOrder = 3,
}, function()
	viewState.factoryTab = "Staff"
	openModal("Factory")
end)

-- Widget 4 (Bottom-Center-Right): EGG COLLECTION + SELL EGGS Card
local hudEggCollection = UIComponents.CreateEggCollectionCard(hudLayer, {
	ShowSell = true,
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 742, 1, -12),
	Size = UDim2.new(0, 250, 0, 86),
}, function()
	invokeRemote("RF_SimAction", "sellEggs")
end)

-- Widget 5 (Bottom-Right): Utility Trio Tray (TRADE, PASSES, SETTINGS)
local utilTray = Instance.new("Frame")
utilTray.Name = "UtilityTray"
utilTray.AnchorPoint = Vector2.new(1, 1)
utilTray.Position = UDim2.new(1, -14, 1, -12)
utilTray.Size = UDim2.new(0, 260, 0, 78)
utilTray.BackgroundColor3 = C.BlueMid
utilTray.BorderSizePixel = 0
UITheme.AddCorner(utilTray, 18)
UITheme.AddGradient(utilTray, C.BlueTrayTop, C.BlueTrayBot, 90)
UITheme.AddStroke(utilTray, C.BlueDark, 2.8)
utilTray.Parent = hudLayer

local utilLayout = Instance.new("UIListLayout")
utilLayout.FillDirection = Enum.FillDirection.Horizontal
utilLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
utilLayout.VerticalAlignment = Enum.VerticalAlignment.Center
utilLayout.Padding = UDim.new(0, 6)
utilLayout.SortOrder = Enum.SortOrder.LayoutOrder
utilLayout.Parent = utilTray

for idx, tab in ipairs({
	{ Id = "Trade",    Label = "TRADE",    Icon = "trade" },
	{ Id = "Passes",   Label = "PASSES",   Icon = "vip" },
	{ Id = "Settings", Label = "SETTINGS", Icon = "gear" },
}) do
	local b = Instance.new("TextButton")
	b.LayoutOrder = idx
	b.Size = UDim2.new(0, 78, 0, 66)
	b.BackgroundTransparency = 1
	b.Text = ""
	b.Parent = utilTray

	UIIcons.Create(b, tab.Icon, UDim2.new(0, 38, 0, 38), UDim2.new(0.5, 0, 0, 3), Vector2.new(0.5, 0))

	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = UDim2.new(0.5, 0, 1, -2)
	l.Size = UDim2.new(1, 4, 0, 18)
	l.BackgroundTransparency = 1
	l.Font = UITheme.FontDisplay
	l.Text = tab.Label
	l.TextSize = 12
	l.TextColor3 = C.White
	UITheme.AddTextStroke(l, C.BlueDark, 1.6)
	l.Parent = b

	UIComponents.AttachButtonJuice(b, 1.08, 0.92)
	b.Activated:Connect(function()
		UITheme.PlaySFX("click")
		if tab.Id == "Passes" then viewState.passesTab = "Passes" end
		openModal(tab.Id)
	end)
end

-- ===== 4. FLOATING POPUP & TOAST NOTIFICATION LAYERS =====

local popupLayer = Instance.new("Frame")
popupLayer.Name = "FloatingPopups"
popupLayer.Size = UDim2.new(1, 0, 1, 0)
popupLayer.BackgroundTransparency = 1
popupLayer.ZIndex = 35
popupLayer.Active = false
popupLayer.Parent = canvas

local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastStack"
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, -24, 0, 228)
toastHolder.Size = UDim2.new(0, 420, 0, 82)
toastHolder.BackgroundTransparency = 1
toastHolder.ZIndex = 45
toastHolder.Active = false
toastHolder.Parent = canvas

local toastLayout = Instance.new("UIListLayout")
toastLayout.Padding = UDim.new(0, 6)
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.VerticalAlignment = Enum.VerticalAlignment.Top
toastLayout.Parent = toastHolder

local function showToast(kind, msg)
	local strokeCol = C.BlueMid
	if kind == "payout" then strokeCol = C.GoldMid
	elseif kind == "error" then strokeCol = C.RedMid
	elseif kind == "zone" or kind == "phase" or kind == "train" then strokeCol = C.GreenMid
	elseif kind == "rebirth" or kind == "purchase" then strokeCol = C.PurpleMid
	elseif kind == "daily" or kind == "quest" then strokeCol = C.GoldTop
	end

	local existing = {}
	for _, ch in ipairs(toastHolder:GetChildren()) do
		if ch:IsA("Frame") then table.insert(existing, ch) end
	end
	if #existing >= 2 then existing[1]:Destroy() end

	local pill = Instance.new("Frame")
	pill.Size = UDim2.new(1, 0, 0, 36)
	pill.BackgroundColor3 = C.SlateBg
	pill.BackgroundTransparency = 0.08
	pill.BorderSizePixel = 0
	pill.Active = false
	UITheme.AddCorner(pill, 18)
	UITheme.AddStroke(pill, strokeCol, 2.5)
	pill.Parent = toastHolder

	local sc = Instance.new("UIScale")
	sc.Scale = 0.8
	sc.Parent = pill
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 1, 0)
	lbl.Position = UDim2.new(0, 12, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.FontDisplay
	lbl.Text = tostring(msg)
	lbl.TextSize = 14
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.TextColor3 = C.White
	lbl.Active = false
	UITheme.AddTextStroke(lbl, C.SlateDark, 1.5)
	lbl.Parent = pill

	if kind == "payout" or kind == "daily" or kind == "quest" or kind == "rebirth" or kind == "purchase" then
		UITheme.PlaySFX("reward")
	elseif kind == "error" then
		UITheme.PlaySFX("error")
	end

	task.delay(3.0, function()
		if not pill.Parent then return end
		TweenService:Create(pill, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(lbl, TweenInfo.new(0.28), { TextTransparency = 1 }):Play()
		task.wait(0.32)
		if pill.Parent then pill:Destroy() end
	end)
end

-- ===== 5. ANIMATED MODAL WINDOW CONTAINER =====

local modalBackdrop = Instance.new("TextButton")
modalBackdrop.Name = "ModalBackdrop"
modalBackdrop.Size = UDim2.new(1, 0, 1, 0)
modalBackdrop.BackgroundColor3 = Color3.fromRGB(10, 22, 42)
modalBackdrop.BackgroundTransparency = 0.48
modalBackdrop.BorderSizePixel = 0
modalBackdrop.AutoButtonColor = false
modalBackdrop.Text = ""
modalBackdrop.Visible = false
modalBackdrop.ZIndex = 50
modalBackdrop.Parent = canvas

local modalWindow = Instance.new("Frame")
modalWindow.Name = "ModalWindow"
modalWindow.AnchorPoint = Vector2.new(0.5, 0.5)
modalWindow.Position = UDim2.new(0.5, 0, 0.5, 16)
modalWindow.Size = UDim2.new(0, 820, 0, 468)
modalWindow.BackgroundColor3 = C.PanelBg
modalWindow.BorderSizePixel = 0
modalWindow.Visible = false
modalWindow.ZIndex = 55
UITheme.AddCorner(modalWindow, 20)
UITheme.AddStroke(modalWindow, C.BlueDark, 3.5)
modalWindow.Parent = canvas

local modalScale = Instance.new("UIScale")
modalScale.Scale = 1
modalScale.Parent = modalWindow

local modalHeader = Instance.new("Frame")
modalHeader.Size = UDim2.new(1, 0, 0, 52)
modalHeader.BackgroundColor3 = C.BlueMid
modalHeader.BorderSizePixel = 0
UITheme.AddCorner(modalHeader, 19)
UITheme.AddGradient(modalHeader, C.BlueTop, C.BlueBot, 90)
modalHeader.Parent = modalWindow

local modalHeaderFlat = Instance.new("Frame")
modalHeaderFlat.Position = UDim2.new(0, 0, 1, -14)
modalHeaderFlat.Size = UDim2.new(1, 0, 0, 14)
modalHeaderFlat.BackgroundColor3 = C.BlueBot
modalHeaderFlat.BorderSizePixel = 0
modalHeaderFlat.Parent = modalHeader

local modalTitle = Instance.new("TextLabel")
modalTitle.Position = UDim2.new(0, 20, 0, 0)
modalTitle.Size = UDim2.new(1, -80, 1, 0)
modalTitle.BackgroundTransparency = 1
modalTitle.Font = UITheme.FontDisplay
modalTitle.Text = "WINDOW"
modalTitle.TextSize = 23
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.TextColor3 = C.White
UITheme.AddTextStroke(modalTitle, C.BlueDark, 2.4)
modalTitle.Parent = modalHeader

local modalCloseBtn = Instance.new("TextButton")
modalCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
modalCloseBtn.Position = UDim2.new(1, -10, 0.5, 0)
modalCloseBtn.Size = UDim2.new(0, 38, 0, 38)
modalCloseBtn.BackgroundColor3 = C.RedMid
modalCloseBtn.BorderSizePixel = 0
modalCloseBtn.AutoButtonColor = false
modalCloseBtn.Font = UITheme.FontDisplay
modalCloseBtn.Text = "X"
modalCloseBtn.TextSize = 19
modalCloseBtn.TextColor3 = C.White
UITheme.AddCorner(modalCloseBtn, 11)
UITheme.AddGradient(modalCloseBtn, C.RedTop, C.RedBot, 90)
UITheme.AddStroke(modalCloseBtn, C.RedStroke, 2)
modalCloseBtn.Parent = modalHeader
UIComponents.AttachButtonJuice(modalCloseBtn)

local modalSubBar = Instance.new("Frame")
modalSubBar.Position = UDim2.new(0, 14, 0, 58)
modalSubBar.Size = UDim2.new(1, -28, 0, 38)
modalSubBar.BackgroundTransparency = 1
modalSubBar.Visible = false
modalSubBar.Parent = modalWindow

local modalBody = Instance.new("ScrollingFrame")
modalBody.Position = UDim2.new(0, 14, 0, 60)
modalBody.Size = UDim2.new(1, -28, 1, -72)
modalBody.BackgroundTransparency = 1
modalBody.BorderSizePixel = 0
modalBody.ScrollBarThickness = 7
modalBody.ScrollBarImageColor3 = C.BlueMid
modalBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
modalBody.CanvasSize = UDim2.new(0, 0, 0, 0)
modalBody.Parent = modalWindow

local modalBodyLayout = Instance.new("UIListLayout")
modalBodyLayout.Padding = UDim.new(0, 9)
modalBodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
modalBodyLayout.Parent = modalBody

local modalBodyPad = Instance.new("UIPadding")
modalBodyPad.PaddingTop = UDim.new(0, 4)
modalBodyPad.PaddingBottom = UDim.new(0, 10)
modalBodyPad.PaddingLeft = UDim.new(0, 4)
modalBodyPad.PaddingRight = UDim.new(0, 10)
modalBodyPad.Parent = modalBody

local MODAL_RENDERERS = {
	Shop      = ModalViews.RenderShop,
	Chickens  = ModalViews.RenderChickens,
	Pets      = ModalViews.RenderPets,
	Upgrades  = ModalViews.RenderUpgrades,
	Factory   = ModalViews.RenderFactory,
	Daily     = ModalViews.RenderDaily,
	SpinWheel = ModalViews.RenderSpinWheel,
	Quests    = ModalViews.RenderQuests,
	Codes     = ModalViews.RenderCodes,
	Inventory = ModalViews.RenderInventory,
	Trade     = ModalViews.RenderTrade,
	Passes    = ModalViews.RenderPasses,
	Settings  = ModalViews.RenderSettings,
}

local modalCtx = {
	Snap = nil,
	State = viewState,
	SubBar = modalSubBar,
	Body = modalBody,
	SetTitle = function(t) modalTitle.Text = tostring(t) end,
	SetSubBar = function(on)
		modalSubBar.Visible = on
		if on then
			modalBody.Position = UDim2.new(0, 14, 0, 100)
			modalBody.Size = UDim2.new(1, -28, 1, -112)
		else
			modalBody.Position = UDim2.new(0, 14, 0, 60)
			modalBody.Size = UDim2.new(1, -28, 1, -72)
		end
	end,
	Invoke = function(remoteName, ...)
		return invokeRemote(remoteName, ...)
	end,
	InvokeRaw = function(remoteName, ...)
		return invokeRemote(remoteName, ...)
	end,
	OpenModal = function(name)
		openModal(name)
	end,
	CloseModal = function()
		closeModal()
	end,
	ForceRebuild = function()
		lastModalSig = ""
		if activeModal and snap and MODAL_RENDERERS[activeModal] then
			modalCtx.Snap = snap
			local ok, err = pcall(MODAL_RENDERERS[activeModal], modalCtx)
			if not ok then warn("[UIHandler] modal render error:", activeModal, err) end
		end
	end,
	RefreshAll = function()
		if refreshAllUI then refreshAllUI() end
	end,
	GetLeaderboard = function()
		if os.clock() - lbFetchedAt > 5 then
			lbFetchedAt = os.clock()
			local res = invokeRemote("RF_GetLeaderboard")
			if type(res) == "table" then lbCache = res end
		end
		return lbCache
	end,
	IsInMainMenu = function() return inMainMenu end,
	EnterGameplay = function() enterGameplay() end,
	OpenMainMenu = function() openMainMenu() end,
}

local function computeModalSig()
	if not snap or not activeModal then return "" end
	-- Never rebuild Codes modal mid-typing unless redeemedCodes count changes!
	if activeModal == "Codes" then
		local cnt = 0
		for _ in pairs((snap.sim and snap.sim.redeemedCodes) or {}) do cnt += 1 end
		return "Codes|" .. tostring(cnt)
	end
	if activeModal == "SpinWheel" then
		local sim = snap.sim or {}
		return table.concat({
			"SpinWheel",
			tostring(sim.freeSpinReady),
			tostring(sim.spinTickets),
			tostring(sim.gems),
			tostring(viewState.lastWheelResult or ""),
		}, "|")
	end

	local f = snap.factory or {}
	local w = snap.world or {}
	local d = snap.daily or {}
	local sim = snap.sim or {}
	return table.concat({
		activeModal,
		viewState.shopTab,
		viewState.zoneTab,
		viewState.petsTab,
		viewState.factoryTab,
		viewState.dailyTab,
		viewState.questTab,
		viewState.tradeTab,
		viewState.passesTab,
		tostring(viewState.buyQty),
		FormatNumber.fmt(snap.money or 0),
		tostring(sim.gems or 0),
		tostring(snap.goldenYolks or 0),
		tostring(snap.lorryTier),
		tostring(snap.beltTier),
		tostring(snap.eggSpeedTier),
		tostring(snap.walkTier),
		tostring(snap.hubTier),
		tostring(snap.hatchDivert),
		tostring(snap.hatchProgress),
		tostring(d.canClaim),
		tostring(d.dayIndex),
		tostring(sim.chestReady),
		tostring(sim.chestTier),
		tostring(sim.autoCollect),
		tostring(f.packerTier),
		tostring(f.siloTier),
		tostring(f.cushionTier),
		tostring(f.autoFeeder),
		tostring(f.guardDog),
		tostring(f.codexCount),
		tostring(w.balloonActive),
		tostring(w.skyEggsLeft),
		tostring(w.foxActive),
	}, "|")
end

openModal = function(name)
	if not MODAL_RENDERERS[name] then return end
	if activeModal == name and modalWindow.Visible then
		closeModal()
		return
	end
	activeModal = name
	modalBackdrop.Visible = true
	modalWindow.Visible = true
	modalScale.Scale = 0.86
	modalWindow.Position = UDim2.new(0.5, 0, 0.5, 36)

	UITheme.PlaySFX("whoosh")
	TweenService:Create(modalScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	TweenService:Create(modalWindow, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0.5, 14),
	}):Play()

	lastModalSig = ""
	if snap then
		modalCtx.Snap = snap
		lastModalSig = computeModalSig()
		local ok, err = pcall(MODAL_RENDERERS[name], modalCtx)
		if not ok then warn("[UIHandler] openModal error:", name, err) end
	end
end

closeModal = function()
	if not modalWindow.Visible then return end
	activeModal = nil
	TweenService:Create(modalScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.90 }):Play()
	task.delay(0.13, function()
		if activeModal == nil then
			modalWindow.Visible = false
			modalBackdrop.Visible = false
		end
	end)
end

modalCloseBtn.Activated:Connect(function()
	UITheme.PlaySFX("click")
	closeModal()
end)
modalBackdrop.Activated:Connect(function()
	UITheme.PlaySFX("click")
	closeModal()
end)

-- ===== 6. LIVE 3D FACTORY SHOWCASE CAMERA (MAIN MENU -> GAMEPLAY SWOOP) =====

local menuDOF = Lighting:FindFirstChild("MenuShowcaseDOF")
if not menuDOF then
	menuDOF = Instance.new("DepthOfFieldEffect")
	menuDOF.Name = "MenuShowcaseDOF"
	menuDOF.FarIntensity = 0.14
	menuDOF.NearIntensity = 0.05
	menuDOF.FocusDistance = 42
	menuDOF.InFocusRadius = 38
	menuDOF.Enabled = true
	menuDOF.Parent = Lighting
end

local camAngle = 0
RunService.RenderStepped:Connect(function(dt)
	if not inMainMenu or transitioningCamera then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end

	local camFXOn = not (snap and snap.sim and snap.sim.settings and snap.sim.settings.cameraFX == false)
	local plotZ = (snap and tonumber(snap.plotZ)) or (tonumber(player:GetAttribute("PlotZ")) or 0)

	cam.CameraType = Enum.CameraType.Scriptable
	if camFXOn then
		camAngle += dt * 0.16
	end

	-- Smooth 3-scene showcase cycle over the player's live 3D Egg Factory!
	local phase = (camAngle % (math.pi * 2)) / (math.pi * 2)
	local eye, look
	if phase < 0.45 then
		-- Shot 1: Chicken Coop, Roaming Hens, Conveyor Belt & Feed/Hatchery
		local t = phase / 0.45
		local swayX = -22 + t * 24
		local swayZ = 28 - t * 8
		eye = Vector3.new(swayX, 16.5, swayZ + plotZ)
		look = Vector3.new(10, 3.2, 4 + plotZ)
	elseif phase < 0.80 then
		-- Shot 2: Factory Processing Machines, Egg Wash/Packer & 5-Bay Delivery Truck Hub!
		local t = (phase - 0.45) / 0.35
		local swayX = 236 + t * 26
		eye = Vector3.new(swayX, 18.5, 70 + plotZ)
		look = Vector3.new(272, 4.2, 46 + plotZ)
	else
		-- Shot 3: Playful Town Plaza, Spinning Pinwheel Windmill & Bunting Boulevard
		local t = (phase - 0.80) / 0.20
		eye = Vector3.new(-152 - t * 14, 18.0, 108 + t * 18)
		look = Vector3.new(-202, 5.5, 140)
	end
	cam.CFrame = CFrame.lookAt(eye, look)
end)

enterGameplay = function()
	if not inMainMenu or transitioningCamera then return end
	transitioningCamera = true
	closeModal()
	menuDOF.Enabled = false

	local cam = Workspace.CurrentCamera
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if cam and hrp then
		local targetEye = hrp.Position + Vector3.new(-14, 14, 16)
		local targetCF = CFrame.lookAt(targetEye, hrp.Position + Vector3.new(0, 2, 0))
		local tw = TweenService:Create(cam, TweenInfo.new(0.65, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			CFrame = targetCF,
		})
		tw:Play()
		task.delay(0.66, function()
			cam.CameraType = Enum.CameraType.Custom
			if hum then cam.CameraSubject = hum end
			transitioningCamera = false
		end)
	else
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			if hum then cam.CameraSubject = hum end
		end
		transitioningCamera = false
	end

	inMainMenu = false
	menuLayer.Visible = false
	hudLayer.Visible = true
	toastHolder.Position = UDim2.new(0.5, -30, 0, 108)
end

openMainMenu = function()
	if inMainMenu or transitioningCamera then return end
	closeModal()
	inMainMenu = true
	menuDOF.Enabled = true
	hudLayer.Visible = false
	menuLayer.Visible = true
	toastHolder.Position = UDim2.new(0.5, -24, 0, 228)
end

-- Keyboard Shortcuts (Desktop comfort, safely ignores TextBox focus!)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Escape then
		if modalWindow.Visible then
			closeModal()
		end
	elseif input.KeyCode == Enum.KeyCode.M then
		if inMainMenu then enterGameplay() else openMainMenu() end
	end
end)

-- ===== 7. LIVE HUD & MENU DATA SYNCHRONIZATION =====

local function hasAffordableUpgrade(s)
	if not s then return false end
	local m = tonumber(s.money) or 0
	local f = s.factory or {}
	if f.packerNextCost and m >= f.packerNextCost then return true end
	if s.beltNextCost and m >= s.beltNextCost then return true end
	if s.nextLorryCost and m >= s.nextLorryCost then return true end
	if s.eggSpeedCost and m >= s.eggSpeedCost then return true end
	if s.walkNextCost and m >= s.walkNextCost then return true end
	if f.siloNextCost and m >= f.siloNextCost then return true end
	if f.cushionNextCost and m >= f.cushionNextCost then return true end
	if s.hubUpgradeCost and m >= s.hubUpgradeCost then return true end
	return false
end

local function updateLiveTimersOnly()
	if not snap then return end
	local sim = snap.sim or {}
	local d = snap.daily or {}
	local w = snap.world or {}
	local elapsed = math.max(0, math.floor(os.clock() - localClockAnchor))

	local chestRem = math.max(0, (tonumber(sim.chestRemaining) or 0) - elapsed)
	local spinRem = math.max(0, (tonumber(sim.spinCooldown) or 0) - elapsed)
	local freeSpin = (sim.freeSpinReady == true) or (spinRem <= 0)

	menuSpinChest.Update(freeSpin, sim.spinTickets or 0, chestRem)
	hudSpinChest.Update(freeSpin, sim.spinTickets or 0, chestRem)

	-- Speed Up button live badge
	local odRem = math.max(0, (tonumber(sim.overdriveRemaining) or 0) - elapsed)
	local odCd = math.max(0, (tonumber(sim.overdriveCooldown) or 0) - elapsed)
	if speedBadge and speedBadgeLbl and speedTitleLbl then
		speedBadge.Visible = true
		if odRem > 0 then
			speedBadge.BackgroundColor3 = C.GreenMid
			speedBadgeLbl.Text = odRem .. "s"
			speedTitleLbl.Text = "1.75X ON\n[⚡]"
		elseif odCd > 0 then
			speedBadge.BackgroundColor3 = C.PurpleMid
			speedBadgeLbl.Text = "15💎"
			speedTitleLbl.Text = "CD " .. odCd .. "s\n[⚡]"
		else
			speedBadge.BackgroundColor3 = C.GoldMid
			speedBadgeLbl.Text = "FREE"
			speedTitleLbl.Text = "SPEED UP\n[⚡]"
		end
	end

	-- Active Event / Boost Banner (Bottom-Right above Utility Tray, Image 2!)
	local boostMult = tonumber(d.boostMult) or 1
	local boostRem = math.max(0, (tonumber(d.boostRemaining) or 0) - elapsed)
	local fe = w.funEvent
	activeEventAction = nil

	if w.foxActive then
		eventBanner.Visible = true
		eventBanner.Text = "🦊 SNEAKY FOX! [CLICK CHASE]"
		activeEventAction = "chaseFox"
	elseif w.balloonActive then
		eventBanner.Visible = true
		eventBanner.Text = "🎈 LUCKY BALLOON! [POP +1 EGG]"
		activeEventAction = "popBalloon"
	elseif fe and (w.skyEggsLeft or 0) > 0 then
		eventBanner.Visible = true
		eventBanner.Text = string.upper(fe.title) .. " [CATCH " .. w.skyEggsLeft .. "]"
		activeEventAction = "catchSkyEgg"
	elseif odRem > 0 then
		eventBanner.Visible = true
		eventBanner.Text = string.format("EVENT: X1.75 SPEED (%02d:%02d)", math.floor(odRem / 60), odRem % 60)
	elseif boostMult > 1 and boostRem > 0 then
		eventBanner.Visible = true
		eventBanner.Text = string.format("EVENT: X%d BOOST (%02d:%02d)", boostMult, math.floor(boostRem / 60), boostRem % 60)
	elseif fe then
		local fRem = math.max(0, (tonumber(fe.timeLeft) or 0) - elapsed)
		eventBanner.Visible = true
		eventBanner.Text = string.format("EVENT: %s (%02d:%02d)", string.upper(fe.title), math.floor(fRem / 60), fRem % 60)
	else
		eventBanner.Visible = false
	end
end

refreshAllUI = function()
	if not snap then return end
	local sim = snap.sim or {}
	local f = snap.factory or {}
	local w = snap.world or {}
	local d = snap.daily or {}
	local perks = sim.gemPerks or {}
	local ownedPasses = snap.ownedPasses or {}

	-- 1. Top Bar: Profile + 3 Currencies
	local isVIP = (perks.VIPCrown == true) or (ownedPasses.VIP_2X == true) or (ownedPasses.VIP_Bundle == true)
	profileWidget.Update(sim.level or 1, sim.xp or 0, sim.xpMax or 100, isVIP)
	currencyWidget.Update(snap.money or 0, sim.gems or 0, snap.goldenYolks or 0)

	-- 2. Quests Widgets (Main Menu & In-Game HUD)
	local qList = (snap.quests and snap.quests.quests) or {}
	menuQuests.Update(qList)
	hudQuests.Update(qList)

	-- 3. Egg Counter / Egg Collection Cards
	local stored = sim.storedWeight or (snap.lorryLoadedWeight or 0)
	local maxCap = sim.maxCapacity or (snap.lorryCapacity or 220)
	menuEggCounter.Update(stored, maxCap, FormatNumber.fmt)
	hudEggCollection.Update(stored, maxCap, FormatNumber.fmt)

	-- 4. Main Menu Daily Badge
	if menuDailyBadge and menuDailyBadgeTxt then
		menuDailyBadge.Visible = (d.canClaim == true)
		menuDailyBadgeTxt.Text = "NEW!"
	end

	-- 5. In-Game Left Sidebar Badges (Pets X/Y & Upgrades NEW)
	if petsBadge and petsBadgeLbl then
		petsBadge.Visible = true
		local mCount = (tonumber(sim.mutantCount) or 0) + (f.guardDog and 1 or 0)
		local mSlots = tonumber(sim.mutantSlots) or 6
		petsBadgeLbl.Text = tostring(mCount) .. "/" .. tostring(mSlots)
	end
	if upgBadge and upgBadgeLbl then
		upgBadge.Visible = hasAffordableUpgrade(snap)
		upgBadgeLbl.Text = "NEW"
	end

	-- 6. Top-Center Market Surge Badge
	local m = w.market
	if m then
		topMarketPill.Visible = true
		topMarketPill.Text = string.format("X%.2g %s", tonumber(m.mult) or 1.15, string.upper(m.id == "Normal" and "EVENT!" or m.title))
	else
		topMarketPill.Visible = false
	end

	-- 7. Bottom-Left AUTO-COLLECT Switch
	local autoOn = (sim.autoCollect ~= false)
	TweenService:Create(switchKnob, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
		Position = autoOn and UDim2.new(1, -34, 0.5, 0) or UDim2.new(0, 38, 0.5, 0),
		BackgroundColor3 = autoOn and C.GreenMid or C.DisabledBg,
	}):Play()
	autoLbl.Text = autoOn and "AUTO-COLLECT" or "AUTO: OFF"

	-- 8. Bottom FACTORY MANAGEMENT Telemetry Card
	fmProdLbl.Text = string.format("PRODUCTION: %s/sec  ($%s/s)", tostring(sim.eggsPerSec or 0), FormatNumber.fmt(sim.coinsPerSec or 0))
	if snap.lorryIsAway then
		fmTruckBtn.Text = 'DELIVERY TRUCK: <font color="#FFD147">DELIVERING...</font>'
	elseif (snap.lorryLoadedWeight or 0) > 0 then
		fmTruckBtn.Text = string.format('DELIVERY TRUCK: <font color="#70EE58">READY! (%s) [SEND]</font>', FormatNumber.fmtWeight(snap.lorryLoadedWeight or 0))
	else
		fmTruckBtn.Text = 'DELIVERY TRUCK: <font color="#8CC8FF">LOADING EGGS...</font>'
	end
	fmCapLbl.Text = string.format("CAPACITY: %s / %s", UITheme.FormatComma(stored, FormatNumber.fmt), UITheme.FormatComma(maxCap, FormatNumber.fmt))

	-- 9. Feed Chickens Live Status Badge
	if feedBadge and feedBadgeLbl then
		feedBadge.Visible = true
		if f.autoFeeder or f.isFed then
			feedBadge.BackgroundColor3 = C.GreenMid
			feedBadgeLbl.Text = f.autoFeeder and "AUTO" or "FED"
		else
			feedBadge.BackgroundColor3 = C.RedMid
			feedBadgeLbl.Text = "FEED!"
		end
	end

	-- 10. Timers & Open Modal Smart Refresh
	updateLiveTimersOnly()

	if activeModal and modalWindow.Visible and MODAL_RENDERERS[activeModal] then
		local sig = computeModalSig()
		if sig ~= lastModalSig then
			lastModalSig = sig
			modalCtx.Snap = snap
			local ok, err = pcall(MODAL_RENDERERS[activeModal], modalCtx)
			if not ok then warn("[UIHandler] live modal refresh error:", activeModal, err) end
		end
	end
end

-- ===== Remote Connections & Smooth 1s Client Countdown Loop =====

RE_DataUpdate.OnClientEvent:Connect(function(newSnap)
	if type(newSnap) == "table" then
		snap = newSnap
		localClockAnchor = os.clock()
		refreshAllUI()
	end
end)

RE_Notify.OnClientEvent:Connect(function(kind, msg)
	showToast(kind, msg)
end)

RE_Popup.OnClientEvent:Connect(function(kind, text)
	UIComponents.SpawnFloatingPopup(popupLayer, kind, text)
end)

task.spawn(function()
	for _ = 1, 15 do
		local ok, res = pcall(function()
			return remotes:WaitForChild("RF_GetData"):InvokeServer()
		end)
		if ok and type(res) == "table" then
			snap = res
			localClockAnchor = os.clock()
			refreshAllUI()
			break
		end
		task.wait(0.4)
	end

	while true do
		task.wait(1.0)
		updateLiveTimersOnly()
	end
end)

