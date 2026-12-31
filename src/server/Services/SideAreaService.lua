-- SideAreaService.lua
-- V8 MASTER: Central Town Market Square beside Town Boulevard (X = -205, Z = 140)
-- shared by all 4 Farm Plots!
-- Fixes:
--  1. Locked statues now properly start Stone Grey (only turn Gold when unlocked!).
--  2. ShopNPC Model properly parented (no memory leak).
--  3. Hosts 3D Live Market Surge LED Board (#11), Wholesale Contract Board (#10),
--     Rebirth Research Lab & Shrine (#15), and Statue Park.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local PlotData = require(ReplicatedStorage.Modules.PlotData)

local SideAreaService = {}

local built = false
local statueModels = {}
local confirmAt = {}
local marketBoardLabel = nil

local GREY_STONE = Color3.fromRGB(140, 138, 132)
local GOLD_METAL = Color3.fromRGB(232, 190, 70)

local STATUE_MILESTONES = {
	{ Name = "Chicken Statue", Kind = "Chicken", Zone = "Coop",       Desc = "Start the farm" },
	{ Name = "Duck Statue",    Kind = "Duck",    Zone = "DuckPond",   Desc = "Unlock Duck Pond" },
	{ Name = "Croc Statue",    Kind = "Croc",    Zone = "CrocPit",    Desc = "Unlock Croc Pit" },
	{ Name = "Dragon Statue",  Kind = "Dragon",  Zone = "DragonLair", Desc = "Unlock Dragon Lair" },
	{ Name = "Python Statue",  Kind = "Python",  Zone = "PythonPit",  Desc = "Unlock Python Pit" },
}

local function makePart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

local function addSign(parent, size, cframe, text, textSize)
	local sign = makePart({ Name = "Sign", Size = size, Color = Color3.fromRGB(255, 248, 231), CanCollide = false, CFrame = cframe }, parent)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Label"
	bb.Size = UDim2.new(0, 220, 0, 48)
	bb.StudsOffset = Vector3.new(0, size.Y / 2 + 1.4, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 160
	bb.Parent = sign
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = textSize or 16
	lbl.TextColor3 = Color3.fromRGB(44, 24, 16)
	lbl.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextStrokeTransparency = 0.25
	lbl.TextWrapped = true
	lbl.Text = text
	lbl.Parent = bb
	return sign, lbl
end

local function buildStatue(kind, x, z)
	local m = Instance.new("Model")
	m.Name = "Statue_" .. kind
	local DARK = Color3.fromRGB(90, 80, 60)

	makePart({ Name = "Pedestal", Size = Vector3.new(6, 1.2, 6), Color = Color3.fromRGB(160, 155, 145), Material = Enum.Material.Concrete, CFrame = CFrame.new(x, 0.6, z) }, m)
	makePart({ Name = "PedestalTop", Size = Vector3.new(6.6, 0.3, 6.6), Color = DARK, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 1.35, z) }, m)

	-- V8 FIX: Start in GREY_STONE with unlocked=false so locked statues are never falsely gold!
	if kind == "Chicken" then
		makePart({ Name = "StatueBody", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 1.8, 2.6), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 3.2, z) }, m)
		makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.0, 1.0, 1.0), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 4.8, z - 1.3) }, m)
		makePart({ Name = "Beak", Size = Vector3.new(0.35, 0.3, 0.6), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 4.75, z - 1.9) }, m)
	elseif kind == "Duck" then
		makePart({ Name = "StatueBody", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 1.7, 3.0), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 3.2, z) }, m)
		makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 4.7, z - 1.7) }, m)
		makePart({ Name = "Bill", Size = Vector3.new(0.7, 0.25, 0.8), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 4.55, z - 2.5) }, m)
	elseif kind == "Croc" then
		makePart({ Name = "StatueBody", Size = Vector3.new(2.2, 1.6, 5.2), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 3.1, z) }, m)
		makePart({ Name = "Snout", Size = Vector3.new(1.6, 1.0, 2.2), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 3.0, z - 3.5) }, m)
		for _, e in ipairs({ -1.4, 1.4 }) do
			makePart({ Name = "Leg", Size = Vector3.new(0.6, 1.2, 0.6), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x + e, 1.9, z + 1) }, m)
		end
	elseif kind == "Python" then
		makePart({ Name = "StatueBody", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 3.8, 3.8), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 2.1, z) * CFrame.Angles(0, 0, math.rad(90)) }, m)
		makePart({ Name = "Coil", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.1, 2.6, 2.6), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 3.2, z) * CFrame.Angles(0, 0, math.rad(90)) }, m)
		makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.1, 1.8), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 4.6, z - 0.6) }, m)
	else
		makePart({ Name = "StatueBody", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 2.6, 4.4), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 4.0, z) }, m)
		makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.5, 1.2, 2.0), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x, 6.2, z - 2.4) }, m)
		for _, e in ipairs({ -1, 1 }) do
			makePart({ Name = "Wing", Size = Vector3.new(2.6, 0.35, 3.0), Color = GREY_STONE, Material = Enum.Material.Slate, CFrame = CFrame.new(x + e * 3.0, 5.2, z) * CFrame.Angles(0, 0, math.rad(e * 25)) }, m)
		end
	end
	return m
