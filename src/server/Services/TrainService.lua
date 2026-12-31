-- TrainService.lua
-- V8 MASTER: Properly X-Aligned 3D Freight Train on Steel Rails (per player plot)!
-- Fixes:
--  1. Locomotive AND all container cars (Car_1..Car_10) align along the X-axis rails (Z=0 local)
--     instead of stacking sideways across the map!
--  2. All locomotive & car wheels sit at Y = 0.65..0.72 resting right on the steel rails
--     (fixes wheels floating at Y=5.95 in the sky and buried at Y=-1.55 underground!).
--  3. Covered TrainHub (Z = 71..93 + plotZ) encloses BOTH Track A (Z=78) and Track B (Z=86)
--     plus the central platform, and a diagonal steel crossover switch connects Track B -> Track A!
--  4. Safe mid-trip car upgrade (bumps epoch & credits in-transit payout), overhead hopper loading,
--     Cold Silo rapid-drain integration, and smooth ease-in/ease-out driving!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local TrainData = require(ReplicatedStorage.Modules.TrainData)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local HubService = require(ServerScriptService.Services.HubService)
local PlotService = require(ServerScriptService.Services.PlotService)

local TrainService = {}

local trainState = {}  -- [player] = st
local plotTracksBuilt = {} -- [plotIndex] = true

local creditMoney = nil
function TrainService.SetMoneyCallback(fn) creditMoney = fn end

local onPayout = nil
function TrainService.SetPayoutCallback(fn) onPayout = fn end

local onStatEvent = nil
function TrainService.SetStatCallback(fn) onStatEvent = fn end

local TRACK_A_Z = TrainData.Track.A.Z -- 78
local TRACK_B_Z = TrainData.Track.B.Z -- 86
local EAST_X = 560
local WEST_X = TrainData.Track.WestX  -- -95
local PARK_FRONT_X = 372
local HOPPER_X = TrainData.Track.HubDoorX -- 380

local LOCO_COLOR = Color3.fromRGB(165, 52, 42)
local CAR_COLOR = Color3.fromRGB(238, 240, 244)
local RAIL_COLOR = Color3.fromRGB(125, 130, 140)
local SLEEPER_COLOR = Color3.fromRGB(96, 68, 40)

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

local function buildOneTrack(parent, z, name)
	local len = EAST_X - WEST_X
	local cx = (EAST_X + WEST_X) / 2
	makePart({
		Name = name .. "Ballast",
		Size = Vector3.new(len, 0.14, 5.4),
		Color = Color3.fromRGB(118, 114, 110),
		Material = Enum.Material.Slate,
		CFrame = CFrame.new(cx, 0.07, z),
	}, parent)
	for _, s in ipairs({ -1.15, 1.15 }) do
		makePart({
			Name = name .. "Rail",
			Size = Vector3.new(len, 0.24, 0.32),
			Color = RAIL_COLOR,
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(cx, 0.22, z + s),
		}, parent)
	end
	for x = WEST_X + 3, EAST_X - 3, 6 do
		makePart({
			Name = "Sleeper",
			Size = Vector3.new(0.75, 0.16, 3.6),
			Color = SLEEPER_COLOR,
			Material = Enum.Material.Wood,
			CFrame = CFrame.new(x, 0.14, z),
		}, parent)
	end
end

-- Diagonal steel rail crossover switch connecting Track B -> Track A in the east yard!
local function buildCrossoverSwitch(parent, zA, zB)
	local p1 = Vector3.new(350, 0.22, zB)
	local p2 = Vector3.new(372, 0.22, zA)
	local mid = (p1 + p2) / 2
	local len = (p2 - p1).Magnitude
	local cf = CFrame.lookAt(mid, p2)
	makePart({ Name = "SwitchBallast", Size = Vector3.new(4.8, 0.13, len), Color = Color3.fromRGB(118, 114, 110), Material = Enum.Material.Slate, CFrame = cf * CFrame.new(0, -0.14, 0) }, parent)
	for _, s in ipairs({ -1.15, 1.15 }) do
		makePart({ Name = "SwitchRail", Size = Vector3.new(0.32, 0.24, len), Color = RAIL_COLOR, Material = Enum.Material.Metal, CFrame = cf * CFrame.new(s, 0, 0) }, parent)
	end
