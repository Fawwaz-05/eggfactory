-- LorryService.lua
-- V6 MASTER: a FLEET of 1-5 lorries parked at the LORRY HUB (the old EGG
-- HUB building). Every lorry has its own dock slot, loads eggs through its
-- REAR door from the hub belt network, departs and gets paid on its own.
-- Hub tier (1-10) adds lorries and boosts speed/capacity; a separate
-- lorry speed tier (0-10) speeds up driving and the idle auto-depart timer.
-- V5 behaviour kept: weight-based capacity, 5 visual phases, bulk counter
-- mode, manual DEPART, watchdog ForceReturn.
-- V6 MASTER auto-depart: full OR idle 12s with load OR belt queue full.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local LorryData = require(ReplicatedStorage.Modules.LorryData)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local HubData = require(ReplicatedStorage.Modules.HubData)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)
local TrayManager = require(ReplicatedStorage.Modules.TrayManager)
local HubService = require(ServerScriptService.Services.HubService)

local LorryService = {}

local fleetState = {}  -- [player] = fleet st

local creditMoney = nil
function LorryService.SetMoneyCallback(fn) creditMoney = fn end

local onReturned = nil
function LorryService.SetReturnCallback(fn) onReturned = fn end

local onPayout = nil
function LorryService.SetPayoutCallback(fn) onPayout = fn end

local onPhaseChange = nil
function LorryService.SetPhaseCallback(fn) onPhaseChange = fn end

local onStatEvent = nil
function LorryService.SetStatCallback(fn) onStatEvent = fn end

local TIER_COLORS = {
	Color3.fromRGB(205, 55, 55), Color3.fromRGB(225, 130, 40), Color3.fromRGB(230, 195, 50),
	Color3.fromRGB(85, 175, 80), Color3.fromRGB(65, 145, 225), Color3.fromRGB(150, 90, 220),
	Color3.fromRGB(85, 200, 210), Color3.fromRGB(240, 240, 245),
}

local PHASE_COLORS = {
	Color3.fromRGB(225, 130, 40), -- 1 open tray
	Color3.fromRGB(65, 145, 225), -- 2 container 1 deck
	Color3.fromRGB(85, 175, 80),  -- 3 container 2 decks
	Color3.fromRGB(205, 55, 55),  -- 4 road train
	Color3.fromRGB(150, 90, 220), -- 5 mega road train
}

-- ===== V8: per-plot Egg Market at the west end of each plot's road =====

local PlotService = require(ServerScriptService.Services.PlotService)
local MARKET_DOOR_X = ZoneData.Dock.RoadEndX + 6.5
local plotMarkets = {} -- [plotIndex] = { door, closedCF, openCF }

local function ensureMarket(player)
	PlotService.Init()
	local idx = PlotService.GetPlotIndex(player)
	if plotMarkets[idx] and plotMarkets[idx].door and plotMarkets[idx].door.Parent then
		return plotMarkets[idx]
	end
	local pf = PlotService.GetPlotFolder(player)
	local zOff = PlotService.GetPlotZ(player)
	local roadTopY = 0.5

	local model = Instance.new("Model")
	model.Name = "EggMarket"
	local function mp(props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = true
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in pairs(props) do p[k] = v end
		p.Parent = model
		return p
	end

	local depth, width, height = 9, 17, 10.5
	local fx, cz = MARKET_DOOR_X, ZoneData.Dock.CrossRoadZ + zOff
	local body = Color3.fromRGB(240, 234, 218)
	local trim = Color3.fromRGB(150, 55, 45)

	mp({ Name = "MarketFloor", Size = Vector3.new(depth + 2, 0.4, width + 2), Color = Color3.fromRGB(105, 105, 115), CFrame = CFrame.new(fx - depth / 2, roadTopY - 0.2, cz) })
	mp({ Name = "MarketBack", Size = Vector3.new(0.8, height, width), Color = body, CFrame = CFrame.new(fx - depth, roadTopY + height / 2, cz) })
	mp({ Name = "MarketSideN", Size = Vector3.new(depth, height, 0.8), Color = body, CFrame = CFrame.new(fx - depth / 2, roadTopY + height / 2, cz - width / 2) })
	mp({ Name = "MarketSideS", Size = Vector3.new(depth, height, 0.8), Color = body, CFrame = CFrame.new(fx - depth / 2, roadTopY + height / 2, cz + width / 2) })
	mp({ Name = "MarketRoof", Size = Vector3.new(depth + 1, 0.8, width + 1), Color = trim, CFrame = CFrame.new(fx - depth / 2, roadTopY + height + 0.4, cz) })

	local doorW, doorH = 7, 8
	local sideW = (width - doorW) / 2
	mp({ Name = "MarketFrontN", Size = Vector3.new(0.8, height, sideW), Color = body, CFrame = CFrame.new(fx, roadTopY + height / 2, cz - doorW / 2 - sideW / 2) })
	mp({ Name = "MarketFrontS", Size = Vector3.new(0.8, height, sideW), Color = body, CFrame = CFrame.new(fx, roadTopY + height / 2, cz + doorW / 2 + sideW / 2) })
	mp({ Name = "MarketFrontTop", Size = Vector3.new(0.8, height - doorH, doorW), Color = body, CFrame = CFrame.new(fx, roadTopY + doorH + (height - doorH) / 2, cz) })

	local door = mp({
		Name = "MarketDoor",
		Size = Vector3.new(0.4, doorH - 0.2, doorW),
		Color = Color3.fromRGB(120, 70, 35),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(fx, roadTopY + doorH / 2, cz),
	})
	local closedCF = door.CFrame
	local hinge = CFrame.new(fx, roadTopY + doorH / 2, cz - doorW / 2)
	local openCF = hinge * CFrame.Angles(0, math.rad(38), 0) * CFrame.new(0, 0, doorW / 2)

	local sign = mp({ Name = "MarketSign", Size = Vector3.new(0.4, 2.2, 10), Color = Color3.fromRGB(255, 248, 231), CanCollide = false, CFrame = CFrame.new(fx + 0.7, roadTopY + height - 1.3, cz) })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.Parent = sign
	local sl = Instance.new("TextLabel")
	sl.Size = UDim2.new(1, 0, 1, 0)
	sl.BackgroundTransparency = 1
	sl.Font = Enum.Font.GothamBold
	sl.TextSize = 34
	sl.TextColor3 = Color3.fromRGB(44, 24, 16)
	sl.Text = "EGG MARKET"
	sl.Parent = sg

	mp({ Name = "MarketLight", Size = Vector3.new(0.3, 0.3, doorW - 0.5), Color = Color3.fromRGB(255, 220, 120), Material = Enum.Material.Neon, CanCollide = false, CFrame = CFrame.new(fx + 0.55, roadTopY + doorH + 0.4, cz) })
	model.Parent = pf
	plotMarkets[idx] = { door = door, closedCF = closedCF, openCF = openCF }
	return plotMarkets[idx]
end

local function setMarketDoor(player, open)
	local m = plotMarkets[PlotService.GetPlotIndex(player)]
	if not m or not m.door or not m.door.Parent then return end
	local target = open and m.openCF or m.closedCF
	TweenService:Create(m.door, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = target }):Play()
end

-- ===== Lorry models =====

local buildTrayLorry -- forward declarations (both builders are defined below)
local buildContainerLorry
local buildTrayLorryMesh
local buildContainerLorryMesh

