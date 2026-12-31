-- FactoryService.lua
-- V8 MASTER: Physical 3D builds & server logic per player plot for:
--  #1 Egg Grader & Carton Packer (Lv 0-10)
--  #2 Value-Added Factory Machines (MayoVat, Pasteurizer, Bakery, Gourmet)
--  #4 Cold-Storage Silo Buffer (absorbs overflow eggs & rapid-drains to parked vehicles!)
--  #5 Cargo Air-Freight Helipad & Helicopter (Tier 3 transport, +50% Export bonus!)
--  #6 Feed Mill, Pen Troughs & Auto-Feeder Silo (1.6x lay speed, +25% value)
--  #9 Egg Fragility & Cushioned Belts / Air-Ride Suspension (Lv 0-5)
--  #14 Hired 3D Walking NPC Staff (Collector, Mechanic, Breeder)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local FactoryData = require(ReplicatedStorage.Modules.FactoryData)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)
local HubService = require(ServerScriptService.Services.HubService)
local PlotService = require(ServerScriptService.Services.PlotService)

local FactoryService = {}

local playerState = {} -- [player] = st
local creditMoney = nil
local onPayout = nil
local onStatEvent = nil

function FactoryService.SetMoneyCallback(fn) creditMoney = fn end
function FactoryService.SetPayoutCallback(fn) onPayout = fn end
function FactoryService.SetStatCallback(fn) onStatEvent = fn end

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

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

local function addLabel(part, text, offsetY, width)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, width or 190, 0, 42)
	bb.StudsOffset = Vector3.new(0, offsetY or 2.5, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 160
	bb.Parent = part
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
	bg.BackgroundTransparency = 0.25
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = bg
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -10, 1, -4)
	lbl.Position = UDim2.new(0, 5, 0, 2)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.fromRGB(255, 248, 231)
	lbl.TextWrapped = true
	lbl.Text = text
	lbl.Parent = bg
	return lbl
end

-- ===== Global Value Multiplier from Packer + Factory Machines + Feed =====

function FactoryService.GetProcessingMultiplier(player, level, transportKind)
	local data = dataFor(player)
	if not data then return 1 end
	local mult = FactoryData.GetPackerMult(data.packerTier or 0)
	mult *= FactoryData.GetMachinesMult(data.machines)
	if FactoryService.IsFed(player) then
		mult *= FactoryData.FeedValueMult
	end
	-- Idea #15: Golden Genetics Lab skill (+50% per lv)
	local genLv = (data.labSkills and tonumber(data.labSkills.GoldenGenetics)) or 0
	if genLv > 0 then
		mult *= (1 + genLv * 0.50)
	end
	-- Idea #16: Eggpedia Codex milestone bonus
	local okC, count = pcall(function() return FactoryService.GetCodexCount(player) end)
	if okC and count then
		mult *= FactoryData.GetCodexMult(count)
	end
	-- Idea #11: Dynamic Market Surge bonus
	local okW, WorldEventService = pcall(function()
		return require(ServerScriptService.Services.WorldEventService)
	end)
	if okW and WorldEventService then
		local info = AnimalData.Get(level)
		mult *= WorldEventService.GetMarketMultiplier(info and info.Type, transportKind)
	end
	return mult
end

function FactoryService.GetLogisticsSpeedMult(player)
	local data = dataFor(player)
	if not data then return 1 end
	local mechLv = (data.staff and tonumber(data.staff.Mechanic)) or 0
	local labLv = (data.labSkills and tonumber(data.labSkills.TurboLogistics)) or 0
	return (1 + mechLv * 0.20) * (1 + labLv * 0.25)
end

-- ===== Idea #16: Eggpedia Codex Helper =====

function FactoryService.MarkCodex(player, key)
	local data = dataFor(player)
	if not data or type(key) ~= "string" then return end
	data.codex = data.codex or {}
	data.codex[key] = true
end

function FactoryService.GetCodexCount(player)
	local data = dataFor(player)
	if not data or type(data.codex) ~= "table" then return 0 end
	local n = 0
	for _, v in pairs(data.codex) do
		if v == true then n += 1 end
	end
	return n
end

-- ===== Idea #6: Feed Mill & Troughs =====

function FactoryService.IsFed(player)
	local data = dataFor(player)
	if not data then return false end
	if data.autoFeeder == true then return true end
	if data.labSkills and (tonumber(data.labSkills.AutoManager) or 0) >= 1 then return true end
	local st = playerState[player]
	return (st and (st.feedUntil or 0) > os.clock()) == true
end

function FactoryService.GetFeedRemaining(player)
	local data = dataFor(player)
	if not data then return 0 end
	if data.autoFeeder == true or (data.labSkills and (tonumber(data.labSkills.AutoManager) or 0) >= 1) then
		return FactoryData.FeedDuration
	end
	local st = playerState[player]
	return math.max(0, math.floor(((st and st.feedUntil) or 0) - os.clock()))
end