end

local function ensurePlotTracks(player)
	PlotService.Init()
	local idx = PlotService.GetPlotIndex(player)
	if plotTracksBuilt[idx] then return end
	plotTracksBuilt[idx] = true

	local pf = PlotService.GetPlotFolder(player)
	local zOff = PlotService.GetPlotZ(player)
	local railFolder = Instance.new("Folder")
	railFolder.Name = "RailInfrastructure"
	railFolder.Parent = pf

	local zA = TRACK_A_Z + zOff
	local zB = TRACK_B_Z + zOff
	buildOneTrack(railFolder, zA, "TrackA")
	buildOneTrack(railFolder, zB, "TrackB")
	buildCrossoverSwitch(railFolder, zA, zB)

	-- Covered 2-Track TrainHub enclosing BOTH Track A (78) and Track B (86)!
	local hub = Instance.new("Model")
	hub.Name = "TrainHub"
	local x1, x2 = 356, 412
	local z1, z2 = 71 + zOff, 93 + zOff
	local h = 11.5
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2

	local function mp(props)
		local p = makePart(props, hub)
		p.CanCollide = true
		return p
	end
	mp({ Name = "HubWallN", Size = Vector3.new(x2 - x1, h, 0.8), Color = Color3.fromRGB(240, 234, 218), CFrame = CFrame.new(cx, h / 2 + 0.2, z1) })
	mp({ Name = "HubWallS", Size = Vector3.new(x2 - x1, h, 0.8), Color = Color3.fromRGB(240, 234, 218), CFrame = CFrame.new(cx, h / 2 + 0.2, z2) })
	mp({ Name = "HubRoof", Size = Vector3.new(x2 - x1 + 2, 0.8, z2 - z1 + 1.6), Color = Color3.fromRGB(150, 55, 45), CFrame = CFrame.new(cx, h + 0.6, cz) })
	mp({ Name = "CenterPlatform", Size = Vector3.new(x2 - x1 - 4, 0.55, 3.2), Color = Color3.fromRGB(205, 200, 190), Material = Enum.Material.Concrete, CFrame = CFrame.new(cx, 0.4, (zA + zB) / 2) })

	-- Overhead Hopper Chute from the overpass down onto Track A cars
	makePart({ Name = "LoadingHopper", Size = Vector3.new(5.5, 2.4, 3.6), Color = Color3.fromRGB(230, 175, 45), Material = Enum.Material.Metal, CFrame = CFrame.new(HOPPER_X, 9.2, zA) }, hub)

	local sign = mp({ Name = "HubSign", Size = Vector3.new(0.4, 2.4, 14), Color = Color3.fromRGB(255, 248, 231), CanCollide = false, CFrame = CFrame.new(x1 - 0.5, h - 1.2, cz) })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.Parent = sign
	local sl = Instance.new("TextLabel")
	sl.Size = UDim2.new(1, 0, 1, 0)
	sl.BackgroundTransparency = 1
	sl.Font = Enum.Font.GothamBold
	sl.TextSize = 36
	sl.TextColor3 = Color3.fromRGB(44, 24, 16)
	sl.Text = "TRAIN HUB"
	sl.Parent = sg
	hub.Parent = railFolder

	-- West Rail Market Stop
	local stop = Instance.new("Model")
	stop.Name = "TrainMarketStop"
	local sx = WEST_X + 9
	makePart({ Name = "Platform", Size = Vector3.new(24, 0.55, 3.2), Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete, CanCollide = true, CFrame = CFrame.new(sx, 0.4, (zA + zB) / 2) }, stop)
	makePart({ Name = "Canopy", Size = Vector3.new(24, 0.45, 16), Color = Color3.fromRGB(150, 55, 45), CFrame = CFrame.new(sx, 9.6, (zA + zB) / 2) }, stop)
	for _, px in ipairs({ sx - 9, sx + 9 }) do
		makePart({ Name = "Post", Size = Vector3.new(0.5, 9.2, 0.5), Color = Color3.fromRGB(85, 60, 38), Material = Enum.Material.Wood, CFrame = CFrame.new(px, 4.8, (zA + zB) / 2) }, stop)
	end
	stop.Parent = railFolder