local function buildLorryModel(level)
	local lorryT = ServerStorage:FindFirstChild("LorryTemplates")
	local cabTemplate = lorryT and lorryT:FindFirstChild("LorryCab")
	local containerTemplate = lorryT and lorryT:FindFirstChild("CargoContainer")
	local phase = LorryData.GetPhase(level)
	if phase >= 2 then
		if cabTemplate and containerTemplate
			and cabTemplate:FindFirstChild("CabBody")
			and containerTemplate:FindFirstChild("ContainerBody") then
				return buildContainerLorryMesh(level, phase, cabTemplate, containerTemplate)
			end
			return buildContainerLorry(level, phase)
	end
	local scale = 1 + (level - 1) * 0.02
	local color = TIER_COLORS[math.clamp(level, 1, #TIER_COLORS)]
	local cap = LorryData.GetCapacity(level)
	local dims = TrayManager.GetDimensions(cap)
	if cabTemplate and cabTemplate:FindFirstChild("CabBody") then
		return buildTrayLorryMesh(level, scale, color, cap, dims, cabTemplate)
	end
	return buildTrayLorry(level, scale, color, cap, dims)
end

-- Phase 1: the open-tray lorry with a wooden tailgate rear door.
buildTrayLorry = function(level, scale, color, cap, dims)
	local model = Instance.new("Model")
	model.Name = "Lorry_L" .. level

	local function newPart(props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in pairs(props) do p[k] = v end
		p.Parent = model
		return p
	end

	local wheelRadius = 0.72 * scale
	local chassisY = 0.78 * scale
	local bedW = dims.width + 0.6
	local bedD = dims.depth + 0.6
	local bedH = 0.45
	local bedZ = 2.0

	local cabW = math.max(4.0, dims.width * 0.55)
	local cabH = 2.8 * scale
	local cabD = 2.4 * scale
	local hoodD = 1.6 * scale
	local hoodH = 1.6 * scale
	local cabZ = bedZ - bedD / 2 - cabD / 2 - 0.35
	local hoodZ = cabZ - cabD / 2 - hoodD / 2 + 0.05

	for _, xSide in ipairs({ -bedW * 0.32, bedW * 0.32 }) do
		newPart({
			Name = "ChassisRail",
			Size = Vector3.new(0.35, 0.35, bedD + cabD + hoodD),
			Color = Color3.fromRGB(40, 42, 48),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(xSide, chassisY - 0.12, (bedZ + hoodZ) / 2),
		})
	end
	local flatbed = newPart({
		Name = "Flatbed",
		Size = Vector3.new(bedW, bedH, bedD),
		Color = Color3.fromRGB(68, 72, 80),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY + bedH / 2, bedZ),
	})
	newPart({
		Name = "RearBumper",
		Size = Vector3.new(bedW - 0.4, 0.32, 0.3),
		Color = Color3.fromRGB(50, 52, 58),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY - 0.08, bedZ + bedD / 2 + 0.1),
	})
	for _, xSide in ipairs({ -bedW * 0.38, bedW * 0.38 }) do
		newPart({
			Name = "Taillight",
			Size = Vector3.new(0.55, 0.22, 0.12),
			Color = Color3.fromRGB(235, 45, 45),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(xSide, chassisY + 0.12, bedZ + bedD / 2 + 0.04),
		})
	end

	newPart({ Name = "Cab", Size = Vector3.new(cabW, cabH, cabD), Color = color, CFrame = CFrame.new(0, chassisY + cabH / 2, cabZ) })
	newPart({ Name = "EngineHood", Size = Vector3.new(cabW * 0.9, hoodH, hoodD), Color = color, CFrame = CFrame.new(0, chassisY + hoodH / 2, hoodZ) })
	local frontZ = hoodZ - hoodD / 2
	newPart({
		Name = "Grille",
		Size = Vector3.new(cabW * 0.56, hoodH * 0.65, 0.16),
		Color = Color3.fromRGB(195, 200, 210),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY + hoodH * 0.52, frontZ - 0.04),
	})
	for i = -1, 1 do
		newPart({
			Name = "GrilleSlat",
			Size = Vector3.new(cabW * 0.48, 0.1, 0.2),
			Color = Color3.fromRGB(55, 58, 65),
			CFrame = CFrame.new(0, chassisY + hoodH * 0.52 + i * 0.24 * scale, frontZ - 0.05),
		})
	end
	newPart({
		Name = "FrontBumper",
		Size = Vector3.new(cabW + 0.3, 0.4 * scale, 0.45),
		Color = Color3.fromRGB(185, 190, 200),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY + 0.08, frontZ - 0.18),
	})
	for _, xSide in ipairs({ -cabW * 0.36, cabW * 0.36 }) do
		newPart({
			Name = "Headlight",
			Size = Vector3.new(0.45, 0.32, 0.14),
			Color = Color3.fromRGB(255, 245, 185),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(xSide, chassisY + 0.55 * scale, frontZ - 0.05),
		})
	end
	newPart({
		Name = "Windshield",
		Size = Vector3.new(cabW * 0.84, cabH * 0.38, 0.14),
		Color = Color3.fromRGB(130, 195, 230),
		Material = Enum.Material.Glass,
		Transparency = 0.2,
		CFrame = CFrame.new(0, chassisY + cabH * 0.72, cabZ - cabD / 2 - 0.04),
	})
	for _, xSign in ipairs({ -1, 1 }) do
		newPart({
			Name = "SideWindow",
			Size = Vector3.new(0.12, cabH * 0.36, cabD * 0.65),
			Color = Color3.fromRGB(130, 195, 230),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			CFrame = CFrame.new(xSign * (cabW / 2 + 0.02), chassisY + cabH * 0.72, cabZ),
		})
		newPart({
			Name = "Mirror",
			Size = Vector3.new(0.14, 0.55 * scale, 0.28),
			Color = Color3.fromRGB(45, 48, 54),
			CFrame = CFrame.new(xSign * (cabW / 2 + 0.32), chassisY + cabH * 0.65, cabZ - cabD * 0.32),
		})
		newPart({
			Name = "ExhaustStack",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(cabH * 0.95, 0.26, 0.26),
			Color = Color3.fromRGB(200, 205, 215),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(xSign * (cabW / 2 - 0.25), chassisY + cabH * 0.65, cabZ + cabD / 2 + 0.16) * CFrame.Angles(0, 0, math.rad(90)),
		})
	end
	newPart({
		Name = "Beacon",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.28, 0.45, 0.45),
		Color = Color3.fromRGB(255, 175, 30),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, chassisY + cabH + 0.14, cabZ) * CFrame.Angles(0, 0, math.rad(90)),
	})

	local root = newPart({ Name = "Root", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, 2, 0) })
	model.PrimaryPart = root

	TrayManager.CreateTray(model, cap, flatbed)

	-- V6: wooden tailgate across the rear of the tray bed (the rear door).
	local gateH = 1.05
	local gateZ = bedZ + bedD / 2 + 0.14
	local tailgate = newPart({
		Name = "Tailgate",
		Size = Vector3.new(bedW - 0.4, gateH, 0.14),
		Color = Color3.fromRGB(115, 72, 34),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(0, chassisY + bedH + gateH / 2 + 0.1, gateZ),
	})

	local frontWX = cabW / 2 + 0.18
	local rearWX = bedW / 2 + 0.1
	local wheelPositions = {
		Vector3.new(-frontWX, wheelRadius, hoodZ),
		Vector3.new(frontWX, wheelRadius, hoodZ),
		Vector3.new(-rearWX, wheelRadius, bedZ - bedD * 0.28),
		Vector3.new(rearWX, wheelRadius, bedZ - bedD * 0.28),
		Vector3.new(-rearWX, wheelRadius, bedZ + bedD * 0.32),
		Vector3.new(rearWX, wheelRadius, bedZ + bedD * 0.32),
	}

	local wheelModels = {}
	local wheelSize = Vector3.new(0.5 * scale, wheelRadius * 2, wheelRadius * 2)
	local rimSize = Vector3.new(0.56 * scale, wheelRadius * 1.15, wheelRadius * 1.15)
	for i, wp in ipairs(wheelPositions) do
		local tire = newPart({ Name = "Wheel" .. i, Shape = Enum.PartType.Cylinder, Size = wheelSize, Color = Color3.fromRGB(28, 28, 32), CFrame = CFrame.new(wp) })
		local rim = newPart({ Name = "Hubcap" .. i, Shape = Enum.PartType.Cylinder, Size = rimSize, Color = Color3.fromRGB(195, 200, 210), Material = Enum.Material.Metal, CFrame = CFrame.new(wp) })
		local spoke = newPart({ Name = "Spoke" .. i, Size = Vector3.new(0.6 * scale, wheelRadius * 1.05, 0.16 * scale), Color = Color3.fromRGB(70, 74, 82), CFrame = CFrame.new(wp) })
		table.insert(wheelModels, { tire = tire, rim = rim, spoke = spoke })
	end

	local bbCF = model:GetBoundingBox()
	root.CFrame = CFrame.new(bbCF.Position)
	model:SetAttribute("TrayCenterLocalZ", bedZ - bbCF.Position.Z)
	model:SetAttribute("BulkDoorOffset", Vector3.new(
		-bbCF.Position.X,
		(chassisY + bedH + 0.8) - bbCF.Position.Y,
		(gateZ + 0.9) - bbCF.Position.Z
	))
	model:SetAttribute("RearExtentZ", (gateZ + 0.35) - bbCF.Position.Z)

	local wheelJoints = {}
	for _, wm in ipairs(wheelModels) do
		wm.tire.Anchored = false
		wm.rim.Anchored = false
		wm.spoke.Anchored = false
		for _, sub in ipairs({ wm.rim, wm.spoke }) do
			local w = Instance.new("WeldConstraint")
			w.Part0 = wm.tire
			w.Part1 = sub
			w.Parent = sub
		end
		local m6 = Instance.new("Motor6D")
		m6.Name = "WheelJoint"
		m6.Part0 = root
		m6.Part1 = wm.tire
		m6.C0 = root.CFrame:ToObjectSpace(wm.tire.CFrame)
		m6.C1 = CFrame.new()
		m6.Parent = wm.tire
		table.insert(wheelJoints, { joint = m6, baseC0 = m6.C0 })
	end

	-- Tailgate door joint: hinged at its TOP edge so it swings up and outward.
	tailgate.Anchored = false
	local hingeCF = CFrame.new(0, chassisY + bedH + gateH + 0.1, gateZ)
	local dj = Instance.new("Motor6D")
	dj.Name = "DoorJoint"
	dj.Part0 = root
	dj.Part1 = tailgate
	dj.C0 = root.CFrame:ToObjectSpace(hingeCF)
	dj.C1 = CFrame.new(0, -gateH / 2, 0)
	dj.Parent = tailgate
	local doorJoint = { joint = dj, baseC0 = dj.C0, openRot = CFrame.Angles(-math.rad(85), 0, 0) }

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") and inst ~= root and not inst:FindFirstChildOfClass("Motor6D") and not inst:FindFirstChildOfClass("WeldConstraint") then
			inst.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = inst
			w.Parent = inst
		end
	end

	local anchor = newPart({
		Name = "BillboardAnchor",
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
		Anchored = false,
		CFrame = CFrame.new(0, chassisY + bedH + 1.0, bedZ),
	})
	local aw = Instance.new("WeldConstraint")
	aw.Part0 = root
	aw.Part1 = anchor
	aw.Parent = anchor

	local bb = Instance.new("BillboardGui")
	bb.Name = "ValuePreview"
	bb.Size = UDim2.new(0, 175, 0, 36)
	bb.StudsOffset = Vector3.new(0, 3.3, 0)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(120, 255, 140)
	label.TextStrokeTransparency = 0.4
	label.Text = "Loading..."
	label.Parent = bb

	return model, label, wheelJoints, doorJoint
end

