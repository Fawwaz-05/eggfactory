-- EconomyService.lua
-- V8 MASTER: Server-authoritative money, Rebirth Research Lab, Golden Yolk Tokens,
-- and full V8 data snapshot for the responsive client UI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local FactoryData = require(ReplicatedStorage.Modules.FactoryData)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local LorryData = require(ReplicatedStorage.Modules.LorryData)
local PlotData = require(ReplicatedStorage.Modules.PlotData)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)

local AnimalService = require(ServerScriptService.Services.AnimalService)
local BeltUpgradeService = require(ServerScriptService.Services.BeltUpgradeService)
local EggService = require(ServerScriptService.Services.EggService)
local LorryService = require(ServerScriptService.Services.LorryService)
local PlayerUpgradeService = require(ServerScriptService.Services.PlayerUpgradeService)

local EconomyService = {}

local function remotes()
	return ReplicatedStorage:FindFirstChild("Remotes")
end

local function fireData(player)
	local re = remotes() and remotes():FindFirstChild("RE_DataUpdate")
	if re then re:FireClient(player, EconomyService.GetSnapshot(player)) end
end

function EconomyService.Notify(player, kind, message)
	local re = remotes() and remotes():FindFirstChild("RE_Notify")
	if re then re:FireClient(player, kind, message) end
end

function EconomyService.AddMoney(player, amount)
	local data = AnimalService.playerData[player]
	if not data then return end
	local num = tonumber(amount)
	if not num or num ~= num or num <= 0 or num == math.huge then return end

	local mult = 1
	local ok, MonetizationService = pcall(function()
		return require(ServerScriptService.Services.MonetizationService)
	end)
	if ok and MonetizationService then
		mult *= MonetizationService.GetPlayerMoneyMultiplier(player)
	end
	local okD, DailyRewardService = pcall(function()
		return require(ServerScriptService.Services.DailyRewardService)
	end)
	if okD and DailyRewardService and DailyRewardService.GetBoostMultiplier then
		mult *= (DailyRewardService.GetBoostMultiplier(player) or 1)
	end
	local okW, WorldEventService = pcall(function()
		return require(ServerScriptService.Services.WorldEventService)
	end)
	if okW and WorldEventService and WorldEventService.GetPartyMoneyMultiplier then
		mult *= (WorldEventService.GetPartyMoneyMultiplier() or 1)
	end
	local okP, ProgressionService = pcall(function()
		return require(ServerScriptService.Services.ProgressionService)
	end)
	if okP and ProgressionService and ProgressionService.GetGemCoinMultiplier then
		mult *= (ProgressionService.GetGemCoinMultiplier(player) or 1)
	end
	local gain = num * mult
	data.money += gain
	data.totalEarned += gain
	fireData(player)
end

-- Idea #15: Spend Golden Yolk Tokens in the Rebirth Research Lab
function EconomyService.HandleLabAction(player, action, skillId)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	if action ~= "buySkill" then return false, "Invalid lab action" end
	if type(skillId) ~= "string" then return false, "Invalid skill" end
	local def = FactoryData.LabById[skillId]
	if not def then return false, "Unknown skill" end

	data.labSkills = data.labSkills or {}
	local cur = math.floor(tonumber(data.labSkills[skillId]) or 0)
	local cost = FactoryData.GetLabSkillCost(skillId, cur)
	if not cost then return false, def.Name .. " is MAX level" end
	local have = math.floor(tonumber(data.goldenYolks) or 0)
	if have < cost then
		return false, "Need " .. cost .. " Golden Yolk (have " .. have .. ")"
	end

	data.goldenYolks = have - cost
	data.labSkills[skillId] = cur + 1

	-- Immediately apply AutoManager side-effect (auto-feed + auto-claim quests)
	if skillId == "AutoManager" then
		data.autoFeeder = true
	end
	return true, { skill = def.Name, level = data.labSkills[skillId] }
end