end

-- ===== V8 FIXED 3D Train Model: Strictly Aligned Along X-Axis (Z = 0 local) =====

local function buildTrainModel(cars)
	local model = Instance.new("Model")
	model.Name = "EggTrain"

	-- PrimaryPart at y = 0.34 (rail top height) at the locomotive center (X = 0, Z = 0)!
	local root = makePart({ Name = "Root", Size = Vector3.new(1, 0.4, 1), Transparency = 1, CFrame = CFrame.new(0, 0.34, 0) }, model)
	model.PrimaryPart = root

	local function np(props)
		return makePart(props, model)
	end

	-- Wheel rotation: Cylinder axis is local X; rotating 90 deg around Y points axle along Z (across the rails)!
	local wheelRot = CFrame.Angles(0, math.rad(90), 0)

	-- Locomotive facing -X (west), centered on the track (local Z = 0)!
	np({ Name = "LocoChassis", Size = Vector3.new(12.4, 0.55, 4.4), Color = Color3.fromRGB(45, 48, 54), Material = Enum.Material.Metal, CFrame = CFrame.new(0, 1.15, 0) })
	np({ Name = "LocoBody", Size = Vector3.new(11.4, 3.6, 4.5), Color = LOCO_COLOR, Material = Enum.Material.Metal, CFrame = CFrame.new(0.2, 3.2, 0) })
	np({ Name = "LocoStripe", Size = Vector3.new(11.5, 0.45, 4.56), Color = Color3.fromRGB(245, 195, 55), Material = Enum.Material.Metal, CFrame = CFrame.new(0.2, 2.5, 0) })
	np({ Name = "LocoCab", Size = Vector3.new(4.4, 2.4, 4.4), Color = LOCO_COLOR, Material = Enum.Material.Metal, CFrame = CFrame.new(3.2, 6.1, 0) })
	np({ Name = "LocoRoof", Size = Vector3.new(4.9, 0.4, 4.8), Color = Color3.fromRGB(52, 55, 62), Material = Enum.Material.Metal, CFrame = CFrame.new(3.2, 7.45, 0) })
	np({ Name = "LocoWindow", Size = Vector3.new(0.18, 1.5, 3.6), Color = Color3.fromRGB(135, 205, 240), Material = Enum.Material.Glass, Transparency = 0.2, CFrame = CFrame.new(0.95, 6.15, 0) })
	np({ Name = "LocoNose", Size = Vector3.new(1.5, 2.7, 4.0), Color = LOCO_COLOR, Material = Enum.Material.Metal, CFrame = CFrame.new(-6.1, 2.75, 0) })
	np({ Name = "Chimney", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.7, 0.85, 0.85), Color = Color3.fromRGB(38, 40, 45), Material = Enum.Material.Metal, CFrame = CFrame.new(-3.8, 5.7, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	np({ Name = "LocoLight", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, 1.1, 1.1), Color = Color3.fromRGB(255, 245, 185), Material = Enum.Material.Neon, CFrame = CFrame.new(-6.9, 3.1, 0) })
	np({ Name = "Cowcatcher", Size = Vector3.new(1.1, 1.1, 4.3), Color = Color3.fromRGB(58, 60, 68), Material = Enum.Material.Metal, CFrame = CFrame.new(-6.7, 0.95, 0) * CFrame.Angles(0, 0, math.rad(16)) })

	for _, zSide in ipairs({ -1.25, 1.25 }) do
		for _, wx in ipairs({ -4.2, -1.4, 1.6, 4.4 }) do
			np({
				Name = "LocoWheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.42, 1.35, 1.35),
				Color = Color3.fromRGB(28, 30, 34),
				Material = Enum.Material.Metal,
				CFrame = CFrame.new(wx, 0.92, zSide) * wheelRot,
			})
		end
	end

	-- Container freight cars trailing behind the locomotive along +X (east)!
	local carLen, carGap = 10.5, 1.3
	for c = 1, cars do
		local xOff = 7.0 + (c - 1) * (carLen + carGap) + carLen / 2
		local accent = (c % 2 == 0) and Color3.fromRGB(58, 138, 220) or Color3.fromRGB(76, 175, 80)

		np({ Name = "Coupler_" .. c, Size = Vector3.new(carGap + 0.5, 0.38, 0.55), Color = Color3.fromRGB(55, 58, 65), Material = Enum.Material.Metal, CFrame = CFrame.new(xOff - carLen / 2 - carGap / 2, 1.1, 0) })
		np({ Name = "CarChassis_" .. c, Size = Vector3.new(carLen + 0.4, 0.5, 4.3), Color = Color3.fromRGB(48, 50, 56), Material = Enum.Material.Metal, CFrame = CFrame.new(xOff, 1.15, 0) })
		np({ Name = "Car_" .. c, Size = Vector3.new(carLen, 4.2, 4.4), Color = CAR_COLOR, Material = Enum.Material.Metal, CFrame = CFrame.new(xOff, 3.5, 0) })
		np({ Name = "CarStripe_" .. c, Size = Vector3.new(carLen + 0.06, 0.55, 4.46), Color = accent, Material = Enum.Material.Metal, CFrame = CFrame.new(xOff, 4.4, 0) })
		np({ Name = "CarHatch_" .. c, Size = Vector3.new(carLen * 0.55, 0.25, 2.6), Color = accent, Material = Enum.Material.Metal, CFrame = CFrame.new(xOff, 5.7, 0) })

		for _, zSide in ipairs({ -1.25, 1.25 }) do
			for _, wx in ipairs({ -3.3, 3.3 }) do
				np({
					Name = "CarWheel_" .. c,
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.4, 1.15, 1.15),
					Color = Color3.fromRGB(28, 30, 34),
					Material = Enum.Material.Metal,
					CFrame = CFrame.new(xOff + wx, 0.82, zSide) * wheelRot,
				})
			end
		end
	end

	local anchor = np({ Name = "BillboardAnchor", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(2, 8.2, 0) })
	local bb = Instance.new("BillboardGui")
	bb.Name = "ValuePreview"
	bb.Size = UDim2.new(0, 200, 0, 38)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.AlwaysOnTop = true
	bb.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = Color3.fromRGB(120, 255, 140)
	label.TextStrokeTransparency = 0.3
	label.Text = "Train Ready"
	label.Parent = bb

	model:SetAttribute("TotalLength", 13 + (carLen + carGap) * cars)
	return model, label