-- Phase 2+: closed container lorries (bulk mode, no egg parts).
buildContainerLorry = function(level, phase)
	local color = PHASE_COLORS[phase] or PHASE_COLORS[2]
	local scale = 1.1 + (phase - 2) * 0.08
	local model = Instance.new("Model")
	model.Name = "Lorry_L" .. level

	local function newPart(props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in pairs(props) do p[k] = v end
		p.Parent = model
		return p
	end

	local wheelRadius = 0.8 * scale
	local chassisY = 0.95 * scale
	local contW, contH, contD = 6.2, 3.4, 7.4
	local segments = ({ [2] = 1, [3] = 1, [4] = 2, [5] = 3 })[phase] or 1
	local decks = (phase == 3) and 2 or 1
	local gap = 0.6
	local totalD = segments * contD + (segments - 1) * gap
	local bedZ0 = 0.4

	local cabW = math.max(4.2, contW * 0.72)
	local cabH = 3.0 * scale
	local cabD = 2.6 * scale
	local hoodD = 1.8 * scale
	local hoodH = 1.7 * scale
	local cabZ = bedZ0 - cabD / 2 - 0.35
	local hoodZ = cabZ - cabD / 2 - hoodD / 2 + 0.05
	local frontZ = hoodZ - hoodD / 2
	local rearZ = bedZ0 + totalD

	for _, xSide in ipairs({ -contW * 0.3, contW * 0.3 }) do
		newPart({
			Name = "ChassisRail",
			Size = Vector3.new(0.4, 0.4, totalD + cabD + hoodD),
			Color = Color3.fromRGB(40, 42, 48),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(xSide, chassisY - 0.15, (bedZ0 + hoodZ) / 2),
		})
	end
	newPart({
		Name = "Flatbed",
		Size = Vector3.new(contW + 0.8, 0.45, totalD + 0.4),
		Color = Color3.fromRGB(68, 72, 80),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY + 0.22, bedZ0 + totalD / 2),
	})

	newPart({ Name = "Cab", Size = Vector3.new(cabW, cabH, cabD), Color = color, CFrame = CFrame.new(0, chassisY + cabH / 2 + 0.2, cabZ) })
	newPart({ Name = "EngineHood", Size = Vector3.new(cabW * 0.9, hoodH, hoodD), Color = color, CFrame = CFrame.new(0, chassisY + hoodH / 2, hoodZ) })
	newPart({
		Name = "Windshield",
		Size = Vector3.new(cabW * 0.84, cabH * 0.38, 0.14),
		Color = Color3.fromRGB(130, 195, 230),
		Material = Enum.Material.Glass,
		Transparency = 0.2,
		CFrame = CFrame.new(0, chassisY + cabH * 0.72 + 0.2, cabZ - cabD / 2 - 0.04),
	})
	newPart({
		Name = "FrontBumper",
		Size = Vector3.new(cabW + 0.3, 0.45 * scale, 0.45),
		Color = Color3.fromRGB(185, 190, 200),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY + 0.1, frontZ - 0.18),
	})
	for _, xSide in ipairs({ -cabW * 0.36, cabW * 0.36 }) do
		newPart({
			Name = "Headlight",
			Size = Vector3.new(0.45, 0.32, 0.14),
			Color = Color3.fromRGB(255, 245, 185),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(xSide, chassisY + 0.6 * scale, frontZ - 0.05),
		})
	end
	newPart({
		Name = "Beacon",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 0.5, 0.5),
		Color = Color3.fromRGB(255, 175, 30),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, chassisY + cabH + 0.35, cabZ) * CFrame.Angles(0, 0, math.rad(90)),
	})

	local containers = {}
	for s = 1, segments do
		local zc = bedZ0 + (s - 0.5) * contD + (s - 1) * gap
		for deck = 0, decks - 1 do
			local y = chassisY + 0.5 + contH / 2 + deck * (contH + 0.15)
			local box = newPart({
				Name = "Container_" .. s .. "_" .. (deck + 1),
				Size = Vector3.new(contW, contH, contD),
				Color = Color3.fromRGB(235, 235, 238),
				Material = Enum.Material.Metal,
				CFrame = CFrame.new(0, y, zc),
			})
			table.insert(containers, box)
			newPart({
				Name = "ContainerStripe_" .. s .. "_" .. (deck + 1),
				Size = Vector3.new(contW + 0.06, 0.5, contD + 0.06),
				Color = color,
				CFrame = CFrame.new(0, y + contH * 0.28, zc),
			})
		end
		if s > 1 then
			newPart({
				Name = "Coupler_" .. s,
				Size = Vector3.new(1.2, 0.5, gap + 0.3),
				Color = Color3.fromRGB(50, 52, 58),
				Material = Enum.Material.Metal,
				CFrame = CFrame.new(0, chassisY - 0.05, zc - contD / 2 - gap / 2),
			})
		end
	end

	local doorW, doorH = contW - 0.4, 2.8
	local doorY = chassisY + 0.5 + contH / 2
	local door = newPart({
		Name = "ContainerDoor",
		Size = Vector3.new(doorW, doorH, 0.28),
		Color = color,
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, doorY, rearZ + 0.16),
	})

	local wheelZs = { hoodZ }
	for s = 1, segments do
		local zc = bedZ0 + (s - 0.5) * contD + (s - 1) * gap
		table.insert(wheelZs, zc - contD * 0.3)
		table.insert(wheelZs, zc + contD * 0.3)
	end
	local frontWX = cabW / 2 + 0.2
	local rearWX = contW / 2 + 0.55
	local wheelModels = {}
	local wheelSize = Vector3.new(0.55 * scale, wheelRadius * 2, wheelRadius * 2)
	local rimSize = Vector3.new(0.6 * scale, wheelRadius * 1.15, wheelRadius * 1.15)
	for i, wz in ipairs(wheelZs) do
		for _, xSide in ipairs({ -1, 1 }) do
			local wx = (wz == hoodZ) and frontWX or rearWX
			local wp = Vector3.new(xSide * wx, wheelRadius, wz)
			local tire = newPart({ Name = "Wheel_" .. i .. (xSide < 0 and "L" or "R"), Shape = Enum.PartType.Cylinder, Size = wheelSize, Color = Color3.fromRGB(28, 28, 32), CFrame = CFrame.new(wp) })
			local rim = newPart({ Name = "Hubcap_" .. i .. (xSide < 0 and "L" or "R"), Shape = Enum.PartType.Cylinder, Size = rimSize, Color = Color3.fromRGB(195, 200, 210), Material = Enum.Material.Metal, CFrame = CFrame.new(wp) })
			table.insert(wheelModels, { tire = tire, rim = rim })
		end
	end

	local root = newPart({ Name = "Root", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, 2, 0) })
	model.PrimaryPart = root

	local bbCF = model:GetBoundingBox()
	root.CFrame = CFrame.new(bbCF.Position)
	model:SetAttribute("TrayCenterLocalZ", (bedZ0 + totalD / 2) - bbCF.Position.Z)
	model:SetAttribute("BulkDoorOffset", Vector3.new(-bbCF.Position.X, doorY - bbCF.Position.Y, (rearZ + 1.1) - bbCF.Position.Z))
	model:SetAttribute("RearExtentZ", (rearZ + 0.45) - bbCF.Position.Z)

	local wheelJoints = {}
	for _, wm in ipairs(wheelModels) do
		wm.tire.Anchored = false
		wm.rim.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = wm.tire
		w.Part1 = wm.rim
		w.Parent = wm.rim
		local m6 = Instance.new("Motor6D")
		m6.Name = "WheelJoint"
		m6.Part0 = root
		m6.Part1 = wm.tire
		m6.C0 = root.CFrame:ToObjectSpace(wm.tire.CFrame)
		m6.C1 = CFrame.new()
		m6.Parent = wm.tire
		table.insert(wheelJoints, { joint = m6, baseC0 = m6.C0 })
	end

	door.Anchored = false
	local hingeCF = CFrame.new(0, doorY, rearZ + 0.16 - doorW / 2)
	local dj = Instance.new("Motor6D")
	dj.Name = "DoorJoint"
	dj.Part0 = root
	dj.Part1 = door
	dj.C0 = root.CFrame:ToObjectSpace(hingeCF)
	dj.C1 = CFrame.new(0, 0, doorW / 2)
	dj.Parent = door
	local doorJoint = { joint = dj, baseC0 = dj.C0, openRot = CFrame.Angles(0, 0.7, 0) }

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") and inst ~= root and not inst:FindFirstChildOfClass("Motor6D") and not inst:FindFirstChildOfClass("WeldConstraint") then
			inst.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = inst
			w.Parent = inst
		end
	end

	local anchor = newPart({
		Name = "BillboardAnchor",
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
		Anchored = false,
		CFrame = CFrame.new(0, doorY + contH / 2 + 1.2, bedZ0 + totalD / 2),
	})
	local aw = Instance.new("WeldConstraint")
	aw.Part0 = root
	aw.Part1 = anchor
	aw.Parent = anchor

	local bb = Instance.new("BillboardGui")
	bb.Name = "ValuePreview"
	bb.Size = UDim2.new(0, 175, 0, 36)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(120, 255, 140)
	label.TextStrokeTransparency = 0.4
	label.Text = "Loading..."
	label.Parent = bb

	return model, label, wheelJoints, doorJoint
end

-- ===== V7: AI-mesh lorry builders (ServerStorage.LorryTemplates) =====
-- Mesh templates are AI generated, then normalized: identity rotation, bottom
-- at Y=0, no CollectionService tags:
--   LorryTemplates.LorryCab.CabBody              3.04 x 3.40 x 4.57 (front = local -Z, baked wheels underneath)
--   LorryTemplates.CargoContainer.ContainerBody  6.14 x 3.40 x 3.01 (length = local X, doors end = local +X)
-- Procedural wheels are centred on the baked axle clusters and sized to
-- envelop them, so the Motor6D spin still reads. Chassis, tray, tailgate,
-- container door, lights and billboards follow the V6 flow unchanged.