end

local function buildSideArea()
	if built then return end
	built = true

	local center = PlotData.TownPlazaCenter
	local cx, cz = center.X, center.Z

	local model = Instance.new("Model")
	model.Name = "SideArea"

	-- Town Square Stone Plaza beside Town Boulevard
	makePart({ Name = "Plaza", Size = Vector3.new(110, 0.4, 150), Color = Color3.fromRGB(205, 196, 178), Material = Enum.Material.Cobblestone, CFrame = CFrame.new(cx, 0.2, cz) }, model)

	-- 1. Statue Park along the west edge
	for i, def in ipairs(STATUE_MILESTONES) do
		local x = cx - 36
		local z = cz - 52 + (i - 1) * 26
		local m = buildStatue(def.Kind, x, z)
		m.Parent = model
		local _, lbl = addSign(model, Vector3.new(4.5, 0.4, 0.3), CFrame.new(x + 4.2, 1.6, z), def.Name .. "\n" .. def.Desc, 14)
		table.insert(statueModels, { def = def, model = m, label = lbl, unlocked = false })
	end

	-- 2. Rebirth Shrine & Research Lab Pavilion (center)
	local sx, sz = cx, cz
	makePart({ Name = "ShrineBase", Size = Vector3.new(16, 0.6, 16), Color = Color3.fromRGB(150, 145, 140), Material = Enum.Material.Slate, CFrame = CFrame.new(sx, 0.5, sz) }, model)
	local altar = makePart({ Name = "Altar", Size = Vector3.new(4.4, 3.4, 4.4), Color = Color3.fromRGB(120, 30, 135), Material = Enum.Material.Marble, CFrame = CFrame.new(sx, 2.3, sz) }, model)
	makePart({ Name = "AltarGlow", Size = Vector3.new(4.8, 0.4, 4.8), Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Neon, CanCollide = false, CFrame = CFrame.new(sx, 4.1, sz) }, model)
	for _, e in ipairs({ -5.2, 5.2 }) do
		makePart({ Name = "Pillar", Size = Vector3.new(1.5, 6.5, 1.5), Color = Color3.fromRGB(150, 145, 140), Material = Enum.Material.Slate, CFrame = CFrame.new(sx, 3.6, sz + e) }, model)
		makePart({ Name = "PillarLight", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), Color = Color3.fromRGB(255, 210, 80), Material = Enum.Material.Neon, CanCollide = false, CFrame = CFrame.new(sx, 7.2, sz + e) }, model)
	end
	addSign(model, Vector3.new(6, 0.4, 0.3), CFrame.new(sx + 5, 5.2, sz), "REBIRTH & RESEARCH LAB\nStep here or open Lab UI", 15)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Rebirth & Research Shrine"
	prompt.ActionText = "Rebirth (+Golden Yolks)"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = altar

	-- 3. Wholesale Contract Board & Market Surge LED Tower (east facing Boulevard)
	local bx, bz = cx + 32, cz - 34
	makePart({ Name = "TickerTowerPost", Size = Vector3.new(1.4, 10, 1.4), Color = Color3.fromRGB(55, 58, 66), Material = Enum.Material.Metal, CFrame = CFrame.new(bx, 5.2, bz) }, model)
	local led = makePart({ Name = "MarketSurgeLED", Size = Vector3.new(1.0, 5.5, 18), Color = Color3.fromRGB(22, 26, 34), CFrame = CFrame.new(bx + 0.4, 10.5, bz) }, model)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Right
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 28
	sg.Parent = led
	marketBoardLabel = Instance.new("TextLabel")
	marketBoardLabel.Size = UDim2.new(1, -16, 1, -12)
	marketBoardLabel.Position = UDim2.new(0, 8, 0, 6)
	marketBoardLabel.BackgroundTransparency = 1
	marketBoardLabel.Font = Enum.Font.GothamBold
	marketBoardLabel.TextSize = 26
	marketBoardLabel.TextColor3 = Color3.fromRGB(110, 255, 145)
	marketBoardLabel.TextWrapped = true
	marketBoardLabel.Text = "EGG MARKET TICKER\nSteady Farm Market (+15%)"
	marketBoardLabel.Parent = sg

	-- Wholesale Contract Board
	local cbx, cbz = cx + 32, cz + 30
	makePart({ Name = "ContractRoof", Size = Vector3.new(4, 0.5, 11), Color = Color3.fromRGB(150, 55, 45), CFrame = CFrame.new(cbx, 7.2, cbz) }, model)
	makePart({ Name = "ContractBoard", Size = Vector3.new(0.8, 5, 9.5), Color = Color3.fromRGB(115, 72, 34), Material = Enum.Material.Wood, CFrame = CFrame.new(cbx, 4.4, cbz) }, model)
	addSign(model, Vector3.new(0.4, 1.5, 7), CFrame.new(cbx + 0.6, 5.2, cbz), "WHOLESALE CONTRACTS\nDeliver orders for 3x Cash + Golden Yolks!", 15)

	-- 4. Town Merchant NPC (properly parented!)
	local nx, nz = cx + 22, cz
	local npc = Instance.new("Model")
	npc.Name = "ShopNPC"
	makePart({ Name = "Torso", Size = Vector3.new(1.6, 2.2, 0.9), Color = Color3.fromRGB(90, 125, 200), CFrame = CFrame.new(nx, 2.2, nz) }, npc)
	makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), Color = Color3.fromRGB(255, 214, 170), CFrame = CFrame.new(nx, 3.9, nz) }, npc)
	makePart({ Name = "Legs", Size = Vector3.new(1.4, 1.6, 0.8), Color = Color3.fromRGB(60, 62, 70), CFrame = CFrame.new(nx, 0.8, nz) }, npc)
	makePart({ Name = "Cap", Size = Vector3.new(1.2, 0.35, 1.2), Color = Color3.fromRGB(220, 170, 60), CFrame = CFrame.new(nx, 4.55, nz) }, npc)
	npc.Parent = model
	addSign(model, Vector3.new(0.4, 1.8, 3.6), CFrame.new(nx, 5.3, nz), "TOWN MAYOR\nWelcome to Egg Valley!", 14)

	model.Parent = Workspace

	prompt.Triggered:Connect(function(player)
		local EconomyService = require(ServerScriptService.Services.EconomyService)
		local AnimalService = require(ServerScriptService.Services.AnimalService)
		local data = AnimalService.playerData[player]
		if not data then return end
		local last = confirmAt[player]
		if last and (os.clock() - last) <= 6 then
			confirmAt[player] = nil
			local ok, err = EconomyService.DoRebirth(player)
			if not ok and err then
				EconomyService.Notify(player, "error", err)
			end
		else
			confirmAt[player] = os.clock()
			local req = GameConfig.GetRebirthRequirement(data.rebirthCount)
			local yolks = GameConfig.GetRebirthYolkReward(data.rebirthCount, data.totalEarned)
			local msg
			if data.totalEarned >= req then
				msg = "Trigger again within 6s to REBIRTH (+" .. yolks .. " Golden Yolks & x" .. FormatNumber.fmt(GameConfig.GetRebirthMultiplier(data.rebirthCount + 1)) .. " mult)"
			else
				msg = "Need $" .. FormatNumber.fmt(req) .. " total earned to rebirth"
			end
			EconomyService.Notify(player, "rebirth", msg)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		confirmAt[player] = nil
	end)