end

-- ===== Helpers =====

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

local function computeTrainEggPayout(player, level, bonusMult)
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
		procMult = FactoryService.GetProcessingMultiplier(player, level, "Train")
	end
	return AnimalData.GetEggValue(level, rebirthMult) * eggMult * (bonusMult or 1) * procMult
end

local function getTotalLoadedValue(player)
	local st = trainState[player]
	if not st then return 0 end
	local total = 0
	for i, level in ipairs(st.loadedLevels) do
		local bm = (st.loadedMults and st.loadedMults[i]) or 1
		total += computeTrainEggPayout(player, level, bm)
	end
	return total
end

local function getParkedCF(player)
	return CFrame.new(PARK_FRONT_X, 0.34, TRACK_A_Z + PlotService.GetPlotZ(player))
end

local function fadeTrain(st, alpha, duration)
	if not st or not st.model then return end
	st.faded = (alpha >= 1)
	for _, inst in ipairs(st.model:GetDescendants()) do
		if inst:IsA("BasePart") and inst.Name ~= "Root" and inst.Name ~= "BillboardAnchor" then
			if st.fadeOrig == nil then st.fadeOrig = {} end
			if st.fadeOrig[inst] == nil then st.fadeOrig[inst] = inst.Transparency end
			local target = (alpha >= 1) and 1 or (st.fadeOrig[inst] or 0)
			if duration and duration > 0 then
				TweenService:Create(inst, TweenInfo.new(duration), { Transparency = target }):Play()
			else
				inst.Transparency = target
			end
		end
	end