local CAB_AXLE_FRONT = -1.0 -- mesh-local Z of the baked front wheel cluster
local CAB_AXLE_REAR = 1.2   -- mesh-local Z of the baked rear wheel cluster
local CAB_TRACK = 1.1       -- mesh-local X half-track of the baked wheels

buildTrayLorryMesh = function(level, scale, color, cap, dims, cabTemplate)
	local cabSrc = cabTemplate and cabTemplate:FindFirstChild("CabBody")
	if not cabSrc then
		return buildTrayLorry(level, scale, color, cap, dims)
	end
	local model = Instance.new("Model")
	model.Name = "Lorry_L" .. level

	local function newPart(props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in pairs(props) do p[k] = v end
		p.Parent = model
		return p
	end

	local cabW, cabH, cabL = cabSrc.Size.X * scale, cabSrc.Size.Y * scale, cabSrc.Size.Z * scale

	local wheelRadius = 0.72 * scale
	local wheelThickness = 0.8 * scale
	local chassisY = 0.78 * scale
	local bedW = dims.width + 0.6
	local bedD = dims.depth + 0.6
	local bedH = 0.45
	local bedZ = 2.0

	local cabRearZ = bedZ - bedD / 2 - 0.35
	local cabFrontZ = cabRearZ - cabL
	local cabCenterZ = (cabFrontZ + cabRearZ) / 2

	for _, xSide in ipairs({ -bedW * 0.32, bedW * 0.32 }) do
		newPart({
			Name = "ChassisRail",
			Size = Vector3.new(0.35, 0.35, (bedZ + bedD / 2) - cabFrontZ),
			Color = Color3.fromRGB(40, 42, 48),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(xSide, chassisY - 0.12, (cabFrontZ + bedZ + bedD / 2) / 2),
		})
	end
	local flatbed = newPart({
		Name = "Flatbed",
		Size = Vector3.new(bedW, bedH, bedD),
		Color = Color3.fromRGB(68, 72, 80),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY + bedH / 2, bedZ),
	})
	newPart({
		Name = "RearBumper",
		Size = Vector3.new(bedW - 0.4, 0.32, 0.3),
		Color = Color3.fromRGB(50, 52, 58),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY - 0.08, bedZ + bedD / 2 + 0.1),
	})
	for _, xSide in ipairs({ -bedW * 0.38, bedW * 0.38 }) do
		newPart({
			Name = "Taillight",
			Size = Vector3.new(0.55, 0.22, 0.12),
			Color = Color3.fromRGB(235, 45, 45),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(xSide, chassisY + 0.12, bedZ + bedD / 2 + 0.04),
		})
	end

	-- AI mesh cab: headlights, grille, windshield and bumper are baked in.
	local cabMesh = cabSrc:Clone()
	cabMesh.Name = "Cab"
	cabMesh.Size = Vector3.new(cabW, cabH, cabL)
	cabMesh.CFrame = CFrame.new(0, cabH / 2, cabCenterZ)
	cabMesh.Color = color
	cabMesh.Transparency = 0
	cabMesh.Anchored = true
	cabMesh.CanCollide = false
	cabMesh.CanTouch = false
	cabMesh.CanQuery = false
	cabMesh.Parent = model
	newPart({
		Name = "Beacon",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.28, 0.45, 0.45),
		Color = Color3.fromRGB(255, 175, 30),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, cabH + 0.14, cabCenterZ + cabL * 0.18) * CFrame.Angles(0, 0, math.rad(90)),
	})

	local root = newPart({ Name = "Root", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, 2, 0) })
	model.PrimaryPart = root

	TrayManager.CreateTray(model, cap, flatbed)

	-- V6: wooden tailgate across the rear of the tray bed (the rear door).
	local gateH = 1.05
	local gateZ = bedZ + bedD / 2 + 0.14
	local tailgate = newPart({
		Name = "Tailgate",
		Size = Vector3.new(bedW - 0.4, gateH, 0.14),
		Color = Color3.fromRGB(115, 72, 34),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(0, chassisY + bedH + gateH / 2 + 0.1, gateZ),
	})

	-- Wheels: procedural tires envelop the baked mesh wheels so they can spin.
	local wheelZs = {
		{ z = cabCenterZ + CAB_AXLE_FRONT * scale, x = CAB_TRACK * scale },
		{ z = cabCenterZ + CAB_AXLE_REAR * scale, x = CAB_TRACK * scale },
		{ z = bedZ - bedD * 0.28, x = bedW / 2 + 0.1 },
		{ z = bedZ + bedD * 0.32, x = bedW / 2 + 0.1 },
	}
	local wheelModels = {}
	local wheelSize = Vector3.new(wheelThickness, wheelRadius * 2, wheelRadius * 2)
	local rimSize = Vector3.new(wheelThickness + 0.06, wheelRadius * 1.15, wheelRadius * 1.15)
	local spokeSize = Vector3.new(wheelThickness + 0.1, wheelRadius * 1.05, 0.16 * scale)
	for ai, ax in ipairs(wheelZs) do
		for _, xSide in ipairs({ -1, 1 }) do
			local wp = Vector3.new(xSide * ax.x, wheelRadius, ax.z)
			local tire = newPart({ Name = "Wheel_" .. ai .. (xSide < 0 and "L" or "R"), Shape = Enum.PartType.Cylinder, Size = wheelSize, Color = Color3.fromRGB(28, 28, 32), CFrame = CFrame.new(wp) })
			local rim = newPart({ Name = "Hubcap_" .. ai .. (xSide < 0 and "L" or "R"), Shape = Enum.PartType.Cylinder, Size = rimSize, Color = Color3.fromRGB(195, 200, 210), Material = Enum.Material.Metal, CFrame = CFrame.new(wp) })
			local spoke = newPart({ Name = "Spoke_" .. ai .. (xSide < 0 and "L" or "R"), Size = spokeSize, Color = Color3.fromRGB(70, 74, 82), CFrame = CFrame.new(wp) })
			table.insert(wheelModels, { tire = tire, rim = rim, spoke = spoke })
		end
	end

	local bbCF = model:GetBoundingBox()
	root.CFrame = CFrame.new(bbCF.Position)
	model:SetAttribute("TrayCenterLocalZ", bedZ - bbCF.Position.Z)
	model:SetAttribute("BulkDoorOffset", Vector3.new(
		-bbCF.Position.X,
		(chassisY + bedH + 0.8) - bbCF.Position.Y,
		(gateZ + 0.9) - bbCF.Position.Z
	))
	model:SetAttribute("RearExtentZ", (gateZ + 0.35) - bbCF.Position.Z)

	local wheelJoints = {}
	for _, wm in ipairs(wheelModels) do
		wm.tire.Anchored = false
		wm.rim.Anchored = false
		wm.spoke.Anchored = false
		for _, sub in ipairs({ wm.rim, wm.spoke }) do
			local w = Instance.new("WeldConstraint")
			w.Part0 = wm.tire
			w.Part1 = sub
			w.Parent = sub
		end
		local m6 = Instance.new("Motor6D")
		m6.Name = "WheelJoint"
		m6.Part0 = root
		m6.Part1 = wm.tire
		m6.C0 = root.CFrame:ToObjectSpace(wm.tire.CFrame)
		m6.C1 = CFrame.new()
		m6.Parent = wm.tire
		table.insert(wheelJoints, { joint = m6, baseC0 = m6.C0 })
	end

	-- Tailgate door joint: hinged at its TOP edge so it swings up and outward.
	tailgate.Anchored = false
	local hingeCF = CFrame.new(0, chassisY + bedH + gateH + 0.1, gateZ)
	local dj = Instance.new("Motor6D")
	dj.Name = "DoorJoint"
	dj.Part0 = root
	dj.Part1 = tailgate
	dj.C0 = root.CFrame:ToObjectSpace(hingeCF)
	dj.C1 = CFrame.new(0, -gateH / 2, 0)
	dj.Parent = tailgate
	local doorJoint = { joint = dj, baseC0 = dj.C0, openRot = CFrame.Angles(-math.rad(85), 0, 0) }

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") and inst ~= root and not inst:FindFirstChildOfClass("Motor6D") and not inst:FindFirstChildOfClass("WeldConstraint") then
			inst.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = inst
			w.Parent = inst
		end
	end

	local anchor = newPart({
		Name = "BillboardAnchor",
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
		Anchored = false,
		CFrame = CFrame.new(0, chassisY + bedH + 1.0, bedZ),
	})
	local aw = Instance.new("WeldConstraint")
	aw.Part0 = root
	aw.Part1 = anchor
	aw.Parent = anchor

	local bb = Instance.new("BillboardGui")
	bb.Name = "ValuePreview"
	bb.Size = UDim2.new(0, 175, 0, 36)
	bb.StudsOffset = Vector3.new(0, 3.3, 0)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(120, 255, 140)
	label.TextStrokeTransparency = 0.4
	label.Text = "Loading..."
	label.Parent = bb

	return model, label, wheelJoints, doorJoint
end

