-- ConveyorService.lua
-- V8 MASTER: Per-player multi-plot conveyor belts!
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)
local AnimalData = require(ReplicatedStorage.Modules.AnimalData)

local ConveyorService = {}

local onArrived = nil
function ConveyorService.SetArrivalCallback(fn)
	onArrived = fn
end

local eggQueue = {}
local heldEggs = {}
local activeTweens = {}
local transitCount = {}
local transitWeight = {}
local transitMeta = {}
local lastAttempt = {}

local BASE_QUEUE = GameConfig.MaxBeltQueue or 15

local function collectorSpeedMult(player)
	local ok, AnimalService = pcall(function()
		return require(ServerScriptService.Services.AnimalService)
	end)
	local data = ok and AnimalService and AnimalService.playerData[player]
	local lv = data and data.staff and tonumber(data.staff.Collector) or 0
	return 1 + math.max(0, lv) * 0.20
end

local function beltInfoFor(player)
	local ok, BeltUpgradeService = pcall(function()
		return require(ServerScriptService.Services.BeltUpgradeService)
	end)
	local speedMult = collectorSpeedMult(player)
	local okP, ProgressionService = pcall(function()
		return require(ServerScriptService.Services.ProgressionService)
	end)
	if okP and ProgressionService and player then
		speedMult *= ProgressionService.GetOverdriveMultiplier(player)
	end
	if ok and BeltUpgradeService and player then
		local info = BeltUpgradeService.GetInfo(player)
		if info then
			return math.max(1, info.queueMax), math.max(1, info.weightCap), math.max(1, info.speed * speedMult)
		end
	end
	return BASE_QUEUE, GameConfig.EggWeightCap or 50, (GameConfig.ConveyorSpeed or 8) * speedMult
end

local function eggWeight(egg)
	local w = egg and egg:GetAttribute("EggWeight")
	if type(w) == "number" and w > 0 then return w end
	local lvl = egg and egg:GetAttribute("EggLevel")
	return AnimalData.GetEggWeight(tonumber(lvl) or 1)
end

local function eggValuePerWeight(egg)
	local lvl = egg and egg:GetAttribute("EggLevel")
	local mult = (egg and tonumber(egg:GetAttribute("BonusMult"))) or 1
	local value = AnimalData.GetEggValue(tonumber(lvl) or 1, mult)
	local w = eggWeight(egg)
	if w <= 0 then return 0 end
	return value / w
end

local function getBelt(zoneId, player)
	local PlotService = require(ServerScriptService.Services.PlotService)
	local conv = PlotService.GetConveyorsFolder(player)
	local zf = conv and conv:FindFirstChild(zoneId)
	return zf and zf:FindFirstChild("Belt")
end

local function getBeltTopY(zoneId, player)
	local belt = getBelt(zoneId, player)
	if belt then
		return belt.Position.Y + belt.Size.Y / 2
	end
	local zone = ZoneData.ById[zoneId]
	return (zone and zone.Origin.Y or 0) + 0.5
end

local function getBeltPath(zoneId, player)
	local PlotService = require(ServerScriptService.Services.PlotService)
	local offset = player and PlotService.GetPlotOffset(player) or Vector3.zero
	local zone = ZoneData.ById[zoneId]
	local startPos = zone.Origin + zone.ConveyorStart + offset
	local endPos = zone.Origin + zone.ConveyorEnd + offset
	local dir = endPos - startPos
	if dir.Magnitude < 0.001 then dir = Vector3.new(0, 0, 1) else dir = dir.Unit end
	return startPos, endPos, dir
end

function ConveyorService.GetLaneOffsets(zoneId, player)
	local startPos, endPos = getBeltPath(zoneId, player)
	local beltLength = (endPos - startPos).Magnitude
	local queueMax = beltInfoFor(player)
	local perLane = math.max(4, math.floor((beltLength - 1) / 0.7))
	local lanes = math.clamp(math.ceil(queueMax / perLane), 1, 4)
	local offsets = {}
	for i = 0, lanes - 1 do
		table.insert(offsets, (i - (lanes - 1) / 2) * 0.65)
	end
	return offsets
end

local function queueSpacing(zoneId, player)
	local startPos, endPos = getBeltPath(zoneId, player)
	local beltLength = (endPos - startPos).Magnitude
	local queueMax = beltInfoFor(player)
	return math.clamp((beltLength - 1.0) / math.max(1, queueMax - 1), 0.4, 1.6)