end

local function driveTrain(st, epoch, duration, evalCF, smooth)
	local startT = os.clock()
	while true do
		if not st.model or not st.model.PrimaryPart or st.epoch ~= epoch then return false end
		local raw = math.clamp((os.clock() - startT) / duration, 0, 1)
		local alpha = smooth and (raw * raw * (3 - 2 * raw)) or raw
		st.model:PivotTo(evalCF(alpha))
		if raw >= 1 then return true end
		RunService.Heartbeat:Wait()
	end
end

function TrainService.UpdateBillboard(player)
	local st = trainState[player]
	if not st or not st.label then return end
	local total = getTotalLoadedValue(player)
	local cap = TrainData.GetCapacity(st.cars)
	if total > 0 then
		st.label.Text = string.format("🚂 $%s (%s / %s)", FormatNumber.fmt(total), FormatNumber.fmtWeight(st.loadedWeight), FormatNumber.fmtWeight(cap))
	else
		st.label.Text = st.isAway and "🚂 Selling Freight..." or string.format("🚂 0 / %s", FormatNumber.fmtWeight(cap))
	end
end

function TrainService.GetInfo(player)
	local st = trainState[player]
	if not st then
		return {
			unlocked = false, cars = 0, capacity = 0, loadedWeight = 0,
			loadedCount = 0, state = "LOCKED", isAway = false, autoDepart = true,
			departIn = nil, carUpgradeCost = nil,
		}
	end
	local cap = TrainData.GetCapacity(st.cars)
	if st.unlocked ~= true then
		return {
			unlocked = false, cars = st.cars, capacity = cap,
			loadedWeight = 0, loadedCount = 0, state = "LOCKED",
			isAway = false, autoDepart = true, departIn = nil, carUpgradeCost = nil,
		}
	end
	local departIn = nil
	if not st.isAway and st.autoDepart and st.loadedWeight > 0 and st.loadedWeight < cap then
		departIn = math.max(0, TrainData.IdleDepartSeconds - (os.clock() - (st.lastLoad or os.clock())))
	end
	return {
		unlocked = true,
		cars = st.cars,
		capacity = cap,
		loadedWeight = st.loadedWeight,
		loadedCount = st.loadedCount,
		state = st.stateName or "PARKED",
		isAway = st.isAway == true,
		autoDepart = st.autoDepart ~= false,
		departIn = departIn,
		carUpgradeCost = TrainData.GetCarUpgradeCost(st.cars),
	}
end

-- ===== Loading & Direct Cold-Silo Drain =====

function TrainService.CanAcceptDirect(player, weight)
	local st = trainState[player]
	if not st or not st.unlocked or st.isAway then return false end
	return (st.loadedWeight + (weight or 1)) <= TrainData.GetCapacity(st.cars)
end

function TrainService.LoadDirectFromSilo(player, level, weight, bonusMult)
	local st = trainState[player]
	if not TrainService.CanAcceptDirect(player, weight) then return false end
	st.loadedMults = st.loadedMults or {}
	table.insert(st.loadedLevels, level)
	table.insert(st.loadedMults, bonusMult or 1)
	st.loadedCount += 1
	st.loadedWeight += weight
	st.lastLoad = os.clock()
	st.stateName = "LOADING"
	TrainService.UpdateBillboard(player)
	return true
end