local function refreshFeedVisuals(player)
	local st = playerState[player]
	if not st then return end
	local fed = FactoryService.IsFed(player)
	if st.feedLabel then
		local data = dataFor(player)
		local auto = data and (data.autoFeeder == true or (data.labSkills and (tonumber(data.labSkills.AutoManager) or 0) >= 1))
		if auto then
			st.feedLabel.Text = "🌾 FEED MILL: AUTO-SILO ON\n1.6x Lay Speed · +25% Value"
		elseif fed then
			st.feedLabel.Text = "🌾 WELL FED (" .. FactoryService.GetFeedRemaining(player) .. "s)\n1.6x Lay Speed · +25% Value"
		else
			st.feedLabel.Text = "🌾 FEED TROUGH EMPTY\nRefill for 1.6x Speed!"
		end
	end
	for _, grain in ipairs(st.troughGrains or {}) do
		if grain.Parent then
			grain.Transparency = fed and 0 or 1
		end
	end
	if st.autoSiloModel then
		local data = dataFor(player)
		local show = data and data.autoFeeder == true
		for _, p in ipairs(st.autoSiloModel:GetDescendants()) do
			if p:IsA("BasePart") then p.Transparency = show and 0 or 0.75 end
		end
	end
end

function FactoryService.RefillFeed(player)
	local st = playerState[player]
	if not st then return false, "Not ready" end
	st.feedUntil = os.clock() + FactoryData.FeedDuration
	refreshFeedVisuals(player)
	return true, FactoryData.FeedDuration
end

function FactoryService.BuyAutoFeeder(player)
	local data = dataFor(player)
	if not data then return false, "No data" end
	if data.autoFeeder then return false, "Already owned" end
	if data.money < FactoryData.AutoFeederCost then return false, "Not enough money" end
	data.money -= FactoryData.AutoFeederCost
	data.autoFeeder = true
	refreshFeedVisuals(player)
	if onStatEvent then onStatEvent(player, "upgrade") end
	return true
end

-- ===== Idea #5: Cargo Air-Freight Helicopter =====

local function buildHelicopterModel()
	local m = Instance.new("Model")
	m.Name = "CargoHeli"
	local root = makePart({ Name = "Root", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, 2.5, 0) }, m)
	m.PrimaryPart = root

	local function wp(props)
		local p = makePart(props, m)
		p.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		return p
	end

	wp({ Name = "Fuselage", Size = Vector3.new(9.5, 3.8, 4.6), Color = Color3.fromRGB(45, 118, 185), Material = Enum.Material.Metal, CFrame = CFrame.new(0, 2.8, 0) })
	wp({ Name = "Cockpit", Shape = Enum.PartType.Ball, Size = Vector3.new(4.4, 3.4, 4.2), Color = Color3.fromRGB(140, 210, 245), Material = Enum.Material.Glass, Transparency = 0.2, CFrame = CFrame.new(-4.0, 2.7, 0) })
	wp({ Name = "CargoPod", Size = Vector3.new(6.8, 2.2, 4.8), Color = Color3.fromRGB(240, 185, 50), Material = Enum.Material.Metal, CFrame = CFrame.new(0.4, 1.3, 0) })
	wp({ Name = "TailBoom", Size = Vector3.new(8.5, 1.1, 1.1), Color = Color3.fromRGB(45, 118, 185), Material = Enum.Material.Metal, CFrame = CFrame.new(8.2, 3.3, 0) })
	wp({ Name = "TailFin", Size = Vector3.new(1.8, 2.8, 0.35), Color = Color3.fromRGB(240, 185, 50), Material = Enum.Material.Metal, CFrame = CFrame.new(12.0, 4.2, 0) })
	for _, zs in ipairs({ -2.1, 2.1 }) do
		wp({ Name = "Skid", Size = Vector3.new(9.2, 0.3, 0.35), Color = Color3.fromRGB(55, 58, 66), Material = Enum.Material.Metal, CFrame = CFrame.new(0, 0.2, zs) })
	end
	wp({ Name = "Mast", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 0.6, 0.6), Color = Color3.fromRGB(55, 58, 66), Material = Enum.Material.Metal, CFrame = CFrame.new(0, 5.1, 0) * CFrame.Angles(0, 0, math.rad(90)) })

	local rotorHub = makePart({ Name = "RotorHub", Size = Vector3.new(0.8, 0.3, 0.8), Color = Color3.fromRGB(40, 42, 48), Anchored = false, CFrame = CFrame.new(0, 5.7, 0) }, m)
	for _, ang in ipairs({ 0, 90 }) do
		local blade = makePart({ Name = "Blade", Size = Vector3.new(16.5, 0.12, 0.85), Color = Color3.fromRGB(32, 34, 38), Anchored = false, CFrame = CFrame.new(0, 5.75, 0) * CFrame.Angles(0, math.rad(ang), 0) }, m)
		local bw = Instance.new("WeldConstraint")
		bw.Part0 = rotorHub
		bw.Part1 = blade
		bw.Parent = blade
	end
	local rj = Instance.new("Motor6D")
	rj.Name = "RotorJoint"
	rj.Part0 = root
	rj.Part1 = rotorHub
	rj.C0 = root.CFrame:ToObjectSpace(rotorHub.CFrame)
	rj.Parent = rotorHub

	local lbl = addLabel(root, "CARGO HELI: READY", 6.2, 185)
	return m, lbl, rj
end

local function updateHeliLabel(player)
	local st = playerState[player]
	local data = dataFor(player)
	if not st or not st.heliLabel then return end
	if not (data and data.heliUnlocked) then
		st.heliLabel.Text = "🚁 AIR FREIGHT PAD (LOCKED)"
		return
	end
	local cap = FactoryData.GetHeliCapacity(data.heliTier or 1)
	if st.heliAway then
		st.heliLabel.Text = "🚁 EXPORTING OVERSEAS..."
	else
		st.heliLabel.Text = string.format("🚁 HELI %s / %s (+50%% Export)", FormatNumber.fmtWeight(st.heliWeight), FormatNumber.fmtWeight(cap))
	end