function EconomyService.GetSnapshot(player)
	local data = AnimalService.playerData[player]
	if not data then return nil end

	local highest = math.max(1, AnimalData.GetHighestOwnedLevel(data.owned, data.starred))
	local lorry = LorryService.GetInfo(player)

	local moneyMult, eggMult = 1, 1
	local ownedPasses = {}
	local okM, MonetizationService = pcall(function()
		return require(ServerScriptService.Services.MonetizationService)
	end)
	if okM and MonetizationService then
		moneyMult = MonetizationService.GetPlayerMoneyMultiplier(player)
		eggMult = MonetizationService.GetPlayerEggValueMultiplier(player)
		ownedPasses = MonetizationService.GetOwnedPassesSnapshot(player) or {}
	end

	local nextTier = LorryData.GetNext(data.lorryTier)
	local ConveyorService = require(ServerScriptService.Services.ConveyorService)
	local beltInfo = BeltUpgradeService.GetInfo(player)
	local walkInfo = PlayerUpgradeService.GetInfo(player)

	local beltQueue = {}
	local beltQueueWeight = {}
	local zoneUsed = {}
	for _, z in ipairs(ZoneData.Zones) do
		beltQueue[z.Id] = ConveyorService.GetPlayerQueueCount(z.Id, player)
		beltQueueWeight[z.Id] = ConveyorService.GetQueueWeight(z.Id, player)
		zoneUsed[z.Id] = AnimalService.GetZoneUsedSlots(player, z.Id)
	end

	local eggEach = AnimalData.GetEggValue(highest, GameConfig.GetRebirthMultiplier(data.rebirthCount)) * eggMult

	local lorryUpgrade = {}
	local lrRemaining = LorryData.MaxLevel - data.lorryTier
	for _, n in ipairs({ 1, 2, 10, 100 }) do
		local want = math.min(n, math.max(0, lrRemaining))
		local cost, k = 0, 0
		for i = 0, want - 1 do
			local c = LorryData.GetUpgradeCost(data.lorryTier + i)
			if not c or cost + c > data.money then break end
			cost += c
			k += 1
		end
		lorryUpgrade[tostring(n)] = { levels = k, cost = k > 0 and cost or nil }
	end
	local maxLevels, maxCost = 0, 0
	for i = 0, math.max(0, lrRemaining) - 1 do
		local c = LorryData.GetUpgradeCost(data.lorryTier + i)
		if not c or maxCost + c > data.money then break end
		maxCost += c
		maxLevels += 1
	end
	lorryUpgrade.max = { levels = maxLevels, cost = maxLevels > 0 and maxCost or nil }

	local plotIdx, plotZ, plotName = 1, 0, "Plot #1"
	local okP, PlotService = pcall(function()
		return require(ServerScriptService.Services.PlotService)
	end)
	if okP and PlotService then
		plotIdx = PlotService.GetPlotIndex(player)
		plotZ = PlotService.GetPlotZ(player)
		local pDef = PlotData.Plots[plotIdx]
		if pDef then plotName = pDef.Name end
	end

	local extra = {}

	local okBR, BeltRoutingService = pcall(function()
		return require(ServerScriptService.Services.BeltRoutingService)
	end)
	if okBR and BeltRoutingService then
		extra.beltStatus = BeltRoutingService.GetStatus(player)
	end

	local okT, TrainService = pcall(function()
		return require(ServerScriptService.Services.TrainService)
	end)
	if okT and TrainService then
		local okInfo, tInfo = pcall(function() return TrainService.GetInfo(player) end)
		if okInfo then extra.trainInfo = tInfo end
	end
	extra.trainUnlockNeed = {
		lorryPhase = GameConfig.TrainUnlockLorryPhase,
		totalEarned = GameConfig.TrainUnlockTotalEarned,
	}
	extra.heliUnlockNeed = GameConfig.HeliUnlockTotalEarned

	local okD, DailyRewardService = pcall(function()
		return require(ServerScriptService.Services.DailyRewardService)
	end)
	if okD and DailyRewardService then
		local okI, dInfo = pcall(function() return DailyRewardService.GetInfo(player) end)
		if okI then extra.daily = dInfo end
	end

	local okQ, QuestService = pcall(function()
		return require(ServerScriptService.Services.QuestService)
	end)
	if okQ and QuestService then
		local okI, qInfo = pcall(function() return QuestService.GetInfo(player) end)
		if okI then extra.quests = qInfo end
	end

	local okF, FactoryService = pcall(function()
		return require(ServerScriptService.Services.FactoryService)
	end)
	if okF and FactoryService then
		local okFS, fSnap = pcall(function() return FactoryService.GetSnapshot(player) end)
		if okFS then extra.factory = fSnap end
	end

	local okW, WorldEventService = pcall(function()
		return require(ServerScriptService.Services.WorldEventService)
	end)
	if okW and WorldEventService then
		local okWS, wSnap = pcall(function() return WorldEventService.GetSnapshot(player) end)
		if okWS then extra.world = wSnap end
	end

	local okPr, ProgressionService = pcall(function()
		return require(ServerScriptService.Services.ProgressionService)
	end)
	if okPr and ProgressionService then
		local okPS, pSnap = pcall(function() return ProgressionService.GetSnapshot(player) end)
		if okPS then extra.sim = pSnap end
	end

	local lorrySpeedTier = data.lorrySpeedTier or 0
	local eggSpeedTier = data.eggSpeedTier or 0
	extra.lorrySpeedTier = lorrySpeedTier
	extra.lorrySpeedMult = GameConfig.GetLorrySpeedMult(lorrySpeedTier)
	extra.lorrySpeedCost = GameConfig.GetLorrySpeedCost(lorrySpeedTier)
	extra.eggSpeedTier = eggSpeedTier
	extra.eggSpeedMult = GameConfig.GetEggSpeedMult(eggSpeedTier)
	extra.eggSpeedCost = GameConfig.GetEggSpeedCost(eggSpeedTier)
	extra.hubTier = data.lorryHubTier or 1
	extra.lorryCount = lorry.count or 1
	extra.hubUpgradeCost = lorry.hubUpgradeCost

	local snap = {
		money = data.money,
		totalEarned = data.totalEarned,
		rebirthCount = data.rebirthCount,
		rebirthMultiplier = GameConfig.GetRebirthMultiplier(data.rebirthCount),
		rebirthRequirement = GameConfig.GetRebirthRequirement(data.rebirthCount, highest),
		rebirthYolkReward = GameConfig.GetRebirthYolkReward(data.rebirthCount, data.totalEarned),
		goldenYolks = math.floor(tonumber(data.goldenYolks) or 0),
		labSkills = data.labSkills or {},
		highestLevel = highest,
		owned = data.owned,
		starred = data.starred or {},
		mutations = data.mutations or {},
		hatchDivert = tonumber(data.hatchDivert) or 0,
		hatchProgress = tonumber(data.hatchProgress) or 0,
		eggsPerHatch = FactoryData.EggsPerHatch,
		zonesUnlocked = data.zonesUnlocked,
		zoneSlots = data.zoneSlots,
		lorryTier = data.lorryTier,
		lorryCapacity = lorry.capacity,
		lorryPerCap = lorry.perLorryCapacity or lorry.capacity,
		lorryLoaded = lorry.loaded,
		lorryLoadedWeight = lorry.loadedWeight or 0,
		lorryLoadedCount = lorry.loadedCount or 0,
		lorryPhase = lorry.phase or 1,
		lorryPhaseName = lorry.phaseName or "Open Tray",
		lorryBulk = lorry.bulk == true,
		lorryDepartIn = lorry.departIn,
		nextLorryCost = nextTier and nextTier.Cost or nil,
		lorryUpgrade = lorryUpgrade,
		lorryIsAway = lorry.isAway == true,
		autoDepart = lorry.autoDepart ~= false,
		beltQueue = beltQueue,
		beltQueueWeight = beltQueueWeight,
		maxBeltQueue = beltInfo.queueMax or GameConfig.MaxBeltQueue or 15,
		beltWeightCap = beltInfo.weightCap or GameConfig.EggWeightCap or 50,
		beltTier = beltInfo.tier or 1,
		beltSpeed = beltInfo.speed or 8,
		beltQueueMax = beltInfo.queueMax or 15,
		beltNextCost = beltInfo.nextCost,
		walkTier = walkInfo.tier or 1,
		walkSpeed = walkInfo.speed or 16,
		walkNextCost = walkInfo.nextCost,
		zoneUsed = zoneUsed,
		eggValueEach = eggEach,
		moneyMultiplier = moneyMult,
		eggValueMultiplier = eggMult,
		ownedPasses = ownedPasses,
		plotIndex = plotIdx,
		plotZ = plotZ,
		plotName = plotName,
		dataReadOnly = data._loadFailed == true,
	}
	for k, v in pairs(extra) do
		snap[k] = v
	end
	return snap