function TrainService.TryLoadEgg(player, egg, zoneId)
	local EggService = require(ServerScriptService.Services.EggService)
	local st = trainState[player]
	if not st or not st.unlocked or st.isAway then return false end
	local meta = EggService.GetEggInfo(egg)
	if not meta then return false end

	local cap = TrainData.GetCapacity(st.cars)
	local weight = AnimalData.GetEggWeight(meta.level)
	if st.loadedWeight + weight > cap then return false end

	st.loadedMults = st.loadedMults or {}
	table.insert(st.loadedLevels, meta.level)
	table.insert(st.loadedMults, meta.bonusMult or 1)
	st.loadedCount += 1
	st.loadedWeight += weight
	st.inFlight = (st.inFlight or 0) + 1
	EggService.RemoveEggFromTracking(egg)

	local epoch = st.epoch
	local zOff = PlotService.GetPlotZ(player)
	local hopperTop = Vector3.new(HOPPER_X, 6.2, TRACK_A_Z + zOff)
	local carDrop = Vector3.new(HOPPER_X, 4.2, TRACK_A_Z + zOff)

	local function finishFlight()
		if trainState[player] == st and st.epoch == epoch then
			st.inFlight = math.max(0, (st.inFlight or 1) - 1)
		end
	end

	local started = HubService.MoveEggToHub(player, egg, zoneId, "Train", hopperTop, function()
		if trainState[player] ~= st or st.epoch ~= epoch or not st.model or not egg.Parent or st.isAway then
			finishFlight()
			if egg.Parent then egg:Destroy() end
			return
		end
		local tw = TweenService:Create(egg, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(carDrop) })
		tw.Completed:Connect(function()
			finishFlight()
			if egg.Parent then egg:Destroy() end
		end)
		tw:Play()
	end)

	if not started then
		table.remove(st.loadedLevels)
		table.remove(st.loadedMults)
		st.loadedCount -= 1
		st.loadedWeight -= weight
		st.inFlight = math.max(0, (st.inFlight or 1) - 1)
		return false
	end
	st.lastLoad = os.clock()
	st.stateName = "LOADING"
	TrainService.UpdateBillboard(player)
	return true
end

-- ===== Depart / Return along Double Track + Diagonal Crossover Switch =====

local function settleInTransitTrain(player, st)
	if st.inTransitPayout and st.inTransitPayout > 0 then
		local p = st.inTransitPayout
		local e = st.inTransitEggs or 0
		st.inTransitPayout = nil
		st.inTransitEggs = nil
		if creditMoney then creditMoney(player, p) end
		if onStatEvent then
			onStatEvent(player, "sellTrip", 1)
			onStatEvent(player, "eggsShipped", e)
		end
	end
end