end

local function positionEggInQueue(egg, zoneId, queuePos, player)
	local zone = ZoneData.ById[zoneId]
	if not zone or not egg or not egg.Parent then return end
	local startPos, endPos, dir = getBeltPath(zoneId, player)
	local beltLength = (endPos - startPos).Magnitude
	local travel = math.clamp((queuePos - 1) * queueSpacing(zoneId, player), 0, math.max(0, beltLength - 0.8))
	local base = endPos - dir * travel
	local lane = egg:GetAttribute("BeltLane") or 0
	local right = Vector3.yAxis:Cross(dir)
	if right.Magnitude < 0.01 then right = Vector3.xAxis else right = right.Unit end
	local pos = base + right * lane
	local beltTopY = getBeltTopY(zoneId, player)
	egg.CFrame = CFrame.new(pos.X, beltTopY + egg.Size.Y / 2 + 0.05, pos.Z)
end

local function relayoutQueue(player, zoneId)
	local pq = eggQueue[player]
	local q = pq and pq[zoneId]
	if not q then return end
	for i = #q, 1, -1 do
		if not q[i].egg or not q[i].egg.Parent then
			table.remove(q, i)
		end
	end
	for idx, entry in ipairs(q) do
		positionEggInQueue(entry.egg, zoneId, idx, player)
	end
	local ph = heldEggs[player]
	local h = ph and ph[zoneId]
	if h then
		for i = #h, 1, -1 do
			if not h[i].egg or not h[i].egg.Parent then
				table.remove(h, i)
			else
				positionEggInQueue(h[i].egg, zoneId, #q + i, player)
			end
		end
	end
end

function ConveyorService.GetPlayerQueueCount(zoneId, player)
	local q = eggQueue[player] and eggQueue[player][zoneId]
	if not q then return 0 end
	local n = 0
	for _, entry in ipairs(q) do
		if entry.egg and entry.egg.Parent then n += 1 end
	end
	return n
end

function ConveyorService.GetQueueCount(zoneId, player)
	if player then return ConveyorService.GetPlayerQueueCount(zoneId, player) end
	local n = 0
	for plr in pairs(eggQueue) do
		n += ConveyorService.GetPlayerQueueCount(zoneId, plr)
	end
	return n
end

function ConveyorService.GetQueueWeight(zoneId, player)
	local q = eggQueue[player] and eggQueue[player][zoneId]
	if not q then return 0 end
	local w = 0
	for _, entry in ipairs(q) do
		if entry.egg and entry.egg.Parent then
			w += entry.weight or eggWeight(entry.egg)
		end
	end
	return w
end

function ConveyorService.IsQueueFull(zoneId, player)
	local qMax, wCap = beltInfoFor(player)
	return ConveyorService.GetPlayerQueueCount(zoneId, player) >= qMax
		or ConveyorService.GetQueueWeight(zoneId, player) >= (wCap * 0.85)
end

function ConveyorService.IsAnyQueueFull(player)
	for _, z in ipairs(ZoneData.Zones) do
		if ConveyorService.IsBeltFull(z.Id, player) or ConveyorService.IsQueueFull(z.Id, player) then
			return true
		end
	end
	return false
end

function ConveyorService.GetBeltLoad(zoneId, player)
	local transit = (transitCount[player] and transitCount[player][zoneId]) or 0
	local held = 0
	local h = heldEggs[player] and heldEggs[player][zoneId]
	for _, entry in ipairs(h or {}) do
		if entry.egg and entry.egg.Parent then held += 1 end
	end
	return ConveyorService.GetPlayerQueueCount(zoneId, player) + transit + held
end

function ConveyorService.GetBeltWeight(zoneId, player)
	local w = (transitWeight[player] and transitWeight[player][zoneId]) or 0
	w += ConveyorService.GetQueueWeight(zoneId, player)
	local h = heldEggs[player] and heldEggs[player][zoneId]
	for _, entry in ipairs(h or {}) do
		if entry.egg and entry.egg.Parent then
			w += entry.weight or eggWeight(entry.egg)
		end
	end
	return w
end

function ConveyorService.IsBeltFull(zoneId, player)
	local qMax, wCap = beltInfoFor(player)
	return ConveyorService.GetBeltLoad(zoneId, player) >= qMax
		or ConveyorService.GetBeltWeight(zoneId, player) >= wCap
end

function ConveyorService.StealQueuedEggs(player, maxSteal)
	local stolen = 0
	local pq = eggQueue[player]
	if not pq then return 0 end
	local EggService = require(ServerScriptService.Services.EggService)
	for zoneId, q in pairs(pq) do
		while #q > 0 and stolen < maxSteal do
			local entry = table.remove(q)
			if entry and entry.egg and entry.egg.Parent then
				EggService.RemoveEgg(entry.egg)
				stolen += 1
			end
		end
		relayoutQueue(player, zoneId)
		if stolen >= maxSteal then break end
	end
	return stolen
end

local function tryProcessQueue(player, zoneId)
	local pq = eggQueue[player]
	local q = pq and pq[zoneId]
	if not q or #q == 0 or not onArrived then return end

	local now = os.clock()
	lastAttempt[player] = lastAttempt[player] or {}
	if lastAttempt[player][zoneId] and now - lastAttempt[player][zoneId] < 0.12 then return end
	lastAttempt[player][zoneId] = now

	if #q > 1 then
		table.sort(q, function(a, b)
			local ra, rb = eggValuePerWeight(a.egg), eggValuePerWeight(b.egg)
			if ra == rb then return (a.weight or 1) > (b.weight or 1) end
			return ra > rb
		end)
	end

	local BeltRoutingService = require(ServerScriptService.Services.BeltRoutingService)
	local i = 1
	local loaded = 0
	while i <= #q do
		local entry = q[i]
		if not entry.egg or not entry.egg.Parent then
			table.remove(q, i)
		else
			local canAccept = BeltRoutingService.CanLoadAnywhere(player)
			if canAccept and loaded < 10 and onArrived(player, entry.egg, zoneId) then
				table.remove(q, i)
				loaded += 1
			else
				break
			end
		end
	end

	local ph = heldEggs[player]
	local held = ph and ph[zoneId]
	if held then
		for j = #held, 1, -1 do
			if not held[j].egg or not held[j].egg.Parent then
				table.remove(held, j)
			end
		end
		local qMax, wCap = beltInfoFor(player)
		local moved = true
		while moved and #held > 0 do
			moved = false
			local entry = held[1]
			if ConveyorService.GetPlayerQueueCount(zoneId, player) < qMax
				and (ConveyorService.GetQueueWeight(zoneId, player) + (entry.weight or 1)) <= wCap then
				table.remove(held, 1)
				table.insert(q, entry)
				moved = true
			end
		end
	end
	relayoutQueue(player, zoneId)
end

function ConveyorService.TryProcessAllQueues(player)
	if player then
		for zoneId in pairs(eggQueue[player] or {}) do
			tryProcessQueue(player, zoneId)
		end
		return
	end
	for plr, pq in pairs(eggQueue) do
		for zoneId in pairs(pq) do
			tryProcessQueue(plr, zoneId)
		end
	end
end

function ConveyorService.FlushQueue(player)
	ConveyorService.TryProcessAllQueues(player)
end

local function releaseTransit(egg)
	local tm = transitMeta[egg]
	if not tm then return end
	transitMeta[egg] = nil
	local p, z, w = tm.player, tm.zoneId, tm.weight
	if transitCount[p] then
		transitCount[p][z] = math.max(0, (transitCount[p][z] or 1) - 1)
	end
	if transitWeight[p] then
		transitWeight[p][z] = math.max(0, (transitWeight[p][z] or w) - w)
	end
end

function ConveyorService.OnEggReachEnd(egg, zoneId, player)
	releaseTransit(egg)
	if not egg or not egg.Parent or egg:GetAttribute("InTray") then return end
	if not player or not player.Parent then
		egg:Destroy()
		return
	end

	local weight = eggWeight(egg)
	local level = egg:GetAttribute("EggLevel")
	local qMax, wCap = beltInfoFor(player)

	eggQueue[player] = eggQueue[player] or {}
	eggQueue[player][zoneId] = eggQueue[player][zoneId] or {}
	local q = eggQueue[player][zoneId]

	heldEggs[player] = heldEggs[player] or {}
	heldEggs[player][zoneId] = heldEggs[player][zoneId] or {}
	local held = heldEggs[player][zoneId]

	local pCount = ConveyorService.GetPlayerQueueCount(zoneId, player)
	local pWeight = ConveyorService.GetQueueWeight(zoneId, player)
	if pCount >= qMax or (pWeight + weight) > wCap then
		table.insert(held, { egg = egg, weight = weight, level = level })
		positionEggInQueue(egg, zoneId, #q + #held, player)
		return
	end
	table.insert(q, { egg = egg, weight = weight, level = level })
	positionEggInQueue(egg, zoneId, #q, player)
	tryProcessQueue(player, zoneId)
end

function ConveyorService.MoveEgg(egg, startCFrame, endCFrame, zoneId, player)
	if not egg or not egg.Parent then return end

	local w = eggWeight(egg)
	transitCount[player] = transitCount[player] or {}
	transitCount[player][zoneId] = (transitCount[player][zoneId] or 0) + 1
	transitWeight[player] = transitWeight[player] or {}
	transitWeight[player][zoneId] = (transitWeight[player][zoneId] or 0) + w
	transitMeta[egg] = { player = player, zoneId = zoneId, weight = w }

	egg.Destroying:Connect(function()
		releaseTransit(egg)
	end)

	local distance = (endCFrame.Position - startCFrame.Position).Magnitude
	local _, _, speed = beltInfoFor(player)
	local duration = math.max(0.1, distance / speed)

	local tween = TweenService:Create(
		egg,
		TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
		{ CFrame = endCFrame }
	)
	activeTweens[egg] = tween

	local completed = false
	tween.Completed:Connect(function(playbackState)
		if completed then return end
		completed = true
		activeTweens[egg] = nil
		if playbackState == Enum.PlaybackState.Completed then
			ConveyorService.OnEggReachEnd(egg, zoneId, player)
		else
			releaseTransit(egg)
		end
	end)

	tween:Play()
	return tween
end

function ConveyorService.CancelEgg(egg)
	local tw = activeTweens[egg]
	if tw then
		pcall(function() tw:Cancel() end)
		activeTweens[egg] = nil
	end
	releaseTransit(egg)
end

function ConveyorService.ClearPlayerQueues(player)
	for _, q in pairs(eggQueue[player] or {}) do
		for i = #q, 1, -1 do
			ConveyorService.CancelEgg(q[i].egg)
			if q[i].egg and q[i].egg.Parent then q[i].egg:Destroy() end
		end
	end
	for _, held in pairs(heldEggs[player] or {}) do
		for i = #held, 1, -1 do
			ConveyorService.CancelEgg(held[i].egg)
			if held[i].egg and held[i].egg.Parent then held[i].egg:Destroy() end
		end
	end
	eggQueue[player] = nil
	heldEggs[player] = nil
	transitCount[player] = nil
	transitWeight[player] = nil
	lastAttempt[player] = nil
end

task.spawn(function()
	while true do
		task.wait(0.45)
		ConveyorService.TryProcessAllQueues()
	end
end)

do
	local stripeCache = {}
	local scroll = 0
	RunService.Heartbeat:Connect(function(dt)
		scroll += (GameConfig.ConveyorSpeed or 8) * math.min(dt, 0.1)
		local ok, PlotService = pcall(function()
			return require(ServerScriptService.Services.PlotService)
		end)
		if not ok or not PlotService then return end
		for _, plr in ipairs(Players:GetPlayers()) do
			local convRoot = PlotService.GetConveyorsFolder(plr)
			if convRoot then
				stripeCache[convRoot] = stripeCache[convRoot] or {}
				for zoneId in pairs(ZoneData.ById) do
					local set = stripeCache[convRoot][zoneId]
					if set == nil then
						local conv = convRoot:FindFirstChild(zoneId)
						local belt = conv and conv:FindFirstChild("Belt")
						local startPos, endPos = getBeltPath(zoneId, plr)
						local len = (endPos - startPos).Magnitude
						local stripes = {}
						if conv then
							for _, child in ipairs(conv:GetChildren()) do
								if child.Name == "Stripe" and child:IsA("BasePart") then
									table.insert(stripes, { part = child, baseT = (child.Position - startPos).Magnitude })
								end
							end
						end
						if belt and #stripes > 0 then
							set = { stripes = stripes, startPos = startPos, dir = (endPos - startPos).Unit, length = len, rot = stripes[1].part.CFrame.Rotation }
						else
							set = false
						end
						stripeCache[convRoot][zoneId] = set
					end
					if set and set.length > 1 then
						for _, s in ipairs(set.stripes) do
							if s.part.Parent then
								local t = (s.baseT + scroll) % set.length
								s.part.CFrame = set.rot + (set.startPos + set.dir * t)
							end
						end
					end
				end
			end
		end
	end)
end

return ConveyorService