buildContainerLorryMesh = function(level, phase, cabTemplate, containerTemplate)
	local cabSrc = cabTemplate and cabTemplate:FindFirstChild("CabBody")
	local contSrc = containerTemplate and containerTemplate:FindFirstChild("ContainerBody")
	if not cabSrc or not contSrc then
		return buildContainerLorry(level, phase)
	end
	local color = PHASE_COLORS[phase] or PHASE_COLORS[2]
	local scale = 1.1 + (phase - 2) * 0.08
	local model = Instance.new("Model")
	model.Name = "Lorry_L" .. level

	local function newPart(props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in pairs(props) do p[k] = v end
		p.Parent = model
		return p
	end

	local cabW, cabH, cabL = cabSrc.Size.X * scale, cabSrc.Size.Y * scale, cabSrc.Size.Z * scale
	local contW, contH, contL = contSrc.Size.Z * scale, contSrc.Size.Y * scale, contSrc.Size.X * scale

	local wheelRadius = 0.8 * scale
	local wheelThickness = 0.9 * scale
	local chassisY = 0.95 * scale
	local segments = ({ [2] = 1, [3] = 1, [4] = 2, [5] = 3 })[phase] or 1
	local decks = (phase == 3) and 2 or 1
	local gap = 0.6
	local totalD = segments * contL + (segments - 1) * gap
	local bedZ0 = 0.4

	local cabRearZ = bedZ0 - 0.35
	local cabFrontZ = cabRearZ - cabL
	local cabCenterZ = (cabFrontZ + cabRearZ) / 2
	local rearZ = bedZ0 + totalD

	for _, xSide in ipairs({ -contW * 0.3, contW * 0.3 }) do
		newPart({
			Name = "ChassisRail",
			Size = Vector3.new(0.4, 0.4, rearZ - cabFrontZ),
			Color = Color3.fromRGB(40, 42, 48),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(xSide, chassisY - 0.15, (cabFrontZ + rearZ) / 2),
		})
	end
	newPart({
		Name = "Flatbed",
		Size = Vector3.new(contW + 0.8, 0.45, totalD + 0.4),
		Color = Color3.fromRGB(68, 72, 80),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, chassisY + 0.22, bedZ0 + totalD / 2),
	})

	-- AI mesh cab (tinted per phase).
	local cabMesh = cabSrc:Clone()
	cabMesh.Name = "Cab"
	cabMesh.Size = Vector3.new(cabW, cabH, cabL)
	cabMesh.CFrame = CFrame.new(0, cabH / 2, cabCenterZ)
	cabMesh.Color = color
	cabMesh.Transparency = 0
	cabMesh.Anchored = true
	cabMesh.CanCollide = false
	cabMesh.CanTouch = false
	cabMesh.CanQuery = false
	cabMesh.Parent = model
	newPart({
		Name = "Beacon",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 0.5, 0.5),
		Color = Color3.fromRGB(255, 175, 30),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, cabH + 0.16, cabCenterZ + cabL * 0.18) * CFrame.Angles(0, 0, math.rad(90)),
	})

	-- AI mesh containers: the doors end (local +X) faces the lorry rear (+Z).
	local contRot = CFrame.Angles(0, math.rad(-90), 0)
	for s = 1, segments do
		local zc = bedZ0 + (s - 0.5) * contL + (s - 1) * gap
		for deck = 0, decks - 1 do
			local y = chassisY + 0.5 + contH / 2 + deck * (contH + 0.15)
			local box = contSrc:Clone()
			box.Name = "Container_" .. s .. "_" .. (deck + 1)
			box.Size = Vector3.new(contL, contH, contW)
			box.CFrame = CFrame.new(0, y, zc) * contRot
			box.Color = Color3.fromRGB(245, 245, 248)
			box.Transparency = 0
			box.Anchored = true
			box.CanCollide = false
			box.CanTouch = false
			box.CanQuery = false
			box.Parent = model
			newPart({
				Name = "ContainerStripe_" .. s .. "_" .. (deck + 1),
				Size = Vector3.new(contW + 0.06, 0.5, contL + 0.06),
				Color = color,
				CFrame = CFrame.new(0, y + contH * 0.28, zc),
			})
		end
		if s > 1 then
			newPart({
				Name = "Coupler_" .. s,
				Size = Vector3.new(1.2, 0.5, gap + 0.3),
				Color = Color3.fromRGB(50, 52, 58),
				Material = Enum.Material.Metal,
				CFrame = CFrame.new(0, chassisY - 0.05, zc - contL / 2 - gap / 2),
			})
		end
	end

	-- Rear door overlay on the last container (swings open while loading).
	local doorW, doorH = contW - 0.4, contH - 0.5
	local doorY = chassisY + 0.5 + contH / 2
	local door = newPart({
		Name = "ContainerDoor",
		Size = Vector3.new(doorW, doorH, 0.28),
		Color = color,
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, doorY, rearZ + 0.16),
	})

	local wheelZs = {
		{ z = cabCenterZ + CAB_AXLE_FRONT * scale, x = CAB_TRACK * scale },
		{ z = cabCenterZ + CAB_AXLE_REAR * scale, x = CAB_TRACK * scale },
	}
	for s = 1, segments do
		local zc = bedZ0 + (s - 0.5) * contL + (s - 1) * gap
		table.insert(wheelZs, { z = zc - contL * 0.3, x = contW / 2 + 0.55 })
		table.insert(wheelZs, { z = zc + contL * 0.3, x = contW / 2 + 0.55 })
	end
	local wheelModels = {}
	local wheelSize = Vector3.new(wheelThickness, wheelRadius * 2, wheelRadius * 2)
	local rimSize = Vector3.new(wheelThickness + 0.06, wheelRadius * 1.15, wheelRadius * 1.15)
	local spokeSize = Vector3.new(wheelThickness + 0.1, wheelRadius * 1.05, 0.18 * scale)
	for ai, ax in ipairs(wheelZs) do
		for _, xSide in ipairs({ -1, 1 }) do
			local wp = Vector3.new(xSide * ax.x, wheelRadius, ax.z)
			local tire = newPart({ Name = "Wheel_" .. ai .. (xSide < 0 and "L" or "R"), Shape = Enum.PartType.Cylinder, Size = wheelSize, Color = Color3.fromRGB(28, 28, 32), CFrame = CFrame.new(wp) })
			local rim = newPart({ Name = "Hubcap_" .. ai .. (xSide < 0 and "L" or "R"), Shape = Enum.PartType.Cylinder, Size = rimSize, Color = Color3.fromRGB(195, 200, 210), Material = Enum.Material.Metal, CFrame = CFrame.new(wp) })
			local spoke = newPart({ Name = "Spoke_" .. ai .. (xSide < 0 and "L" or "R"), Size = spokeSize, Color = Color3.fromRGB(70, 74, 82), CFrame = CFrame.new(wp) })
			table.insert(wheelModels, { tire = tire, rim = rim, spoke = spoke })
		end
	end

	local root = newPart({ Name = "Root", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, 2, 0) })
	model.PrimaryPart = root

	local bbCF = model:GetBoundingBox()
	root.CFrame = CFrame.new(bbCF.Position)
	model:SetAttribute("TrayCenterLocalZ", (bedZ0 + totalD / 2) - bbCF.Position.Z)
	model:SetAttribute("BulkDoorOffset", Vector3.new(-bbCF.Position.X, doorY - bbCF.Position.Y, (rearZ + 1.1) - bbCF.Position.Z))
	model:SetAttribute("RearExtentZ", (rearZ + 0.45) - bbCF.Position.Z)

	local wheelJoints = {}
	for _, wm in ipairs(wheelModels) do
		wm.tire.Anchored = false
		wm.rim.Anchored = false
		wm.spoke.Anchored = false
		for _, sub in ipairs({ wm.rim, wm.spoke }) do
			local w = Instance.new("WeldConstraint")
			w.Part0 = wm.tire
			w.Part1 = sub
			w.Parent = sub
		end
		local m6 = Instance.new("Motor6D")
		m6.Name = "WheelJoint"
		m6.Part0 = root
		m6.Part1 = wm.tire
		m6.C0 = root.CFrame:ToObjectSpace(wm.tire.CFrame)
		m6.C1 = CFrame.new()
		m6.Parent = wm.tire
		table.insert(wheelJoints, { joint = m6, baseC0 = m6.C0 })
	end

	-- Rear door joint: hinged on its left edge so it swings outward.
	door.Anchored = false
	local hingeCF = CFrame.new(-doorW / 2, doorY, rearZ + 0.16)
	local dj = Instance.new("Motor6D")
	dj.Name = "DoorJoint"
	dj.Part0 = root
	dj.Part1 = door
	dj.C0 = root.CFrame:ToObjectSpace(hingeCF)
	dj.C1 = CFrame.new(doorW / 2, 0, 0)
	dj.Parent = door
	local doorJoint = { joint = dj, baseC0 = dj.C0, openRot = CFrame.Angles(0, -0.9, 0) }

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") and inst ~= root and not inst:FindFirstChildOfClass("Motor6D") and not inst:FindFirstChildOfClass("WeldConstraint") then
			inst.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = inst
			w.Parent = inst
		end
	end

	local anchor = newPart({
		Name = "BillboardAnchor",
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
		Anchored = false,
		CFrame = CFrame.new(0, doorY + contH / 2 + 1.2, bedZ0 + totalD / 2),
	})
	local aw = Instance.new("WeldConstraint")
	aw.Part0 = root
	aw.Part1 = anchor
	aw.Parent = anchor

	local bb = Instance.new("BillboardGui")
	bb.Name = "ValuePreview"
	bb.Size = UDim2.new(0, 175, 0, 36)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(120, 255, 140)
	label.TextStrokeTransparency = 0.4
	label.Text = "Loading..."
	label.Parent = bb

	return model, label, wheelJoints, doorJoint
end

-- ===== V8 fleet helpers (5-Bay per-plot, true physical arrival, zero mid-trip hijack) =====

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

local function speedMultFor(player)
	local data = dataFor(player)
	local st = fleetState[player]
	local lorrySpeedTier = (data and data.lorrySpeedTier) or 0
	local hubTier = (st and st.hubTier) or (data and data.lorryHubTier) or 1
	local extraMult = 1
	local okF, FactoryService = pcall(function()
		return require(ServerScriptService.Services.FactoryService)
	end)
	if okF and FactoryService then
		extraMult = FactoryService.GetLogisticsSpeedMult(player)
	end
	return GameConfig.GetLorrySpeedMult(lorrySpeedTier) * HubData.GetSpeedMult(hubTier) * extraMult