function TrainService.Depart(player)
	local st = trainState[player]
	if not st or not st.unlocked or st.isAway then return false end
	if st.loadedWeight <= 0 then return false end
	if (st.inFlight or 0) > 0 then
		st.pendingDepart = true
		return true
	end

	st.pendingDepart = nil
	st.isAway = true
	st.stateName = "SELLING"
	st.epoch += 1
	local epoch = st.epoch
	st.awaySince = os.clock()

	local shippedCount = #st.loadedLevels
	local payout = getTotalLoadedValue(player)
	st.inTransitPayout = payout
	st.inTransitEggs = shippedCount
	st.loadedLevels = {}
	st.loadedMults = {}
	st.loadedCount = 0
	st.loadedWeight = 0
	TrainService.UpdateBillboard(player)

	local speedMult = 1
	local okF, FactoryService = pcall(function()
		return require(ServerScriptService.Services.FactoryService)
	end)
	if okF and FactoryService then
		speedMult = FactoryService.GetLogisticsSpeedMult(player)
	end

	local zOff = PlotService.GetPlotZ(player)
	local zA = TRACK_A_Z + zOff
	local zB = TRACK_B_Z + zOff
	local speed = 44 * speedMult
	local westStop = WEST_X + 10
	local trip = math.clamp((PARK_FRONT_X - westStop) / speed, 2.2, 11)

	task.spawn(function()
		-- Smooth ease-in / ease-out departure west along Track A
		local ok1 = driveTrain(st, epoch, trip, function(t)
			return CFrame.new(PARK_FRONT_X + (westStop - PARK_FRONT_X) * t, 0.34, zA)
		end, true)
		if not ok1 then return end

		fadeTrain(st, 1, 0.45)
		task.wait(0.55)
		if trainState[player] ~= st or st.epoch ~= epoch then return end

		st.inTransitPayout = nil
		st.inTransitEggs = nil
		if creditMoney and payout > 0 then creditMoney(player, payout) end
		if onPayout and payout > 0 then onPayout(player, payout) end
		if onStatEvent then
			onStatEvent(player, "sellTrip", 1)
			onStatEvent(player, "eggsShipped", shippedCount)
		end

		task.wait(TrainData.ReturnTime)
		if trainState[player] ~= st or st.epoch ~= epoch then return end

		-- Return east along Track B facing +X, then follow diagonal crossover switch (350->372) onto Track A!
		st.stateName = "RETURNING"
		local faceEast = CFrame.Angles(0, math.pi, 0)
		st.model:PivotTo(CFrame.new(westStop, 0.34, zB) * faceEast)
		fadeTrain(st, 0, 0.45)
		task.wait(0.3)
		if trainState[player] ~= st or st.epoch ~= epoch then return end

		local switchStartX = 350
		local ok2 = driveTrain(st, epoch, trip * 0.9, function(t)
			return CFrame.new(westStop + (switchStartX - westStop) * t, 0.34, zB) * faceEast
		end, true)
		if not ok2 then return end

		-- Traverse the real diagonal crossover switch rails from Track B to Track A!
		local switchAngle = math.atan2(zA - zB, PARK_FRONT_X - switchStartX)
		local ok3 = driveTrain(st, epoch, 0.95, function(t)
			local x = switchStartX + (PARK_FRONT_X - switchStartX) * t
			local z = zB + (zA - zB) * t
			return CFrame.new(x, 0.34, z) * CFrame.Angles(0, math.pi - switchAngle * math.sin(t * math.pi), 0)
		end, true)
		if not ok3 then return end

		st.model:PivotTo(getParkedCF(player))
		st.isAway = false
		st.stateName = "PARKED"
		st.awaySince = nil
		st.faded = false
		st.lastLoad = os.clock()
		TrainService.UpdateBillboard(player)
	end)
	return true
end

function TrainService.SetAutoDepart(player, on)
	local st = trainState[player]
	if not st then return false end
	st.autoDepart = on == true
	return true
end

function TrainService.UpgradeCars(player)
	local data = dataFor(player)
	local st = trainState[player]
	if not data or not st or not st.unlocked then return false, "Train locked" end
	local cost = TrainData.GetCarUpgradeCost(st.cars)
	if not cost then return false, "Max gerabak" end
	if data.money < cost then return false, "Not enough money" end

	data.money -= cost
	local idx = nil
	for i, c in ipairs(TrainData.CarSteps) do
		if c == st.cars then idx = i end
	end
	st.cars = TrainData.CarSteps[(idx or 1) + 1]
	data.trainCars = st.cars

	-- V8 FIX: Settle any in-transit trip & bump epoch so running loop never hijacks rebuilt train!
	settleInTransitTrain(player, st)
	HubService.AbortPlayerEggs(player, "Train")
	st.epoch += 1
	st.isAway = false
	st.awaySince = nil
	st.inFlight = 0
	st.pendingDepart = nil
	st.stateName = "PARKED"

	if st.model then st.model:Destroy() end
	st.fadeOrig = nil
	st.faded = false
	st.model, st.label = buildTrainModel(st.cars)
	st.model:PivotTo(getParkedCF(player))
	st.model.Parent = PlotService.GetDynamicFolder(player)
	TrainService.UpdateBillboard(player)
	if onStatEvent then onStatEvent(player, "upgrade", 1) end
	return true, st.cars
end

