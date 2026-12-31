-- HubService.lua
-- V8 MASTER: Multi-Plot Logistics Hub!
-- Per plot:
--  1. Trunk conveyor line (Z = 45 + plotZ) with 3D Egg Grader & Carton Packer Machine (#1)
--     that visually transforms raw eggs into Cartons / Crates / Pallets as they pass!
--  2. Main Junction (X = 286, Z = 45 + plotZ) with FIXED forward arrows (+Z to Lorry, +X to Rail/Air).
--  3. 5-Bay Covered Lorry Loading Terminal (#3) with numbered Bays 1-5, Bay Signal Lights
--     (Green=Loading, Amber=Full, Red=Away), and individual dock feeder chutes!
--  4. Steel Truss Overhead Conveyor Bridge (#3) at X = 380 rising to Y = 10.2 over the Z = 58
--     highway so lorries never collide with the train/air conveyor belt!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ZoneData = require(ReplicatedStorage.Modules.ZoneData)
local TrainData = require(ReplicatedStorage.Modules.TrainData)

local HubService = {}

local TRUNK_Z = 45
local PACKER_X = 272
local RISER_X = 286
local HUB_WEST_X = 282.4
local HUB_EAST_X = 297.6
local ROAD_Z = ZoneData.Dock.CrossRoadZ or 58
local ROAD_TOP = 0.5
local DOCK_REAR_X = 281
local SLOT_GAP = 34
local HUB_HEIGHT = 11.0

local TRAIN_BELT_X = 380
local TRAIN_PLATFORM_Z = TrainData.Track.A.Z - 4 -- 74 (just north of Track A at 78)
local BRIDGE_HEIGHT = 10.2
local HELI_PAD_X = 465
local HELI_PAD_Z = 82

local BELT_COLOR = Color3.fromRGB(48, 52, 58)
local RAIL_COLOR = Color3.fromRGB(225, 175, 42)
local STRIPE_COLOR = Color3.fromRGB(85, 92, 102)
local BODY_COLOR = Color3.fromRGB(240, 234, 218)
local TRIM_COLOR = Color3.fromRGB(150, 55, 45)

local plotBuilt = {}    -- [plotIndex] = true
local allSegments = {}  -- { startPos, dir, length, stripes }
local bayLights = {}    -- [plotIndex] = { [bay] = Part }
local inFlight = {}     -- [player] = { [egg] = branch }

local zoneLocalLorryPaths = {} -- [zoneId] = { {x, y, z}, ... } (local Z, add plotZ)
local zoneLocalTrainPaths = {}
local zoneLocalAirPaths = {}
local zoneLocalSiloPaths = {}

local function makePart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do p[k] = v end
	if parent then p.Parent = parent end
	return p
end

for _, zone in ipairs(ZoneData.Zones) do
	local beltX = zone.Origin.X + zone.ConveyorEnd.X
	local endZ = zone.Origin.Z + zone.ConveyorEnd.Z
	zoneLocalLorryPaths[zone.Id] = {
		{ beltX, 0.95, endZ },
		{ beltX, 0.95, TRUNK_Z },
		{ PACKER_X, 0.95, TRUNK_Z },
		{ RISER_X, 0.95, TRUNK_Z },
		{ RISER_X, 0.95, 51.5 },
	}
	zoneLocalTrainPaths[zone.Id] = {
		{ beltX, 0.95, endZ },
		{ beltX, 0.95, TRUNK_Z },
		{ PACKER_X, 0.95, TRUNK_Z },
		{ TRAIN_BELT_X, 0.95, TRUNK_Z },
		{ TRAIN_BELT_X, BRIDGE_HEIGHT + 0.6, 50.0 },
		{ TRAIN_BELT_X, BRIDGE_HEIGHT + 0.6, 66.0 },
		{ TRAIN_BELT_X, 1.4, TRAIN_PLATFORM_Z },
	}
	zoneLocalAirPaths[zone.Id] = {
		{ beltX, 0.95, endZ },
		{ beltX, 0.95, TRUNK_Z },
		{ PACKER_X, 0.95, TRUNK_Z },
		{ TRAIN_BELT_X, 0.95, TRUNK_Z },
		{ TRAIN_BELT_X, BRIDGE_HEIGHT + 0.6, 50.0 },
		{ TRAIN_BELT_X, BRIDGE_HEIGHT + 0.6, 66.0 },
		{ TRAIN_BELT_X, 1.4, TRAIN_PLATFORM_Z },
		{ HELI_PAD_X - 8, 1.4, HELI_PAD_Z },
	}
	zoneLocalSiloPaths[zone.Id] = {
		{ beltX, 0.95, endZ },
		{ beltX, 0.95, TRUNK_Z },
		{ PACKER_X, 0.95, TRUNK_Z },
		{ RISER_X, 0.95, TRUNK_Z },
		{ RISER_X, 2.2, 34 },
	}
end

local function addSegment(parent, x1, z1, x2, z2, y)
	y = y or 0.25
	local a = Vector3.new(x1, y, z1)
	local b = Vector3.new(x2, y, z2)
	local len = (b - a).Magnitude
	if len < 0.5 then return end
	local dir = (b - a).Unit
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	local alongX = math.abs(dir.X) > 0.5

	makePart({
		Name = "HubBelt",
		Size = alongX and Vector3.new(len, 0.5, 3) or Vector3.new(3, 0.5, len),
		Color = BELT_COLOR,
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(cx, y, cz),
	}, parent)
	for _, s in ipairs({ -1.625, 1.625 }) do
		makePart({
			Name = "HubBeltRail",
			Size = alongX and Vector3.new(len, 0.75, 0.25) or Vector3.new(0.25, 0.75, len),
			Color = RAIL_COLOR,
			CFrame = alongX and CFrame.new(cx, y + 0.125, cz + s) or CFrame.new(cx + s, y + 0.125, cz),
		}, parent)
	end

	local stripes = {}
	local step = 7
	for t = step / 2, len, step do
		local pos = a + dir * t
		local stripe = makePart({
			Name = "HubStripe",
			Size = alongX and Vector3.new(0.35, 0.04, 2.5) or Vector3.new(2.5, 0.04, 0.35),
			Color = STRIPE_COLOR,
			CFrame = CFrame.new(pos.X, y + 0.28, pos.Z),
		}, parent)
		table.insert(stripes, { part = stripe, base = t, y = y + 0.28 })
	end
	table.insert(allSegments, { startPos = a, dir = dir, length = len, stripes = stripes })
end

-- Idea #3: Steel Truss Overhead Conveyor Bridge crossing Z = 58 highway at X = 380!
local function buildOverheadBridge(parent, zOff)
	local bx = TRAIN_BELT_X
	local bridge = Instance.new("Model")
	bridge.Name = "ConveyorOverpass"

	-- Elevated span Z = 49..67 at Y = BRIDGE_HEIGHT
	addSegment(bridge, bx, 49 + zOff, bx, 67 + zOff, BRIDGE_HEIGHT)

	-- Sloped ramps up (45->49) and down (67->74)
	for _, r in ipairs({
		{ z1 = 45 + zOff, y1 = 0.25, z2 = 49 + zOff, y2 = BRIDGE_HEIGHT },
		{ z1 = 67 + zOff, y1 = BRIDGE_HEIGHT, z2 = TRAIN_PLATFORM_Z + zOff, y2 = 0.9 },
	}) do
		local p1 = Vector3.new(bx, r.y1, r.z1)
		local p2 = Vector3.new(bx, r.y2, r.z2)
		local len = (p2 - p1).Magnitude
		local mid = (p1 + p2) / 2
		local cf = CFrame.lookAt(mid, p2)
		makePart({ Name = "BridgeRamp", Size = Vector3.new(3, 0.45, len), Color = BELT_COLOR, Material = Enum.Material.Metal, CFrame = cf }, bridge)
		for _, s in ipairs({ -1.62, 1.62 }) do
			makePart({ Name = "RampRail", Size = Vector3.new(0.24, 0.75, len), Color = RAIL_COLOR, CFrame = cf * CFrame.new(s, 0.15, 0) }, bridge)
		end
	end

	-- 4 steel support pillars clear of the Z=51..65 road!
	for _, pz in ipairs({ 49.5 + zOff, 66.5 + zOff }) do
		for _, px in ipairs({ bx - 1.9, bx + 1.9 }) do
			makePart({
				Name = "BridgePillar",
				Size = Vector3.new(0.55, BRIDGE_HEIGHT, 0.55),
				Color = Color3.fromRGB(70, 76, 86),
				Material = Enum.Material.Metal,
				CanCollide = true,
				CFrame = CFrame.new(px, BRIDGE_HEIGHT / 2, pz),
			}, bridge)
		end
	end
	bridge.Parent = parent
end

-- Idea #1: Physical 3D Egg Grader & Carton Packer Machine straddling the trunk belt!
local function buildPackerMachine(parent, zOff)
	local m = Instance.new("Model")
	m.Name = "EggPackerMachine"
	local px, pz = PACKER_X, TRUNK_Z + zOff

	makePart({ Name = "PackerHousing", Size = Vector3.new(7.5, 4.4, 5.2), Color = Color3.fromRGB(58, 120, 178), Material = Enum.Material.Metal, CanCollide = true, CFrame = CFrame.new(px, 2.6, pz) }, m)
	makePart({ Name = "PackerRoof", Size = Vector3.new(8.0, 0.5, 5.8), Color = Color3.fromRGB(240, 185, 45), Material = Enum.Material.Metal, CFrame = CFrame.new(px, 5.0, pz) }, m)
	makePart({ Name = "ScannerBeam", Size = Vector3.new(0.25, 0.25, 3.6), Color = Color3.fromRGB(80, 255, 160), Material = Enum.Material.Neon, CFrame = CFrame.new(px, 1.9, pz) }, m)

	local sign = makePart({ Name = "PackerSign", Size = Vector3.new(6.8, 1.3, 0.25), Color = Color3.fromRGB(255, 248, 231), CFrame = CFrame.new(px, 5.9, pz - 2.5) }, m)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 180, 0, 34)
	bb.StudsOffset = Vector3.new(0, 1.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 120
	bb.Parent = sign
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromRGB(255, 248, 231)
	lbl.TextStrokeTransparency = 0.2
	lbl.Text = "📦 EGG GRADER & PACKER"
	lbl.Parent = bb

	m.Parent = parent
end

-- Idea #3: 5-Bay Covered Lorry Terminal with numbered Bays 1-5 & Red/Amber/Green dock lights!
local function buildFiveBayTerminal(parent, plotIndex, zOff)
	local model = Instance.new("Model")
	model.Name = "EggHub"
	local hx = (HUB_WEST_X + HUB_EAST_X) / 2
	local rz = ROAD_Z + zOff
	local h = HUB_HEIGHT
	local base = ROAD_TOP

	local function mp(props)
		local p = makePart(props, model)
		p.CanCollide = true
		return p
	end

	-- Main sorting headhouse at X = 290
	mp({ Name = "HubFloor", Size = Vector3.new(16, 0.4, 14), Color = Color3.fromRGB(105, 105, 115), CFrame = CFrame.new(hx, base - 0.2, rz) })
	mp({ Name = "HubWallN", Size = Vector3.new(16, h, 0.8), Color = BODY_COLOR, CFrame = CFrame.new(hx, base + h / 2, rz + 6.8) })
	mp({ Name = "HubWallE", Size = Vector3.new(0.8, h, 13.6), Color = BODY_COLOR, CFrame = CFrame.new(HUB_EAST_X, base + h / 2, rz) })
	mp({ Name = "HubWallS", Size = Vector3.new(16, h, 0.8), Color = BODY_COLOR, CFrame = CFrame.new(hx, base + h / 2, rz - 6.8) })
	mp({ Name = "HubRoof", Size = Vector3.new(17, 0.8, 15), Color = TRIM_COLOR, CFrame = CFrame.new(hx, base + h + 0.4, rz) })

	local sign = mp({ Name = "HubSign", Size = Vector3.new(0.4, 2.2, 11), Color = Color3.fromRGB(255, 248, 231), CanCollide = false, CFrame = CFrame.new(HUB_WEST_X - 0.7, base + h - 1.2, rz) })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.Parent = sign
	local sl = Instance.new("TextLabel")
	sl.Size = UDim2.new(1, 0, 1, 0)
	sl.BackgroundTransparency = 1
	sl.Font = Enum.Font.GothamBold
	sl.TextSize = 28
	sl.TextColor3 = Color3.fromRGB(44, 24, 16)
	sl.Text = "5-BAY LORRY HUB"
	sl.Parent = sg

	-- Side-by-side Loading Canopy & Feeder Conveyor Belt along the north dock apron (Z = 51.5 + zOff)
	local bay1X = DOCK_REAR_X
	local bay5X = DOCK_REAR_X - 4 * SLOT_GAP
	local apronLen = (RISER_X - bay5X) + 8
	local apronCX = (RISER_X + bay5X) / 2
	addSegment(model, RISER_X, 51.5 + zOff, bay5X, 51.5 + zOff, 0.55)

	-- Steel canopy roof shading Bays 1..5
	makePart({
		Name = "BayCanopyRoof",
		Size = Vector3.new(apronLen, 0.45, 7.5),
		Color = TRIM_COLOR,
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(apronCX, 9.4, rz - 4.5),
	}, model)

	bayLights[plotIndex] = {}
	for bay = 1, 5 do
		local rearX = DOCK_REAR_X - (bay - 1) * SLOT_GAP
		-- Canopy column + roller chute + Bay number + Signal Light!
		makePart({
			Name = "BayPillar_" .. bay,
			Size = Vector3.new(0.6, 9.0, 0.6),
			Color = Color3.fromRGB(75, 80, 90),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(rearX + 1.4, 4.7, rz - 6.6),
		}, model)
		makePart({
			Name = "BayChute_" .. bay,
			Size = Vector3.new(2.2, 0.3, 5.2),
			Color = BELT_COLOR,
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(rearX, 0.85, rz - 3.6),
		}, model)
		local light = makePart({
			Name = "BaySignal_" .. bay,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.95, 0.95, 0.95),
			Color = Color3.fromRGB(80, 235, 100),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(rearX + 1.4, 8.5, rz - 5.9),
		}, model)
		bayLights[plotIndex][bay] = light

		local bSign = makePart({
			Name = "BaySign_" .. bay,
			Size = Vector3.new(3.6, 1.2, 0.2),
			Color = Color3.fromRGB(36, 40, 48),
			CFrame = CFrame.new(rearX - 1.2, 8.5, rz - 6.2),
		}, model)
		local bsg = Instance.new("SurfaceGui")
		bsg.Face = Enum.NormalId.Back
		bsg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		bsg.PixelsPerStud = 28
		bsg.Parent = bSign
		local bl = Instance.new("TextLabel")
		bl.Size = UDim2.new(1, 0, 1, 0)
		bl.BackgroundTransparency = 1
		bl.Font = Enum.Font.GothamBold
		bl.TextSize = 24
		bl.TextColor3 = Color3.fromRGB(255, 230, 140)
		bl.Text = "BAY " .. bay
		bl.Parent = bsg
	end

	model.Parent = parent
end

-- V8 FIX: Main Junction arrows now point +Z (toward Lorry Hub at Z=58) and +X (toward Train/Air)!
local function buildJunction(parent, zOff)
	local model = Instance.new("Model")
	model.Name = "MainJunction"
	local jx, jz = RISER_X, TRUNK_Z + zOff

	makePart({
		Name = "JunctionPlate",
		Size = Vector3.new(7, 0.15, 7),
		Color = Color3.fromRGB(70, 76, 86),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(jx, 0.6, jz),
	}, model)
	-- +Z arrow (SOUTH toward Lorry Hub at Z=58!)
	for _, s in ipairs({ -0.9, 0.9 }) do
		makePart({
			Name = "JunctionArrowLorry",
			Size = Vector3.new(0.3, 0.06, 2.2),
			Color = Color3.fromRGB(255, 200, 60),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(jx + s, 0.7, jz + 2.4),
		}, model)
		makePart({
			Name = "JunctionArrowLorryHead",
			Size = Vector3.new(0.5, 0.06, 0.5),
			Color = Color3.fromRGB(255, 200, 60),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(jx + s, 0.7, jz + 3.6) * CFrame.Angles(0, math.rad(45), 0),
		}, model)
	end
	-- +X arrow (EAST toward Train & Air Hub!)
	for _, s in ipairs({ -0.9, 0.9 }) do
		makePart({
			Name = "JunctionArrowEast",
			Size = Vector3.new(2.2, 0.06, 0.3),
			Color = Color3.fromRGB(120, 220, 255),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(jx + 2.4, 0.7, jz + s),
		}, model)
		makePart({
			Name = "JunctionArrowEastHead",
			Size = Vector3.new(0.5, 0.06, 0.5),
			Color = Color3.fromRGB(120, 220, 255),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(jx + 3.6, 0.7, jz + s) * CFrame.Angles(0, math.rad(45), 0),
		}, model)
	end
	model.Parent = parent
end

function HubService.EnsurePlotBuilt(player)
	local PlotService = require(ServerScriptService.Services.PlotService)
	PlotService.Init()
	local idx = PlotService.GetPlotIndex(player)
	if plotBuilt[idx] then return end
	plotBuilt[idx] = true

	local pf = PlotService.GetPlotFolder(player)
	local zOff = PlotService.GetPlotZ(player)
	local hubFolder = Instance.new("Folder")
	hubFolder.Name = "HubNetwork"
	hubFolder.Parent = pf

	local minX, maxX = math.huge, -math.huge
	for _, zone in ipairs(ZoneData.Zones) do
		local beltX = zone.Origin.X + zone.ConveyorEnd.X
		local endZ = zone.Origin.Z + zone.ConveyorEnd.Z
		addSegment(hubFolder, beltX, endZ + zOff, beltX, TRUNK_Z + zOff)
		minX = math.min(minX, beltX)
		maxX = math.max(maxX, beltX)
	end
	addSegment(hubFolder, minX, TRUNK_Z + zOff, maxX, TRUNK_Z + zOff)
	addSegment(hubFolder, RISER_X, TRUNK_Z + zOff, RISER_X, 51.5 + zOff)
	addSegment(hubFolder, TRAIN_BELT_X, TRUNK_Z + zOff, TRAIN_BELT_X, 49 + zOff)
	addSegment(hubFolder, TRAIN_BELT_X, TRAIN_PLATFORM_Z + zOff, HELI_PAD_X - 8, HELI_PAD_Z + zOff)

	buildOverheadBridge(hubFolder, zOff)
	buildPackerMachine(hubFolder, zOff)
	buildFiveBayTerminal(hubFolder, idx, zOff)
	buildJunction(hubFolder, zOff)
end

function HubService.Init()
	local PlotService = require(ServerScriptService.Services.PlotService)
	PlotService.Init()
end

do
	local scroll = 0
	RunService.Heartbeat:Connect(function(dt)
		scroll += 8 * math.min(dt, 0.1)
		for _, seg in ipairs(allSegments) do
			for _, s in ipairs(seg.stripes) do
				if s.part.Parent then
					local t = (s.base + scroll) % seg.length
					local pos = seg.startPos + seg.dir * t
					s.part.CFrame = CFrame.new(pos.X, s.y, pos.Z)
				end
			end
		end
	end)
end

function HubService.SetBayLight(player, bayIndex, status)
	local PlotService = require(ServerScriptService.Services.PlotService)
	local idx = PlotService.GetPlotIndex(player)
	local light = bayLights[idx] and bayLights[idx][bayIndex]
	if not light or not light.Parent then return end
	if status == "AWAY" then
		light.Color = Color3.fromRGB(235, 65, 55)
	elseif status == "FULL" then
		light.Color = Color3.fromRGB(255, 190, 45)
	else
		light.Color = Color3.fromRGB(80, 235, 100)
	end
end

function HubService.GetParkCFrame(model, bayIndex, player)
	local PlotService = require(ServerScriptService.Services.PlotService)
	local zOff = player and PlotService.GetPlotZ(player) or 0
	local bbCF, bbSize = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local bottomToPivot = pivot.Position.Y - (bbCF.Position.Y - bbSize.Y / 2)
	local rear = tonumber(model:GetAttribute("RearExtentZ")) or bbSize.Z / 2
	local slot = math.clamp(math.floor(bayIndex or 1), 1, 5)
	local rearX = DOCK_REAR_X - (slot - 1) * SLOT_GAP
	return CFrame.new(rearX - rear, ROAD_TOP + bottomToPivot + 0.05, ROAD_Z + zOff)
		* CFrame.Angles(0, math.rad(90), 0)
end

function HubService.GetDockRearX(bayIndex)
	local slot = math.clamp(math.floor(bayIndex or 1), 1, 5)
	return DOCK_REAR_X - (slot - 1) * SLOT_GAP
end

function HubService.GetLayout()
	return {
		TRUNK_Z = TRUNK_Z,
		RISER_X = RISER_X,
		ROAD_Z = ROAD_Z,
		ROAD_TOP = ROAD_TOP,
		DOCK_REAR_X = DOCK_REAR_X,
		SLOT_GAP = SLOT_GAP,
		TRAIN_BELT_X = TRAIN_BELT_X,
		TRAIN_PLATFORM_Z = TRAIN_PLATFORM_Z,
		HELI_PAD_X = HELI_PAD_X,
		HELI_PAD_Z = HELI_PAD_Z,
	}
end

local function transitSpeed(player)
	local mult = 1
	local okA, AnimalService = pcall(function()
		return require(ServerScriptService.Services.AnimalService)
	end)
	local data = okA and AnimalService and AnimalService.playerData[player]
	if data and data.staff and data.staff.Collector then
		mult += (tonumber(data.staff.Collector) or 0) * 0.2
	end
	local ok, BeltUpgradeService = pcall(function()
		return require(ServerScriptService.Services.BeltUpgradeService)
	end)
	if ok and BeltUpgradeService and player then
		local info = BeltUpgradeService.GetInfo(player)
		if info then return math.max(22, info.speed * 1.8 * mult) end
	end
	return 24 * mult
end

local function unregister(player, egg)
	local set = inFlight[player]
	if set and set[egg] then
		set[egg] = nil
		if next(set) == nil then inFlight[player] = nil end
	end
end

function HubService.GetInFlightCount(player, branch)
	local set = inFlight[player]
	if not set then return 0 end
	local n = 0
	for _, b in pairs(set) do
		if branch == nil or b == branch then n += 1 end
	end
	return n
end

-- Idea #1: Transform loose round egg into a packed Carton / Crate / Gold Pallet at Packer X!
local function packEggVisual(player, egg)
	if not egg or not egg.Parent or egg:GetAttribute("Packed") then return end
	local okA, AnimalService = pcall(function()
		return require(ServerScriptService.Services.AnimalService)
	end)
	local data = okA and AnimalService and AnimalService.playerData[player]
	local tier = data and tonumber(data.packerTier) or 0
	if tier <= 0 then return end
	egg:SetAttribute("Packed", true)
	egg.Shape = Enum.PartType.Block
	if tier >= 9 then
		egg.Size = Vector3.new(1.5, 1.05, 1.5)
		egg.Color = Color3.fromRGB(240, 190, 55)
		egg.Material = Enum.Material.Metal
	elseif tier >= 6 then
		egg.Size = Vector3.new(1.35, 0.95, 1.35)
		egg.Color = Color3.fromRGB(165, 112, 58)
		egg.Material = Enum.Material.Wood
	else
		egg.Size = Vector3.new(1.15, 0.75, 0.95)
		egg.Color = Color3.fromRGB(218, 188, 140)
		egg.Material = Enum.Material.SmoothPlastic
	end
end

function HubService.MoveEggToHub(player, egg, zoneId, branch, finalPos, onArrive)
	if not egg or not egg.Parent then return false end
	HubService.EnsurePlotBuilt(player)
	local PlotService = require(ServerScriptService.Services.PlotService)
	local zOff = PlotService.GetPlotZ(player)

	local localPath = zoneLocalLorryPaths[zoneId]
	if branch == "Train" then
		localPath = zoneLocalTrainPaths[zoneId]
	elseif branch == "Air" then
		localPath = zoneLocalAirPaths[zoneId]
	elseif branch == "Silo" then
		localPath = zoneLocalSiloPaths[zoneId]
	end

	local points = {}
	local packerStepIdx = nil
	if localPath then
		for idx, wp in ipairs(localPath) do
			table.insert(points, Vector3.new(wp[1], wp[2], wp[3] + zOff))
			if math.abs(wp[1] - PACKER_X) < 0.5 then
				packerStepIdx = idx
			end
		end
	end
	table.insert(points, finalPos)

	local speed = transitSpeed(player)
	inFlight[player] = inFlight[player] or {}
	inFlight[player][egg] = branch or "Lorry"
	egg.Destroying:Connect(function()
		unregister(player, egg)
	end)

	local function runSegment(i)
		if not egg.Parent then return end
		if packerStepIdx and i == packerStepIdx + 1 then
			packEggVisual(player, egg)
		end
		if i > #points then
			unregister(player, egg)
			if onArrive then onArrive() end
			return
		end
		local target = points[i]
		local dist = (target - egg.Position).Magnitude
		if dist < 0.05 then
			runSegment(i + 1)
			return
		end
		local tw = TweenService:Create(egg, TweenInfo.new(math.max(0.04, dist / speed), Enum.EasingStyle.Linear), {
			CFrame = CFrame.new(target),
		})
		tw.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed then
				runSegment(i + 1)
			else
				unregister(player, egg)
			end
		end)
		tw:Play()
	end
	runSegment(1)
	return true
end

function HubService.MoveEggToLorry(player, egg, zoneId, finalPos, onArrive)
	return HubService.MoveEggToHub(player, egg, zoneId, "Lorry", finalPos, onArrive)
end

function HubService.AbortPlayerEggs(player, branch)
	local set = inFlight[player]
	if not set then return end
	for egg, b in pairs(set) do
		if branch == nil or b == branch then
			set[egg] = nil
			if egg.Parent then egg:Destroy() end
		end
	end
	if next(set) == nil then inFlight[player] = nil end
end

HubService.ClearPlayerEggs = HubService.AbortPlayerEggs

return HubService