end

function SideAreaService.SetMarketTickerText(text)
	if marketBoardLabel then
		marketBoardLabel.Text = text
	end
end

local function refreshStatues()
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	local anyUnlocked = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local data = AnimalService.playerData[player]
		if data and data.zonesUnlocked then
			for _, def in ipairs(STATUE_MILESTONES) do
				if data.zonesUnlocked[def.Zone] then
					anyUnlocked[def.Zone] = true
				end
			end
		end
	end
	for _, s in ipairs(statueModels) do
		local unlocked = anyUnlocked[s.def.Zone] == true
		if s.unlocked ~= unlocked then
			s.unlocked = unlocked
			for _, p in ipairs(s.model:GetDescendants()) do
				if p:IsA("BasePart") and p.Name ~= "Pedestal" and p.Name ~= "PedestalTop" then
					p.Color = unlocked and GOLD_METAL or GREY_STONE
					p.Material = unlocked and Enum.Material.Metal or Enum.Material.Slate
				end
			end
			if s.label then
				s.label.Text = s.def.Name .. "\n" .. (unlocked and "[ UNLOCKED ]" or s.def.Desc)
			end
		end
	end
end

function SideAreaService.Init()
	buildSideArea()
	refreshStatues()
	task.spawn(function()
		while true do
			task.wait(5)
			pcall(refreshStatues)
		end
	end)
end

return SideAreaService