function TrainService.CanUnlock(player)
	local LorryService = require(ServerScriptService.Services.LorryService)
	local data = dataFor(player)
	if not data then return false, "No data" end
	if data.trainUnlocked then return false, "Already unlocked" end
	local lorryInfo = LorryService.GetInfo(player)
	if (lorryInfo.phase or 1) < GameConfig.TrainUnlockLorryPhase then
		return false, "Needs lorry phase " .. GameConfig.TrainUnlockLorryPhase
	end
	if data.totalEarned < GameConfig.TrainUnlockTotalEarned then
		return false, "Needs $" .. FormatNumber.fmt(GameConfig.TrainUnlockTotalEarned) .. " total earned"
	end
	return true
end

function TrainService.UnlockTrain(player)
	local data = dataFor(player)
	local st = trainState[player]
	if not data or not st then return false, "No data" end
	local ok, err = TrainService.CanUnlock(player)
	if not ok then return false, err end

	data.trainUnlocked = true
	st.unlocked = true
	if st.model then st.model:Destroy() end
	st.model, st.label = buildTrainModel(st.cars)
	st.model:PivotTo(getParkedCF(player))
	st.model.Parent = PlotService.GetDynamicFolder(player)
	st.stateName = "PARKED"
	TrainService.UpdateBillboard(player)
	return true
end

local function startMonitor(player)
	local st = trainState[player]
	task.spawn(function()
		while trainState[player] == st do
			task.wait(0.5)
			if trainState[player] ~= st then break end
			local inflight = st.inFlight or 0
			if st.isAway and st.awaySince and (os.clock() - st.awaySince) > 50 then
				settleInTransitTrain(player, st)
				st.epoch += 1
				st.isAway = false
				st.stateName = "PARKED"
				st.awaySince = nil
				if st.model then
					if st.faded then fadeTrain(st, 0, 0) end
					st.model:PivotTo(getParkedCF(player))
				end
				st.faded = false
				TrainService.UpdateBillboard(player)
			elseif not st.isAway and st.unlocked then
				local cap = TrainData.GetCapacity(st.cars)
				if st.pendingDepart and inflight == 0 and st.loadedWeight > 0 then
					st.pendingDepart = nil
					TrainService.Depart(player)
				elseif st.autoDepart and inflight == 0 and st.loadedWeight >= cap then
					TrainService.Depart(player)
				elseif st.autoDepart and inflight == 0 and st.loadedWeight > 0
					and (os.clock() - (st.lastLoad or os.clock())) > TrainData.IdleDepartSeconds then
					TrainService.Depart(player)
				end
			end
		end
	end)
end

function TrainService.InitPlayer(player)
	TrainService.UnloadPlayer(player)
	ensurePlotTracks(player)
	local data = dataFor(player)
	local unlocked = data and data.trainUnlocked == true
	local cars = data and data.trainCars or TrainData.CarSteps[1]
	local st = {
		unlocked = unlocked,
		cars = cars,
		loadedCount = 0,
		loadedLevels = {},
		loadedMults = {},
		loadedWeight = 0,
		inFlight = 0,
		isAway = false,
		autoDepart = true,
		epoch = 0,
		lastLoad = os.clock(),
		stateName = unlocked and "PARKED" or "LOCKED",
		faded = false,
	}
	trainState[player] = st
	if unlocked then
		st.model, st.label = buildTrainModel(st.cars)
		st.model:PivotTo(getParkedCF(player))
		st.model.Parent = PlotService.GetDynamicFolder(player)
		TrainService.UpdateBillboard(player)
	end
	startMonitor(player)
end

function TrainService.ResetForRebirth(player)
	HubService.AbortPlayerEggs(player, "Train")
	TrainService.InitPlayer(player)
end

function TrainService.UnloadPlayer(player)
	local st = trainState[player]
	if st then
		st.epoch += 1
		HubService.AbortPlayerEggs(player, "Train")
		if st.model then st.model:Destroy() end
	end
	trainState[player] = nil
end

return TrainService