end

local function perLorryCapacity(player)
	local data = dataFor(player)
	local st = fleetState[player]
	local tier = (st and st.tier) or (data and data.lorryTier) or 1
	local hubTier = (st and st.hubTier) or (data and data.lorryHubTier) or 1
	return math.floor(LorryData.GetCapacity(tier) * HubData.GetCapacityMult(hubTier) + 0.5)
end

local function computeEggPayout(player, level, bonusMult)
	local data = dataFor(player)
	local rebirthMult = GameConfig.GetRebirthMultiplier(data and data.rebirthCount or 0)
	local eggMult = 1
	local okM, MonetizationService = pcall(function()
		return require(ServerScriptService.Services.MonetizationService)
	end)
	if okM and MonetizationService then
		eggMult = MonetizationService.GetPlayerEggValueMultiplier(player)
	end
	local procMult = 1
	local okF, FactoryService = pcall(function()
		return require(ServerScriptService.Services.FactoryService)
	end)
	if okF and FactoryService then
		procMult = FactoryService.GetProcessingMultiplier(player, level, "Lorry")
	end
	return AnimalData.GetEggValue(level, rebirthMult) * eggMult * (bonusMult or 1) * procMult
end

local function lorryLoadedValue(player, L)
	local total = 0
	for i, level in ipairs(L.loadedLevels) do
		local bm = (L.loadedMults and L.loadedMults[i]) or 1
		total += computeEggPayout(player, level, bm)
	end
	return total
end

local function refreshBaySignal(player, L, cap)
	local status = "LOADING"
	if L.isAway then
		status = "AWAY"
	elseif L.loadedWeight >= (cap or perLorryCapacity(player)) then
		status = "FULL"
	end
	HubService.SetBayLight(player, L.index, status)
end

local function updateLorryBillboard(player, L)
	if not L or not L.label then return end
	local st = fleetState[player]
	if not st then return end
	local total = lorryLoadedValue(player, L)
	local cap = perLorryCapacity(player)
	refreshBaySignal(player, L, cap)
	if total > 0 then
		L.label.Text = string.format("Bay %d · $%s (%s/%s)", L.index, FormatNumber.fmt(total), FormatNumber.fmtWeight(L.loadedWeight), FormatNumber.fmtWeight(cap))
	else
		L.label.Text = L.isAway and ("Bay " .. L.index .. " · Selling...") or string.format("Bay %d · 0 / %s", L.index, FormatNumber.fmtWeight(cap))
	end
end

function LorryService.UpdateBillboard(player)
	local st = fleetState[player]
	if not st then return end
	for _, L in ipairs(st.fleet) do
		updateLorryBillboard(player, L)
	end
end

local function setLorryDoor(L, open)
	local dj = L and L.doorJoint
	if not dj or not dj.joint or not dj.joint.Parent then return end
	dj.joint.C0 = open and (dj.baseC0 * dj.openRot) or dj.baseC0
end

local function doorActivity(L)
	setLorryDoor(L, true)
	L.doorCloseAt = os.clock() + 0.9
end

local function dipLorry(L)
	if not L or not L.model or not L.model.PrimaryPart or L.isAway then return end
	local root = L.model.PrimaryPart
	if not root.Anchored or L.dipping then return end
	L.dipping = true
	local base = L.baseCF or root.CFrame
	task.spawn(function()
		if root.Parent then
			root.CFrame = base * CFrame.new(0, -0.05, 0)
			task.wait(0.08)
			if root.Parent and not L.isAway then root.CFrame = base end
		end
		L.dipping = nil
	end)
end

local function fadeLorry(L, alpha, duration)
	if not L or not L.model then return end
	L.faded = (alpha >= 1)
	for _, inst in ipairs(L.model:GetDescendants()) do
		if inst:IsA("BasePart") then
			if L.fadeOrig == nil then L.fadeOrig = {} end
			if L.fadeOrig[inst] == nil then L.fadeOrig[inst] = inst.Transparency end
			local target = (alpha >= 1) and 1 or (L.fadeOrig[inst] or 0)
			if duration and duration > 0 then
				TweenService:Create(inst, TweenInfo.new(duration), { Transparency = target }):Play()
			else
				inst.Transparency = target
			end
		end
	end
end

local function spinWheels(L, deltaAngle)
	if not L or not L.wheelJoints then return end
	L.wheelAngle = (L.wheelAngle or 0) + deltaAngle
	for _, wj in ipairs(L.wheelJoints) do
		if wj.joint and wj.joint.Parent then
			wj.joint.C0 = wj.baseC0 * CFrame.Angles(L.wheelAngle, 0, 0)
		end
	end
end

local function driveSegment(L, epoch, duration, evalCF, wheelSign, smooth)
	local startT = os.clock()
	local lastPos = nil
	while true do
		if not L.model or not L.model.PrimaryPart or L.epoch ~= epoch then return false end
		local raw = math.clamp((os.clock() - startT) / duration, 0, 1)
		local alpha = smooth and (raw * raw * (3 - 2 * raw)) or raw
		local cf = evalCF(alpha)
		L.model.PrimaryPart.CFrame = cf
		if lastPos then
			local dist = (cf.Position - lastPos).Magnitude
			spinWheels(L, (wheelSign or -1) * (dist / 0.72))
		end
		lastPos = cf.Position
		if raw >= 1 then return true end
		RunService.Heartbeat:Wait()
	end
end

-- ===== Depart / Return =====

local LOCAL_LANE_Z = 64.5

local function departLorry(player, L)
	local st = fleetState[player]
	if not st or not L or L.isAway then return false end
	if L.loadedWeight <= 0 then return false end
	-- V8 FIX: Never depart while reserved eggs are still travelling to this lorry!
	if (L.inFlight or 0) > 0 then
		L.pendingDepart = true
		return true
	end

	ensureMarket(player)

	L.pendingDepart = nil
	L.isAway = true
	L.awaySince = os.clock()
	L.epoch += 1
	if L.model then L.model:SetAttribute("IsAway", true) end
	local epoch = L.epoch

	local shippedCount = #L.loadedLevels
	local payout = lorryLoadedValue(player, L)
	L.inTransitPayout = payout
	L.inTransitEggs = shippedCount
	L.loadedLevels = {}
	L.loadedMults = {}
	L.loadedCount = 0
	L.loadedWeight = 0
	updateLorryBillboard(player, L)

	local data = dataFor(player)
	if data and payout > (data.lastPayout or 0) then
		data.lastPayout = payout
	end

	if L.model then
		TrayManager.PrepareForTravel(L.model)
	end

	local zOff = PlotService.GetPlotZ(player)
	local roadZ = ZoneData.Dock.CrossRoadZ + zOff
	local laneZ = LOCAL_LANE_Z + zOff
	local parked = L.baseCF or HubService.GetParkCFrame(L.model, L.index, player)
	local px, py = parked.Position.X, parked.Position.Y
	local pApproach = Vector3.new(MARKET_DOOR_X + 2.4, py, laneZ)
	local pDoor = Vector3.new(MARKET_DOOR_X + 0.7, py, roadZ)
	local yawWest = CFrame.Angles(0, math.rad(90), 0)
	local yawEast = CFrame.Angles(0, math.rad(-90), 0)
	local speedMult = speedMultFor(player)

	task.spawn(function()
		setLorryDoor(L, false)
		local dist = math.max(20, px - pApproach.X)
		local cruise = math.clamp(dist / (48 * speedMult), 1.1, 8.5)

		local ok0 = driveSegment(L, epoch, 0.65 / speedMult, function(t)
			return CFrame.new(px, py, roadZ + (laneZ - roadZ) * t) * yawWest
		end, -1, true)
		if not ok0 then return end

		local ok1 = driveSegment(L, epoch, cruise, function(t)
			return CFrame.new(px + (pApproach.X - px) * t, py, laneZ) * yawWest
		end, -1, true)
		if not ok1 then return end

		setMarketDoor(player, true)
		local ok2 = driveSegment(L, epoch, 0.7, function(t)
			return CFrame.new(pApproach.X + (pDoor.X - pApproach.X) * t, py, laneZ + (roadZ - laneZ) * t) * yawWest
		end, -1, true)
		if not ok2 then
			setMarketDoor(player, false)
			return
		end

		fadeLorry(L, 1, 0.45)
		task.wait(0.55)
		setMarketDoor(player, false)
		if fleetState[player] ~= st or L.epoch ~= epoch then return end

		L.inTransitPayout = nil
		L.inTransitEggs = nil
		if creditMoney and payout > 0 then creditMoney(player, payout) end
		if onPayout and payout > 0 then onPayout(player, payout) end
		if onStatEvent and payout > 0 then
			onStatEvent(player, "sellTrip", 1)
			onStatEvent(player, "eggsShipped", shippedCount)
		end
		if L.model then TrayManager.ClearTray(L.model) end

		task.wait(LorryData.ReturnTime)
		if fleetState[player] ~= st or L.epoch ~= epoch then return end

		setMarketDoor(player, true)
		L.model:PivotTo(CFrame.new(pDoor) * yawEast)
		fadeLorry(L, 0, 0.45)
		task.wait(0.35)
		setMarketDoor(player, false)
		if fleetState[player] ~= st or L.epoch ~= epoch then return end

		local ok3 = driveSegment(L, epoch, cruise + 0.6, function(t)
			return CFrame.new(pDoor.X + (px - pDoor.X) * t, py, laneZ) * yawEast
		end, -1, true)
		if not ok3 then return end

		local ok4 = driveSegment(L, epoch, 0.9, function(t)
			return CFrame.new(px, py, laneZ + (roadZ - laneZ) * t) * CFrame.Angles(0, math.rad(-90 + 180 * t), 0)
		end, 0, true)
		if not ok4 then return end

		L.model:PivotTo(parked)
		L.baseCF = parked
		L.isAway = false
		L.awaySince = nil
		L.faded = false
		L.lastLoad = os.clock()
		if L.model then L.model:SetAttribute("IsAway", false) end
		updateLorryBillboard(player, L)
		if onReturned then onReturned(player) end
	end)
	return true