end

function FactoryService.CanAcceptHeli(player)
	local data = dataFor(player)
	local st = playerState[player]
	if not data or not st or not data.heliUnlocked or st.heliAway then return false end
	return st.heliWeight < FactoryData.GetHeliCapacity(data.heliTier or 1)
end

function FactoryService.LoadEggDataIntoHeli(player, level, weight, bonusMult)
	local data = dataFor(player)
	local st = playerState[player]
	if not data or not st or not data.heliUnlocked or st.heliAway then return false end
	local cap = FactoryData.GetHeliCapacity(data.heliTier or 1)
	if st.heliWeight + weight > cap then return false end
	table.insert(st.heliItems, { level = level, bonusMult = bonusMult or 1 })
	st.heliWeight += weight
	st.heliCount += 1
	st.heliLastLoad = os.clock()
	updateHeliLabel(player)
	return true
end

function FactoryService.TryLoadHeliEgg(player, egg, zoneId)
	local EggService = require(ServerScriptService.Services.EggService)
	local meta = EggService.GetEggInfo(egg)
	if not meta then return false end
	local weight = AnimalData.GetEggWeight(meta.level)
	if not FactoryService.LoadEggDataIntoHeli(player, meta.level, weight, meta.bonusMult) then
		return false
	end
	EggService.RemoveEggFromTracking(egg)
	local st = playerState[player]
	st.heliInFlight += 1
	local zOff = PlotService.GetPlotZ(player)
	local padPos = Vector3.new(465, 2.2, 82 + zOff)
	local epoch = st.heliEpoch
	local ok = HubService.MoveEggToHub(player, egg, zoneId, "Air", padPos, function()
		if playerState[player] == st and st.heliEpoch == epoch then
			st.heliInFlight = math.max(0, st.heliInFlight - 1)
		end
		if egg.Parent then egg:Destroy() end
	end)
	if not ok then
		st.heliInFlight = math.max(0, st.heliInFlight - 1)
	end
	return ok
end

function FactoryService.DepartHeli(player)
	local data = dataFor(player)
	local st = playerState[player]
	if not data or not st or not data.heliUnlocked or st.heliAway then return false end
	if st.heliWeight <= 0 or st.heliInFlight > 0 then return false end

	st.heliAway = true
	st.heliEpoch += 1
	local epoch = st.heliEpoch

	local rebirthMult = GameConfig.GetRebirthMultiplier(data.rebirthCount)
	local eggMult = 1
	local okM, MonetizationService = pcall(function()
		return require(ServerScriptService.Services.MonetizationService)
	end)
	if okM and MonetizationService then
		eggMult = MonetizationService.GetPlayerEggValueMultiplier(player)
	end

	local shippedCount = #st.heliItems
	local payout = 0
	for _, item in ipairs(st.heliItems) do
		local proc = FactoryService.GetProcessingMultiplier(player, item.level, "Heli")
		payout += AnimalData.GetEggValue(item.level, rebirthMult) * eggMult * (item.bonusMult or 1) * proc * FactoryData.HeliExportMult
	end
	st.heliItems = {}
	st.heliWeight = 0
	st.heliCount = 0
	updateHeliLabel(player)

	local zOff = PlotService.GetPlotZ(player)
	local padCF = CFrame.new(465, 2.5, 82 + zOff)
	local speedMult = FactoryService.GetLogisticsSpeedMult(player)

	task.spawn(function()
		local function fly(dur, cfA, cfB)
			local t0 = os.clock()
			while true do
				if playerState[player] ~= st or st.heliEpoch ~= epoch or not st.heliModel or not st.heliModel.PrimaryPart then return false end
				local a = math.clamp((os.clock() - t0) / dur, 0, 1)
				st.heliModel.PrimaryPart.CFrame = cfA:Lerp(cfB, a)
				if st.heliRotor and st.heliRotor.Parent then
					st.heliRotorAngle = (st.heliRotorAngle or 0) + 0.55
					st.heliRotor.C0 = CFrame.new(0, 3.2, 0) * CFrame.Angles(0, st.heliRotorAngle, 0)
				end
				if a >= 1 then return true end
				RunService.Heartbeat:Wait()
			end
		end

		local highPad = padCF + Vector3.new(0, 42, 0)
		local exportPort = CFrame.new(-140, 48, 82 + zOff)
		if not fly(1.6 / speedMult, padCF, highPad) then return end
		if not fly(4.2 / speedMult, highPad, exportPort) then return end

		if creditMoney and payout > 0 then creditMoney(player, payout) end
		if onPayout and payout > 0 then onPayout(player, "AIR EXPORT +$" .. FormatNumber.fmt(payout)) end
		if onStatEvent then
			onStatEvent(player, "sellTrip", 1)
			onStatEvent(player, "eggsShipped", shippedCount)
		end

		task.wait(0.8)
		if playerState[player] ~= st or st.heliEpoch ~= epoch then return end
		local retStart = exportPort * CFrame.Angles(0, math.pi, 0)
		local retHigh = highPad * CFrame.Angles(0, math.pi, 0)
		if not fly(4.0 / speedMult, retStart, retHigh) then return end
		if not fly(1.5 / speedMult, retHigh, padCF) then return end

		st.heliModel:PivotTo(padCF)
		st.heliAway = false
		st.heliLastLoad = os.clock()
		updateHeliLabel(player)
	end)
	return true