end

local function doRebirthReset(player)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end

	local startLorry = 1
	local okM, MonetizationService = pcall(function()
		return require(ServerScriptService.Services.MonetizationService)
	end)
	if okM and MonetizationService then
		if MonetizationService.GetPassOwned(player, "VIP_Lorry") then
			startLorry = 3
		end
	end

	-- Idea #15: Golden Yolk Tokens + Rebirth Research Lab perks!
	local yolkGain = GameConfig.GetRebirthYolkReward(data.rebirthCount, data.totalEarned)
	data.goldenYolks = math.floor(tonumber(data.goldenYolks) or 0) + yolkGain
	local lab = data.labSkills or {}
	local starterLv = math.clamp(math.floor(tonumber(lab.StarterFlock) or 0), 0, 3)
	local keepBelt = (tonumber(lab.BeltMemory) or 0) >= 1
	local fleetLv = math.clamp(math.floor(tonumber(lab.FleetPermit) or 0), 0, 3)
	local autoMgr = (tonumber(lab.AutoManager) or 0) >= 1

	-- No more softlock to 0 chickens! StarterFlock upgrades starting hens + cash.
	local startMoney = ({ [0] = 0, [1] = 5000, [2] = 25000, [3] = 150000 })[starterLv] or 0
	local startOwned = ({
		[0] = { [1] = 1 },
		[1] = { [2] = 2 },
		[2] = { [3] = 2 },
		[3] = { [4] = 2 },
	})[starterLv] or { [1] = 1 }

	data.money = startMoney
	data.owned = startOwned
	data.starred = {}
	data.mutations = {}
	data.hatchProgress = 0
	data.zonesUnlocked = { Coop = true }
	data.zoneSlots = { Coop = ZoneData.ById.Coop.BaseSlots }
	data.lorryTier = startLorry
	if not keepBelt then
		data.beltTier = 1
		data.cushionTier = 0
		data.siloTier = 0
	end
	data.walkTier = 1
	data.rebirthCount += 1
	data.lorryHubTier = 1 + fleetLv
	data.lorrySpeedTier = 0
	data.eggSpeedTier = 0
	data.beltPriority = "Balanced"
	data.trainUnlocked = false
	data.trainCars = 2
	data.packerTier = 0
	data.machines = {}
	data.autoFeeder = autoMgr
	data.heliUnlocked = false
	data.heliTier = 1
	data.staff = {}
	data.lastPayout = 0

	AnimalService.UnloadPlayer(player)
	local okConv, ConveyorService = pcall(function()
		return require(ServerScriptService.Services.ConveyorService)
	end)
	if okConv and ConveyorService then
		ConveyorService.ClearPlayerQueues(player)
	end
	EggService.UnloadPlayer(player)
	LorryService.ResetForRebirth(player)
	local okTrain, TrainService = pcall(function()
		return require(ServerScriptService.Services.TrainService)
	end)
	if okTrain and TrainService then
		TrainService.ResetForRebirth(player)
	end
	local okF, FactoryService = pcall(function()
		return require(ServerScriptService.Services.FactoryService)
	end)
	if okF and FactoryService then
		FactoryService.ResetForRebirth(player)
	end
	PlayerUpgradeService.ApplySpeed(player)
	LorryService.InitPlayer(player, data.lorryTier, LorryService.GetInfo(player).dockIndex)
	AnimalService.LoadPlayer(player, data)

	EconomyService.Notify(
		player,
		"rebirth",
		"Rebirth #" .. data.rebirthCount .. "! x" .. FormatNumber.fmt(GameConfig.GetRebirthMultiplier(data.rebirthCount))
			.. " mult & +" .. yolkGain .. " Golden Yolk!"
	)
	fireData(player)
	return true
end

function EconomyService.DoRebirth(player)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local highest = AnimalData.GetHighestOwnedLevel(data.owned, data.starred)
	local req = GameConfig.GetRebirthRequirement(data.rebirthCount, highest)
	if data.totalEarned < req then
		return false, "Need $" .. FormatNumber.fmt(req) .. " total earned"
	end
	return doRebirthReset(player)
end

function EconomyService.DoRebirthBypass(player)
	return doRebirthReset(player)
end

return EconomyService