end

local function settleInTransitPayout(player, L)
	if L.inTransitPayout and L.inTransitPayout > 0 then
		local p = L.inTransitPayout
		local e = L.inTransitEggs or 0
		L.inTransitPayout = nil
		L.inTransitEggs = nil
		if creditMoney then creditMoney(player, p) end
		if onStatEvent then
			onStatEvent(player, "sellTrip", 1)
			onStatEvent(player, "eggsShipped", e)
		end
	end
end

local function forceReturnLorry(player, L)
	local st = fleetState[player]
	if not st or not L or not L.isAway then return false end
	settleInTransitPayout(player, L)
	L.epoch += 1
	L.pendingDepart = nil
	L.inFlight = 0
	L.isAway = false
	L.awaySince = nil
	L.lastLoad = os.clock()
	if L.model then
		if L.faded then fadeLorry(L, 0, 0) end
		TrayManager.ClearTray(L.model)
		L.model:SetAttribute("IsAway", false)
		local parkedCF = HubService.GetParkCFrame(L.model, L.index, player)
		pcall(function() L.model:PivotTo(parkedCF) end)
		L.baseCF = parkedCF
	end
	L.faded = false
	L.doorCloseAt = nil
	setLorryDoor(L, false)
	updateLorryBillboard(player, L)
	if onReturned then onReturned(player) end
	return true
end

local function isAnyQueueFull(player)
	local ok, ConveyorService = pcall(function()
		return require(ServerScriptService.Services.ConveyorService)
	end)
	if ok and ConveyorService and ConveyorService.IsAnyQueueFull then
		return ConveyorService.IsAnyQueueFull(player)
	end
	return false
end

local function startMonitor(player)
	local st = fleetState[player]
	task.spawn(function()
		while fleetState[player] == st do
			task.wait(0.5)
			if fleetState[player] ~= st then break end
			local now = os.clock()
			local speedMult = speedMultFor(player)
			local idleSeconds = GameConfig.LorryIdleDepartSeconds / speedMult
			local cap = perLorryCapacity(player)
			local queueFull = isAnyQueueFull(player)
			local anyFree = false

			for _, L in ipairs(st.fleet) do
				local inflight = L.inFlight or 0
				if L.isAway and L.awaySince and (now - L.awaySince) > 45 then
					forceReturnLorry(player, L)
				elseif not L.isAway then
					if L.pendingDepart and inflight == 0 and L.loadedWeight > 0 then
						L.pendingDepart = nil
						departLorry(player, L)
					elseif st.autoDepart and inflight == 0 and L.loadedWeight >= cap then
						departLorry(player, L)
					elseif st.autoDepart and inflight == 0 and L.loadedWeight > 0
						and (now - (L.lastLoad or now)) > idleSeconds then
						departLorry(player, L)
					elseif st.autoDepart and inflight == 0 and L.loadedWeight > 0 and queueFull then
						departLorry(player, L)
					elseif L.loadedWeight < cap then
						anyFree = true
					end
					if L.doorCloseAt and now > L.doorCloseAt and inflight == 0 then
						L.doorCloseAt = nil
						setLorryDoor(L, false)
					end
				end
			end
			if anyFree and onReturned then
				onReturned(player)
			end
		end
	end)
end

-- ===== Public Fleet API =====

function LorryService.GetLorry(player)
	return fleetState[player]
end

function LorryService.CanAcceptEggs(player)
	local st = fleetState[player]
	if not st then return false end
	local cap = perLorryCapacity(player)
	for _, L in ipairs(st.fleet) do
		if not L.isAway and L.loadedWeight < cap then
			return true
		end
	end
	return false
end

local function spawnTrayVisualEgg(L, level, slotIndex)
	if L.bulk or not L.model then return end
	local info = AnimalData.Get(level)
	if not info then return end
	local egg = Instance.new("Part")
	egg.Name = "Egg_L" .. level
	egg.Shape = Enum.PartType.Ball
	local es = math.clamp(0.8 + level * 0.05, 0.8, 2.0)
	egg.Size = Vector3.new(es, es, es)
	egg.Color = info.EggColor
	egg.Material = Enum.Material.SmoothPlastic
	egg.Anchored = true
	egg.CanCollide = false
	egg.CanTouch = false
	egg.CanQuery = false
	pcall(function() egg.CollisionGroup = "EggGroup" end)
	egg:SetAttribute("EggLevel", level)
	egg:SetAttribute("EggWeight", AnimalData.GetEggWeight(level))
	egg.Parent = Workspace:FindFirstChild("Eggs") or Workspace
	TrayManager.PlaceEgg(L.model, egg, slotIndex)
end

-- Direct rapid drain from Cold-Storage Silo (#4) right beside the Lorry Hub!
function LorryService.LoadDirectFromSilo(player, level, weight, bonusMult)
	local st = fleetState[player]
	if not st then return false end
	local cap = perLorryCapacity(player)
	local best, bestFree = nil, -1
	for _, L in ipairs(st.fleet) do
		if not L.isAway then
			local free = cap - L.loadedWeight
			if free >= weight and free > bestFree then
				best, bestFree = L, free
			end
		end
	end
	if not best then return false end
	local slotIndex = best.loadedCount + 1
	best.loadedMults = best.loadedMults or {}
	table.insert(best.loadedLevels, slotIndex, level)
	table.insert(best.loadedMults, slotIndex, bonusMult or 1)
	best.loadedCount += 1
	best.loadedWeight += weight
	best.lastLoad = os.clock()
	spawnTrayVisualEgg(best, level, slotIndex)
	doorActivity(best)
	dipLorry(best)
	updateLorryBillboard(player, best)
	return true
end

function LorryService.TryLoadEgg(player, egg, zoneId)
	local EggService = require(ServerScriptService.Services.EggService)
	local st = fleetState[player]
	if not st then return false end
	local meta = EggService.GetEggInfo(egg)
	if not meta then return false end

	local cap = perLorryCapacity(player)
	local weight = AnimalData.GetEggWeight(meta.level)

	local best, bestFree = nil, -1
	for _, L in ipairs(st.fleet) do
		if not L.isAway then
			local free = cap - L.loadedWeight
			if free >= weight and free > bestFree then
				best, bestFree = L, free
			end
		end
	end
	if not best then return false end
	local L = best

	local slotIndex = L.loadedCount + 1
	L.loadedMults = L.loadedMults or {}
	table.insert(L.loadedLevels, slotIndex, meta.level)
	table.insert(L.loadedMults, slotIndex, meta.bonusMult or 1)
	L.loadedCount += 1
	L.loadedWeight += weight
	L.inFlight = (L.inFlight or 0) + 1
	EggService.RemoveEggFromTracking(egg)

	local epoch = L.epoch
	local model = L.model
	local off = model:GetAttribute("BulkDoorOffset") or Vector3.new(0, 2, 6)
	local doorWorld = (model.PrimaryPart.CFrame * CFrame.new(off)).Position
	local zOff = PlotService.GetPlotZ(player)
	-- Approach along the covered 5-Bay feeder apron (Z = 51.5 + zOff), never loose on the open highway!
	local bayApronPos = Vector3.new(doorWorld.X, doorWorld.Y, 51.5 + zOff)

	local function finishFlight()
		if fleetState[player] == st and L.epoch == epoch then
			L.inFlight = math.max(0, (L.inFlight or 1) - 1)
		end
	end

	local started = HubService.MoveEggToHub(player, egg, zoneId, "Lorry", bayApronPos, function()
		if fleetState[player] ~= st or L.epoch ~= epoch or not L.model
			or not L.model.PrimaryPart or not egg.Parent or L.isAway then
			finishFlight()
			if egg.Parent then egg:Destroy() end
			return
		end
		local tw = TweenService:Create(egg, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(doorWorld) })
		tw.Completed:Connect(function()
			finishFlight()
			if not egg.Parent then return end
			if L.bulk or L.isAway or L.epoch ~= epoch then
				egg:Destroy()
			else
				if not TrayManager.PlaceEgg(L.model, egg, slotIndex) then
					egg:Destroy()
				else
					doorActivity(L)
					dipLorry(L)
				end
			end
		end)
		tw:Play()
		if L.bulk then
			doorActivity(L)
			dipLorry(L)
		end
	end)

	if not started then
		table.remove(L.loadedLevels, slotIndex)
		table.remove(L.loadedMults, slotIndex)
		L.loadedCount -= 1
		L.loadedWeight -= weight
		L.inFlight = math.max(0, (L.inFlight or 1) - 1)
		return false
	end
	L.lastLoad = os.clock()
	updateLorryBillboard(player, L)
	return true
end

function LorryService.Depart(player)
	local st = fleetState[player]
	if not st then return false end
	local any = false
	for _, L in ipairs(st.fleet) do
		if not L.isAway and L.loadedWeight > 0 then
			if departLorry(player, L) then any = true end
		end
	end
	return any
end

function LorryService.ForceReturn(player)
	local st = fleetState[player]
	if not st then return false end
	local any = false
	for _, L in ipairs(st.fleet) do
		if L.isAway then
			if forceReturnLorry(player, L) then any = true end
		end
	end
	return any
end