end

-- ===== Idea #4: Cold-Storage Silo Buffer =====

local function updateSiloLabel(player)
	local st = playerState[player]
	local data = dataFor(player)
	if not st or not st.siloLabel then return end
	local cap = FactoryData.GetSiloCapacity(data and data.siloTier or 0)
	st.siloLabel.Text = string.format("🧊 COLD SILO Lv%d\n%s / %s", (data and data.siloTier) or 0, FormatNumber.fmtWeight(st.siloWeight), FormatNumber.fmtWeight(cap))
end

function FactoryService.CanAcceptSilo(player)
	local data = dataFor(player)
	local st = playerState[player]
	if not data or not st then return false end
	return st.siloWeight < FactoryData.GetSiloCapacity(data.siloTier or 0)
end

function FactoryService.TryStoreInSilo(player, egg, zoneId)
	local EggService = require(ServerScriptService.Services.EggService)
	local data = dataFor(player)
	local st = playerState[player]
	if not data or not st then return false end
	local meta = EggService.GetEggInfo(egg)
	if not meta then return false end
	local weight = AnimalData.GetEggWeight(meta.level)
	local cap = FactoryData.GetSiloCapacity(data.siloTier or 0)
	if st.siloWeight + weight > cap then return false end

	table.insert(st.siloItems, { level = meta.level, weight = weight, bonusMult = meta.bonusMult or 1 })
	st.siloWeight += weight
	EggService.RemoveEggFromTracking(egg)
	updateSiloLabel(player)

	local zOff = PlotService.GetPlotZ(player)
	local siloDoor = Vector3.new(286, 2.2, 34 + zOff)
	HubService.MoveEggToHub(player, egg, zoneId, "Silo", siloDoor, function()
		if egg.Parent then egg:Destroy() end
	end)
	return true
end

local function drainSiloTick(player)
	local st = playerState[player]
	if not st or #st.siloItems == 0 then return end
	local LorryService = require(ServerScriptService.Services.LorryService)
	local TrainService = require(ServerScriptService.Services.TrainService)

	local drained = 0
	while #st.siloItems > 0 and drained < 15 do
		local item = st.siloItems[1]
		local placed = false
		if FactoryService.CanAcceptHeli(player) then
			placed = FactoryService.LoadEggDataIntoHeli(player, item.level, item.weight, item.bonusMult)
		end
		if not placed and TrainService.CanAcceptDirect and TrainService.CanAcceptDirect(player, item.weight) then
			placed = TrainService.LoadDirectFromSilo(player, item.level, item.weight, item.bonusMult)
		end
		if not placed and LorryService.LoadDirectFromSilo then
			placed = LorryService.LoadDirectFromSilo(player, item.level, item.weight, item.bonusMult)
		end
		if placed then
			table.remove(st.siloItems, 1)
			st.siloWeight = math.max(0, st.siloWeight - item.weight)
			drained += 1
		else
			break
		end
	end
	if drained > 0 then
		updateSiloLabel(player)
	end
end

function FactoryService.QuickSellSilo(player)
	local data = dataFor(player)
	local st = playerState[player]
	if not data or not st or #st.siloItems == 0 then return 0, 0 end

	local rebirthMult = GameConfig.GetRebirthMultiplier(data.rebirthCount)
	local eggMult = 1
	local okM, MonetizationService = pcall(function()
		return require(ServerScriptService.Services.MonetizationService)
	end)
	if okM and MonetizationService then
		eggMult = MonetizationService.GetPlayerEggValueMultiplier(player)
	end

	local count = #st.siloItems
	local payout = 0
	for _, item in ipairs(st.siloItems) do
		local proc = FactoryService.GetProcessingMultiplier(player, item.level, "Lorry")
		payout += AnimalData.GetEggValue(item.level, rebirthMult) * eggMult * (item.bonusMult or 1) * proc
	end
	st.siloItems = {}
	st.siloWeight = 0
	updateSiloLabel(player)

	payout = math.floor(payout + 0.5)
	if creditMoney and payout > 0 then creditMoney(player, payout) end
	if onStatEvent and count > 0 then
		onStatEvent(player, "sellTrip", 1)
		onStatEvent(player, "eggShipped", count)
	end
	return payout, count
end

-- ===== Build 3D Factory, Silo, Helipad, Feed Mill, Troughs & NPC Staff on Plot =====