-- V8 FIX: Safe mid-trip upgrade (bumps L.epoch, settles any in-transit payout, no Heartbeat hijack!)
function LorryService.UpgradeLorry(player, amount)
	local data = dataFor(player)
	local st = fleetState[player]
	if not data or not st then return false, "No data" end

	local remaining = LorryData.MaxLevel - st.tier
	if remaining <= 0 then return false, "Max level" end

	local want
	if amount == "max" then
		want = remaining
	else
		local num = tonumber(amount)
		if not num or num ~= num then num = 1 end
		want = math.clamp(math.floor(num), 1, 10000)
	end
	want = math.min(want, remaining)

	local n, cost = 0, 0
	for i = 0, want - 1 do
		local c = LorryData.GetUpgradeCost(st.tier + i)
		if not c or cost + c > data.money then break end
		cost += c
		n += 1
	end
	if n == 0 then
		if not LorryData.GetUpgradeCost(st.tier) then return false, "Max level" end
		return false, "Not enough money"
	end

	local oldPhase = LorryData.GetPhase(st.tier)
	data.money -= cost
	st.tier += n
	data.lorryTier = st.tier
	local bulk = LorryData.IsBulk(st.tier)
	local newPhase = LorryData.GetPhase(st.tier)

	HubService.AbortPlayerEggs(player, "Lorry")
	local lorriesParent = PlotService.GetDynamicFolder(player)

	for _, L in ipairs(st.fleet) do
		settleInTransitPayout(player, L)
		L.epoch += 1
		L.isAway = false
		L.awaySince = nil
		L.pendingDepart = nil
		L.inFlight = 0

		local prevLevels = L.loadedLevels
		local prevMults = L.loadedMults or {}
		local prevWeight = L.loadedWeight
		if L.model then L.model:Destroy() end
		L.fadeOrig = nil
		L.faded = false
		L.doorCloseAt = nil
		L.model, L.label, L.wheelJoints, L.doorJoint = buildLorryModel(st.tier)
		L.wheelAngle = 0
		L.bulk = bulk
		local parkedCF = HubService.GetParkCFrame(L.model, L.index, player)
		L.model:PivotTo(parkedCF)
		L.baseCF = parkedCF
		L.model.Parent = lorriesParent

		L.loadedLevels = prevLevels
		L.loadedMults = prevMults
		L.loadedCount = #prevLevels
		L.loadedWeight = prevWeight
		if not L.bulk then
			for idx, lvl in ipairs(prevLevels) do
				spawnTrayVisualEgg(L, lvl, idx)
			end
		end
		updateLorryBillboard(player, L)
	end

	if onStatEvent then onStatEvent(player, "upgrade", 1) end
	if newPhase > oldPhase and onPhaseChange then
		onPhaseChange(player, newPhase, LorryData.GetPhaseInfo(newPhase).Name)
	end
	return true, n
end

function LorryService.UpgradeHub(player)
	local data = dataFor(player)
	local st = fleetState[player]
	if not data or not st then return false, "No data" end
	local cost = HubData.GetUpgradeCost(st.hubTier, data.lastPayout)
	if not cost then return false, "Max hub level" end
	if data.money < cost then return false, "Not enough money" end

	data.money -= cost
	st.hubTier += 1
	data.lorryHubTier = st.hubTier

	local wantCount = HubData.GetLorryCount(st.hubTier)
	local lorriesParent = PlotService.GetDynamicFolder(player)
	while #st.fleet < wantCount do
		local idx = #st.fleet + 1
		local L = {
			index = idx,
			loadedCount = 0,
			loadedLevels = {},
			loadedMults = {},
			loadedWeight = 0,
			inFlight = 0,
			isAway = false,
			pendingDepart = false,
			epoch = 0,
			lastLoad = os.clock(),
			wheelAngle = 0,
			bulk = LorryData.IsBulk(st.tier),
			faded = false,
		}
		L.model, L.label, L.wheelJoints, L.doorJoint = buildLorryModel(st.tier)
		local parkedCF = HubService.GetParkCFrame(L.model, idx, player)
		L.model:PivotTo(parkedCF)
		L.baseCF = parkedCF
		L.model.Parent = lorriesParent
		table.insert(st.fleet, L)
	end
	LorryService.UpdateBillboard(player)
	if onStatEvent then onStatEvent(player, "upgrade", 1) end
	return true, st.hubTier
end

function LorryService.UpgradeLorrySpeed(player)
	local data = dataFor(player)
	if not data then return false, "No data" end
	local tier = data.lorrySpeedTier or 0
	local cost = GameConfig.GetLorrySpeedCost(tier)
	if not cost then return false, "Max speed level" end
	if data.money < cost then return false, "Not enough money" end
	data.money -= cost
	data.lorrySpeedTier = tier + 1
	if onStatEvent then onStatEvent(player, "upgrade", 1) end
	return true, data.lorrySpeedTier
end

function LorryService.SetAutoDepart(player, on)
	local st = fleetState[player]
	if not st then return false end
	st.autoDepart = on == true
	return true
end

function LorryService.GetAutoDepart(player)
	local st = fleetState[player]
	if not st then return true end
	return st.autoDepart ~= false
end

function LorryService.GetInfo(player)
	local st = fleetState[player]
	local data = dataFor(player)
	local lorrySpeedTier = (data and data.lorrySpeedTier) or 0
	local hubTier = (data and data.lorryHubTier) or 1
	if not st then
		local count = HubData.GetLorryCount(hubTier)
		local perCap = LorryData.GetCapacity(1)
		return {
			tier = 1, capacity = perCap * count, perLorryCapacity = perCap,
			loaded = 0, loadedWeight = 0, loadedCount = 0,
			phase = 1, phaseName = LorryData.Phases[1].Name, bulk = false,
			dockIndex = PlotService.GetPlotIndex(player), isAway = false, autoDepart = true,
			count = count, hubTier = hubTier,
			hubSpeedMult = HubData.GetSpeedMult(hubTier),
			hubCapMult = HubData.GetCapacityMult(hubTier),
			lorrySpeedTier = lorrySpeedTier,
			speedMult = GameConfig.GetLorrySpeedMult(lorrySpeedTier),
			hubUpgradeCost = HubData.GetUpgradeCost(hubTier),
			departIn = nil,
		}
	end
	local phase = LorryData.GetPhase(st.tier)
	local totalWeight, totalCount, allAway = 0, 0, true
	local departIn = nil
	local perCap = perLorryCapacity(player)
	local totalCap = perCap * math.max(1, #st.fleet)
	local speedMult = speedMultFor(player)
	local idleSeconds = GameConfig.LorryIdleDepartSeconds / speedMult
	for _, L in ipairs(st.fleet) do
		totalWeight += L.loadedWeight
		totalCount += L.loadedCount
		if not L.isAway then
			allAway = false
			if st.autoDepart and L.loadedWeight > 0 and L.loadedWeight < perCap then
				local d = math.max(0, idleSeconds - (os.clock() - (L.lastLoad or os.clock())))
				if departIn == nil or d < departIn then departIn = d end
			end
		end
	end
	return {
		tier = st.tier,
		capacity = totalCap,
		perLorryCapacity = perCap,
		loaded = totalWeight,
		loadedWeight = totalWeight,
		loadedCount = totalCount,
		phase = phase,
		phaseName = LorryData.GetPhaseInfo(phase).Name,
		bulk = LorryData.IsBulk(st.tier),
		dockIndex = PlotService.GetPlotIndex(player),
		isAway = allAway,
		autoDepart = st.autoDepart ~= false,
		count = #st.fleet,
		hubTier = st.hubTier,
		hubSpeedMult = HubData.GetSpeedMult(st.hubTier),
		hubCapMult = HubData.GetCapacityMult(st.hubTier),
		lorrySpeedTier = lorrySpeedTier,
		speedMult = speedMult,
		hubUpgradeCost = HubData.GetUpgradeCost(st.hubTier),
		departIn = departIn,
	}
end

-- ===== Lifecycle =====

function LorryService.InitPlayer(player, tier, _legacySlot)
	LorryService.UnloadPlayer(player)
	HubService.EnsurePlotBuilt(player)
	ensureMarket(player)

	local data = dataFor(player)
	local st = {
		tier = math.clamp(math.floor(tier or 1), 1, LorryData.MaxLevel),
		hubTier = math.clamp(math.floor((data and data.lorryHubTier) or 1), 1, HubData.MaxTier),
		autoDepart = true,
		fleet = {},
	}
	fleetState[player] = st

	local wantCount = HubData.GetLorryCount(st.hubTier)
	local lorriesParent = PlotService.GetDynamicFolder(player)
	for i = 1, wantCount do
		local L = {
			index = i,
			loadedCount = 0,
			loadedLevels = {},
			loadedMults = {},
			loadedWeight = 0,
			inFlight = 0,
			isAway = false,
			pendingDepart = false,
			epoch = 0,
			lastLoad = os.clock(),
			wheelAngle = 0,
			bulk = LorryData.IsBulk(st.tier),
			faded = false,
		}
		L.model, L.label, L.wheelJoints, L.doorJoint = buildLorryModel(st.tier)
		local parkedCF = HubService.GetParkCFrame(L.model, i, player)
		L.model:PivotTo(parkedCF)
		L.baseCF = parkedCF
		L.model.Parent = lorriesParent
		table.insert(st.fleet, L)
	end
	LorryService.UpdateBillboard(player)
	startMonitor(player)
end

function LorryService.ResetForRebirth(player)
	local data = dataFor(player)
	local startTier = (data and data.lorryTier) or 1
	LorryService.InitPlayer(player, startTier)
end

function LorryService.UnloadPlayer(player)
	local st = fleetState[player]
	if st then
		for _, L in ipairs(st.fleet) do
			L.epoch += 1
			if L.model then
				TrayManager.ClearTray(L.model)
				L.model:Destroy()
			end
		end
		HubService.AbortPlayerEggs(player, "Lorry")
	end
	fleetState[player] = nil
end

return LorryService