local function spawnStaffNPC(st, def, zOff)
	local m = Instance.new("Model")
	m.Name = "Staff_" .. def.Id
	local root = makePart({ Name = "Root", Size = Vector3.new(0.5, 0.2, 0.5), Transparency = 1, CFrame = CFrame.new(260, 0.1, 38 + zOff) }, m)
	m.PrimaryPart = root
	makePart({ Name = "Legs", Size = Vector3.new(1.3, 1.5, 0.7), Color = Color3.fromRGB(55, 62, 74), CFrame = CFrame.new(260, 0.85, 38 + zOff) }, m)
	makePart({ Name = "Torso", Size = Vector3.new(1.5, 1.9, 0.8), Color = def.Color, CFrame = CFrame.new(260, 2.55, 38 + zOff) }, m)
	makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.05, 1.05, 1.05), Color = Color3.fromRGB(255, 216, 175), CFrame = CFrame.new(260, 4.0, 38 + zOff) }, m)
	makePart({ Name = "Hat", Size = Vector3.new(1.3, 0.35, 1.3), Color = def.Color, CFrame = CFrame.new(260, 4.55, 38 + zOff) }, m)
	local lbl = addLabel(root, def.Emoji .. " " .. def.Name, 5.4, 165)
	m.Parent = st.folder
	return {
		model = m,
		label = lbl,
		anchor = Vector3.new(def.Id == "Collector" and 220 or (def.Id == "Mechanic" and 272 or -18), 0.1, (def.Id == "Breeder" and -12 or 40) + zOff),
		target = Vector3.new(250, 0.1, 38 + zOff),
	}
end

local function refresh3DMachinesAndStaff(player)
	local st = playerState[player]
	local data = dataFor(player)
	if not st or not data then return end
	local zOff = PlotService.GetPlotZ(player)

	-- Machine vats glow/solidify when unlocked
	for id, vat in pairs(st.machineParts or {}) do
		local owned = data.machines and data.machines[id] == true
		for _, p in ipairs(vat:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Transparency = owned and 0 or 0.72
			end
		end
	end

	-- Cargo Heli visibility
	if st.heliModel then
		local show = data.heliUnlocked == true
		for _, p in ipairs(st.heliModel:GetDescendants()) do
			if p:IsA("BasePart") and p.Name ~= "Root" then
				p.Transparency = show and (p.Name == "Cockpit" and 0.2 or 0) or 1
			end
		end
	end
	updateHeliLabel(player)
	updateSiloLabel(player)
	refreshFeedVisuals(player)

	-- NPC Staff models
	st.staffNPCs = st.staffNPCs or {}
	for _, def in ipairs(FactoryData.Staff) do
		local lv = (data.staff and tonumber(data.staff[def.Id])) or 0
		if lv > 0 and not st.staffNPCs[def.Id] then
			st.staffNPCs[def.Id] = spawnStaffNPC(st, def, zOff)
		end
		if st.staffNPCs[def.Id] then
			if lv <= 0 then
				st.staffNPCs[def.Id].model:Destroy()
				st.staffNPCs[def.Id] = nil
			else
				st.staffNPCs[def.Id].label.Text = def.Emoji .. " " .. def.Name .. " Lv" .. lv
			end
		end
	end
end

local function buildPlotStructures(player, st)
	local zOff = PlotService.GetPlotZ(player)
	local folder = Instance.new("Folder")
	folder.Name = "FactoryStructures"
	folder.Parent = PlotService.GetDynamicFolder(player)
	st.folder = folder

	-- 1. Cold-Storage Silo (#4) at (286, 0, 32 + zOff)
	local silo = Instance.new("Model")
	silo.Name = "ColdStorageSilo"
	makePart({ Name = "SiloPad", Size = Vector3.new(10, 0.4, 10), Color = Color3.fromRGB(130, 136, 144), Material = Enum.Material.Concrete, CanCollide = true, CFrame = CFrame.new(286, 0.2, 32 + zOff) }, silo)
	local tank = makePart({ Name = "SiloTank", Shape = Enum.PartType.Cylinder, Size = Vector3.new(11, 7.6, 7.6), Color = Color3.fromRGB(210, 226, 240), Material = Enum.Material.Metal, CanCollide = true, CFrame = CFrame.new(286, 5.9, 32 + zOff) * CFrame.Angles(0, 0, math.rad(90)) }, silo)
	makePart({ Name = "SiloDome", Shape = Enum.PartType.Ball, Size = Vector3.new(7.6, 4.2, 7.6), Color = Color3.fromRGB(110, 185, 240), Material = Enum.Material.Metal, CFrame = CFrame.new(286, 11.4, 32 + zOff) }, silo)
	makePart({ Name = "ChutePipe", Size = Vector3.new(1.4, 1.2, 10), Color = Color3.fromRGB(90, 100, 112), Material = Enum.Material.Metal, CFrame = CFrame.new(286, 1.2, 38.5 + zOff) }, silo)
	st.siloLabel = addLabel(tank, "🧊 COLD SILO Lv0", 7.8, 185)
	silo.Parent = folder

	-- 2. Factory Processing Hall (#2) at (254, 0, 31 + zOff)
	local hall = Instance.new("Model")
	hall.Name = "FactoryHall"
	makePart({ Name = "HallSlab", Size = Vector3.new(36, 0.4, 14), Color = Color3.fromRGB(115, 118, 126), Material = Enum.Material.Concrete, CanCollide = true, CFrame = CFrame.new(254, 0.2, 31 + zOff) }, hall)
	st.machineParts = {}
	for i, mDef in ipairs(FactoryData.Machines) do
		local mx = 240 + (i - 1) * 9
		local vat = Instance.new("Model")
		vat.Name = "Machine_" .. mDef.Id
		makePart({ Name = "Base", Size = Vector3.new(6.5, 3.6, 6.5), Color = mDef.Color, Material = Enum.Material.Metal, CanCollide = true, CFrame = CFrame.new(mx, 2.0, 31 + zOff) }, vat)
		makePart({ Name = "GlowRing", Size = Vector3.new(6.8, 0.4, 6.8), Color = mDef.Color, Material = Enum.Material.Neon, CFrame = CFrame.new(mx, 3.9, 31 + zOff) }, vat)
		addLabel(vat.PrimaryPart or vat:FindFirstChild("Base"), mDef.Emoji .. " " .. mDef.Name, 3.4, 150)
		vat.Parent = hall
		st.machineParts[mDef.Id] = vat
	end
	hall.Parent = folder

	-- 3. Feed Mill & Auto-Silo (#6) + Pen Troughs
	local mill = Instance.new("Model")
	mill.Name = "FeedMill"
	local millBody = makePart({ Name = "MillBarn", Size = Vector3.new(10, 7.5, 10), Color = Color3.fromRGB(178, 88, 45), Material = Enum.Material.Wood, CanCollide = true, CFrame = CFrame.new(-32, 3.9, 16 + zOff) }, mill)
	makePart({ Name = "MillRoof", Size = Vector3.new(11.2, 0.8, 11.2), Color = Color3.fromRGB(115, 58, 32), CFrame = CFrame.new(-32, 8.0, 16 + zOff) }, mill)
	st.feedLabel = addLabel(millBody, "🌾 FEED MILL", 5.6, 205)
	local feedPrompt = Instance.new("ProximityPrompt")
	feedPrompt.ObjectText = "Farm Feed Mill"
	feedPrompt.ActionText = "Refill All Troughs (Free!)"
	feedPrompt.HoldDuration = 0.2
	feedPrompt.MaxActivationDistance = 14
	feedPrompt.RequiresLineOfSight = false
	feedPrompt.Parent = millBody
	feedPrompt.Triggered:Connect(function(plr)
		if plr == player then
			FactoryService.RefillFeed(player)
			local EconomyService = require(ServerScriptService.Services.EconomyService)
			EconomyService.Notify(player, "daily", "🌾 All feed troughs refilled! 1.6x lay speed active!")
		end
	end)

	local autoSilo = Instance.new("Model")
	autoSilo.Name = "AutoFeederSilo"
	makePart({ Name = "Tower", Shape = Enum.PartType.Cylinder, Size = Vector3.new(10, 5.2, 5.2), Color = Color3.fromRGB(220, 195, 120), Material = Enum.Material.Metal, CFrame = CFrame.new(-40, 5.2, 16 + zOff) * CFrame.Angles(0, 0, math.rad(90)) }, autoSilo)
	autoSilo.Parent = mill
	st.autoSiloModel = autoSilo
	mill.Parent = folder

	-- Troughs inside every zone pen
	st.troughGrains = {}
	for _, z in ipairs(ZoneData.Zones) do
		local tx = z.Origin.X + z.PenSize.X / 2 - 2.2
		local tz = z.Origin.Z - z.PenSize.Z / 2 + 2.4 + zOff
		makePart({ Name = "Trough_" .. z.Id, Size = Vector3.new(2.2, 0.9, 5.2), Color = Color3.fromRGB(125, 82, 44), Material = Enum.Material.Wood, CFrame = CFrame.new(tx, 0.6, tz) }, folder)
		local grain = makePart({ Name = "Grain_" .. z.Id, Size = Vector3.new(1.8, 0.35, 4.7), Color = Color3.fromRGB(245, 205, 75), Material = Enum.Material.Sand, Transparency = 1, CFrame = CFrame.new(tx, 0.95, tz) }, folder)
		table.insert(st.troughGrains, grain)
	end

	-- 4. Hatchery Incubator Dome (#7) at (-32, 0, -12 + zOff)
	local hatch = Instance.new("Model")
	hatch.Name = "HatcheryDome"
	makePart({ Name = "HatchBase", Size = Vector3.new(12, 0.6, 12), Color = Color3.fromRGB(235, 238, 245), Material = Enum.Material.Marble, CanCollide = true, CFrame = CFrame.new(-32, 0.3, -12 + zOff) }, hatch)
	local dome = makePart({ Name = "GlassDome", Shape = Enum.PartType.Ball, Size = Vector3.new(10.5, 9.5, 10.5), Color = Color3.fromRGB(150, 225, 255), Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = true, CFrame = CFrame.new(-32, 3.8, -12 + zOff) }, hatch)
	makePart({ Name = "WarmCore", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 3.2, 2.6), Color = Color3.fromRGB(255, 195, 70), Material = Enum.Material.Neon, CFrame = CFrame.new(-32, 2.4, -12 + zOff) }, hatch)
	addLabel(dome, "🧬 HATCHERY & MUTATIONS", 6.2, 195)
	hatch.Parent = folder

	-- 5. Cargo Air-Freight Helipad (#5) at (465, 0, 82 + zOff)
	local pad = Instance.new("Model")
	pad.Name = "CargoHelipad"
	makePart({ Name = "HeliSlab", Size = Vector3.new(24, 0.5, 24), Color = Color3.fromRGB(68, 72, 80), Material = Enum.Material.Concrete, CanCollide = true, CFrame = CFrame.new(465, 0.25, 82 + zOff) }, pad)
	makePart({ Name = "HeliRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 18, 18), Color = Color3.fromRGB(245, 195, 45), CFrame = CFrame.new(465, 0.52, 82 + zOff) * CFrame.Angles(0, 0, math.rad(90)) }, pad)
	makePart({ Name = "H_L", Size = Vector3.new(1.2, 0.14, 8), Color = Color3.fromRGB(255, 255, 255), CFrame = CFrame.new(462.2, 0.53, 82 + zOff) }, pad)
	makePart({ Name = "H_R", Size = Vector3.new(1.2, 0.14, 8), Color = Color3.fromRGB(255, 255, 255), CFrame = CFrame.new(467.8, 0.53, 82 + zOff) }, pad)
	makePart({ Name = "H_Mid", Size = Vector3.new(5.6, 0.14, 1.2), Color = Color3.fromRGB(255, 255, 255), CFrame = CFrame.new(465, 0.53, 82 + zOff) }, pad)
	pad.Parent = folder

	st.heliModel, st.heliLabel, st.heliRotor = buildHelicopterModel()
	st.heliModel:PivotTo(CFrame.new(465, 2.5, 82 + zOff))
	st.heliModel.Parent = folder
end

-- ===== Remote Actions Dispatcher (RF_FactoryAction) =====

function FactoryService.HandleAction(player, action, arg)
	local data = dataFor(player)
	local st = playerState[player]
	if not data or not st then return false, "No data" end

	if action == "upgradePacker" then
		local cur = data.packerTier or 0
		local cost = FactoryData.GetPackerCost(cur)
		if not cost then return false, "Max Packer tier" end
		if data.money < cost then return false, "Not enough money" end
		data.money -= cost
		data.packerTier = cur + 1
		if onStatEvent then onStatEvent(player, "upgrade", 1) end
		return true, data.packerTier

	elseif action == "buyMachine" then
		local def = type(arg) == "string" and FactoryData.MachineById[arg]
		if not def then return false, "Invalid machine" end
		data.machines = data.machines or {}
		if data.machines[def.Id] then return false, "Already owned" end
		if data.money < def.Cost then return false, "Not enough money" end
		data.money -= def.Cost
		data.machines[def.Id] = true
		refresh3DMachinesAndStaff(player)
		if onStatEvent then onStatEvent(player, "upgrade", 1) end
		return true, def.Name

	elseif action == "upgradeSilo" then
		local cur = data.siloTier or 0
		local cost = FactoryData.GetSiloCost(cur)
		if not cost then return false, "Max Silo tier" end
		if data.money < cost then return false, "Not enough money" end
		data.money -= cost
		data.siloTier = cur + 1
		updateSiloLabel(player)
		if onStatEvent then onStatEvent(player, "upgrade", 1) end
		return true, data.siloTier

	elseif action == "upgradeCushion" then
		local cur = data.cushionTier or 0
		local cost = FactoryData.GetCushionCost(cur)
		if not cost then return false, "Max Cushion tier" end
		if data.money < cost then return false, "Not enough money" end
		data.money -= cost
		data.cushionTier = cur + 1
		if onStatEvent then onStatEvent(player, "upgrade", 1) end
		return true, data.cushionTier

	elseif action == "refillFeed" then
		return FactoryService.RefillFeed(player)

	elseif action == "buyAutoFeeder" then
		return FactoryService.BuyAutoFeeder(player)

	elseif action == "unlockHeli" then
		if data.heliUnlocked then return false, "Already unlocked" end
		if not data.trainUnlocked then return false, "Unlock Egg Train first" end
		if data.totalEarned < GameConfig.HeliUnlockTotalEarned then
			return false, "Need $" .. FormatNumber.fmt(GameConfig.HeliUnlockTotalEarned) .. " total earned"
		end
		data.heliUnlocked = true
		data.heliTier = math.max(1, data.heliTier or 1)
		refresh3DMachinesAndStaff(player)
		return true

	elseif action == "upgradeHeli" then
		if not data.heliUnlocked then return false, "Unlock Air Freight first" end
		local cur = data.heliTier or 1
		local cost = FactoryData.GetHeliUpgradeCost(cur)
		if not cost then return false, "Max Heli tier" end
		if data.money < cost then return false, "Not enough money" end
		data.money -= cost
		data.heliTier = cur + 1
		updateHeliLabel(player)
		if onStatEvent then onStatEvent(player, "upgrade", 1) end
		return true, data.heliTier

	elseif action == "departHeli" then
		return FactoryService.DepartHeli(player)

	elseif action == "toggleHeliAuto" then
		st.heliAuto = (arg == true)
		return true, st.heliAuto

	elseif action == "hireStaff" then
		local def = type(arg) == "string" and FactoryData.StaffById[arg]
		if not def then return false, "Invalid staff" end
		data.staff = data.staff or {}
		local cur = tonumber(data.staff[def.Id]) or 0
		local cost = FactoryData.GetStaffCost(def.Id, cur)
		if not cost then return false, "Max staff level" end
		if data.money < cost then return false, "Not enough money" end
		data.money -= cost
		data.staff[def.Id] = cur + 1
		refresh3DMachinesAndStaff(player)
		if onStatEvent then onStatEvent(player, "upgrade", 1) end
		return true, data.staff[def.Id]

	elseif action == "buyGuardDog" then
		if data.guardDog then return false, "Already adopted" end
		if data.money < FactoryData.GuardDogCost then return false, "Not enough money" end
		data.money -= FactoryData.GuardDogCost
		data.guardDog = true
		local okV, WorldEventService = pcall(function()
			return require(ServerScriptService.Services.WorldEventService)
		end)
		if okV and WorldEventService and WorldEventService.EnsureGuardDog then
			WorldEventService.EnsureGuardDog(player)
		end
		if onStatEvent then onStatEvent(player, "upgrade", 1) end
		return true
	end

	return false, "Unknown factory action"
end

function FactoryService.GetSnapshot(player)
	local data = dataFor(player)
	local st = playerState[player]
	if not data then return {} end
	local packerTier = data.packerTier or 0
	local siloTier = data.siloTier or 0
	local cushionTier = data.cushionTier or 0
	local heliTier = data.heliTier or 1
	local heliCap = FactoryData.GetHeliCapacity(heliTier)
	return {
		packerTier = packerTier,
		packerName = FactoryData.PackerNames[packerTier] or "Raw",
		packerMult = FactoryData.GetPackerMult(packerTier),
		packerNextCost = FactoryData.GetPackerCost(packerTier),
		machines = data.machines or {},
		machinesMult = FactoryData.GetMachinesMult(data.machines),
		siloTier = siloTier,
		siloWeight = st and st.siloWeight or 0,
		siloCap = FactoryData.GetSiloCapacity(siloTier),
		siloNextCost = FactoryData.GetSiloCost(siloTier),
		cushionTier = cushionTier,
		crackChance = FactoryData.GetCrackChance(data.beltTier or 1, cushionTier),
		cushionMult = FactoryData.GetCushionIntactMult(cushionTier),
		cushionNextCost = FactoryData.GetCushionCost(cushionTier),
		isFed = FactoryService.IsFed(player),
		feedRemaining = FactoryService.GetFeedRemaining(player),
		autoFeeder = data.autoFeeder == true,
		heliUnlocked = data.heliUnlocked == true,
		heliTier = heliTier,
		heliWeight = st and st.heliWeight or 0,
		heliCap = heliCap,
		heliAway = st and st.heliAway == true or false,
		heliAuto = (not st) or st.heliAuto ~= false,
		heliNextCost = FactoryData.GetHeliUpgradeCost(heliTier),
		staff = data.staff or {},
		guardDog = data.guardDog == true,
		codex = data.codex or {},
		codexCount = FactoryService.GetCodexCount(player),
		codexMult = FactoryData.GetCodexMult(FactoryService.GetCodexCount(player)),
	}
end

-- ===== Lifecycle & Background Loops =====

function FactoryService.InitPlayer(player)
	FactoryService.UnloadPlayer(player)
	local st = {
		siloItems = {},
		siloWeight = 0,
		heliItems = {},
		heliWeight = 0,
		heliCount = 0,
		heliAway = false,
		heliAuto = true,
		heliEpoch = 0,
		heliInFlight = 0,
		heliLastLoad = os.clock(),
		feedUntil = os.clock() + 90, -- start players with 90s fresh feed!
		staffNPCs = {},
	}
	playerState[player] = st
	buildPlotStructures(player, st)
	refresh3DMachinesAndStaff(player)

	task.spawn(function()
		while playerState[player] == st do
			task.wait(0.6)
			if playerState[player] ~= st then break end
			drainSiloTick(player)
			refreshFeedVisuals(player)

			local data = dataFor(player)
			if data and data.heliUnlocked and not st.heliAway and st.heliAuto and st.heliInFlight == 0 and st.heliWeight > 0 then
				local cap = FactoryData.GetHeliCapacity(data.heliTier or 1)
				if st.heliWeight >= cap or (os.clock() - (st.heliLastLoad or os.clock())) >= FactoryData.HeliIdleDepartSeconds then
					FactoryService.DepartHeli(player)
				end
			end
		end
	end)
end

function FactoryService.ResetForRebirth(player)
	local st = playerState[player]
	if not st then return end
	st.siloItems = {}
	st.siloWeight = 0
	st.heliItems = {}
	st.heliWeight = 0
	st.heliCount = 0
	st.heliAway = false
	st.heliEpoch += 1
	st.heliInFlight = 0
	st.feedUntil = os.clock() + 90
	if st.heliModel then
		st.heliModel:PivotTo(CFrame.new(465, 2.5, 82 + PlotService.GetPlotZ(player)))
	end
	refresh3DMachinesAndStaff(player)
end

function FactoryService.UnloadPlayer(player)
	local st = playerState[player]
	if st then
		st.heliEpoch += 1
		if st.folder then st.folder:Destroy() end
	end
	playerState[player] = nil
end

-- Walk hired 3D NPC staff gently around their work stations
RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for _, st in pairs(playerState) do
		for _, npc in pairs(st.staffNPCs or {}) do
			if npc.model and npc.model.Parent then
				local pos = npc.model:GetPivot().Position
				local to = Vector3.new(npc.target.X - pos.X, 0, npc.target.Z - pos.Z)
				if to.Magnitude < 0.6 then
					local ang = math.random() * math.pi * 2
					local r = 4 + math.random() * 8
					npc.target = Vector3.new(npc.anchor.X + math.cos(ang) * r, 0.1, npc.anchor.Z + math.sin(ang) * r)
				else
					local dir = to.Unit
					local step = math.min(to.Magnitude, 4.5 * dt)
					local np = Vector3.new(pos.X + dir.X * step, 0.1, pos.Z + dir.Z * step)
					npc.model:PivotTo(CFrame.new(np) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0))
				end
			end
		end
	end
end)

return FactoryService