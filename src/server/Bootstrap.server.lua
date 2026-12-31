-- Bootstrap.server.lua
-- V8 MASTER: Wires ALL services (multi-plot farms, 5-bay logistics, factory processing,
-- cargo air freight, feed mill, hatchery, star evolution, contracts, market ticker,
-- weather/day-night, fox pest & guard dog, farm ATV, rebirth research lab, codex),
-- hardens DataStore (retry + wipe guard + session lock + parallel BindToClose),
-- and adds NaN + rate-limit security on every remote!

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)

local Services = script.Parent.Services
local PlotService = require(Services.PlotService)
local HubService = require(Services.HubService)
local AnimalService = require(Services.AnimalService)
local EggService = require(Services.EggService)
local ConveyorService = require(Services.ConveyorService)
local BeltRoutingService = require(Services.BeltRoutingService)
local LorryService = require(Services.LorryService)
local TrainService = require(Services.TrainService)
local FactoryService = require(Services.FactoryService)
local WorldEventService = require(Services.WorldEventService)
local EconomyService = require(Services.EconomyService)
local MonetizationService = require(Services.MonetizationService)
local BeltUpgradeService = require(Services.BeltUpgradeService)
local PlayerUpgradeService = require(Services.PlayerUpgradeService)
local CageManager = require(Services.CageManager)
local QuestService = require(Services.QuestService)
local DailyRewardService = require(Services.DailyRewardService)
local LeaderboardService = require(Services.LeaderboardService)
local RoamingAnimalService = require(Services.RoamingAnimalService)
local SideAreaService = require(Services.SideAreaService)
local ProgressionService = require(Services.ProgressionService)

-- ===== DataStore =====
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("EggFarm_v1")
end)

local SESSION_LOCK_TIMEOUT = 180 -- seconds before a stale server lock expires
local SERVER_ID = (game.JobId ~= "" and game.JobId) or ("studio_" .. tostring(os.time()))

-- ===== Wire service callbacks =====

AnimalService.SetEggCallback(function(player, level, extraMult)
	local egg = EggService.TrySpawnEgg(player, level, extraMult)
	QuestService.Track(player, "eggLaid", 1)
	ProgressionService.AddXP(player, math.clamp(level, 1, 12), false)
	if level >= 4 or (egg and egg:GetAttribute("IsMoonlit") == true) then
		ProgressionService.RecordGoldenEgg(player, 1)
	end
end)

EggService.SetSpawnCallback(function(egg, startCFrame, endCFrame, zoneId, player)
	ConveyorService.MoveEgg(egg, startCFrame, endCFrame, zoneId, player)
end)

ConveyorService.SetArrivalCallback(function(player, egg, zoneId)
	return BeltRoutingService.RouteEgg(player, egg, zoneId)
end)

LorryService.SetReturnCallback(function(player)
	ConveyorService.FlushQueue(player)
end)

LorryService.SetMoneyCallback(function(player, amount)
	EconomyService.AddMoney(player, amount)
end)
LorryService.SetPayoutCallback(function(player, amount)
	EconomyService.Notify(player, "payout", "LORRY +$" .. FormatNumber.fmt(amount))
	ProgressionService.AddXP(player, 22, false)
	local re = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("RE_Popup")
	if re then re:FireClient(player, "coins", "+$" .. FormatNumber.fmt(amount)) end
end)
LorryService.SetPhaseCallback(function(player, _phase, phaseName)
	EconomyService.Notify(player, "phase", phaseName .. " unlocked!")
end)
LorryService.SetStatCallback(function(player, action, delta)
	QuestService.Track(player, action, delta)
	if action == "sellTrip" then
		WorldEventService.TrackContract(player, "sellTrips", 1)
	elseif action == "eggsShipped" or action == "eggShipped" or action == "eggLaid" then
		WorldEventService.TrackContract(player, "eggsShipped", delta or 1)
	end
end)

TrainService.SetMoneyCallback(function(player, amount)
	EconomyService.AddMoney(player, amount)
end)
TrainService.SetPayoutCallback(function(player, amount)
	EconomyService.Notify(player, "payout", "TRAIN +$" .. FormatNumber.fmt(amount))
	ProgressionService.AddXP(player, 40, false)
	local re = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("RE_Popup")
	if re then re:FireClient(player, "coins", "+$" .. FormatNumber.fmt(amount)) end
end)
TrainService.SetStatCallback(function(player, action, delta)
	QuestService.Track(player, action, delta)
	if action == "sellTrip" then
		WorldEventService.TrackContract(player, "sellTrips", 1)
	elseif action == "eggShipped" then
		WorldEventService.TrackContract(player, "eggsShipped", delta or 1)
	end
end)

FactoryService.SetMoneyCallback(function(player, amount)
	EconomyService.AddMoney(player, amount)
end)
FactoryService.SetPayoutCallback(function(player, amount)
	local txt = (type(amount) == "number") and ("HELI EXPORT +$" .. FormatNumber.fmt(amount)) or tostring(amount)
	EconomyService.Notify(player, "payout", txt)
	ProgressionService.AddXP(player, 55, false)
end)
FactoryService.SetStatCallback(function(player, action, delta)
	QuestService.Track(player, action, delta)
	if action == "sellTrip" then
		WorldEventService.TrackContract(player, "sellTrips", 1)
	elseif action == "eggShipped" then
		WorldEventService.TrackContract(player, "eggsShipped", delta or 1)
	end
end)

-- ===== Monetization wiring =====

MarketplaceService.ProcessReceipt = function(receiptInfo)
	return MonetizationService.ProcessReceipt(receiptInfo)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
	if not wasPurchased then return end
	local ProductData = require(ReplicatedStorage.Modules.ProductData)
	for key, entry in pairs(ProductData.Passes) do
		if entry.Id ~= 0 and entry.Id == gamePassId then
			MonetizationService.ApplyPass(player, key)
			EconomyService.Notify(player, "purchase", entry.Name .. " unlocked!")
			break
		end
	end
end)

-- ===== Remotes + Security Helpers =====

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function ensureRemote(className, name)
	local existing = remotes:FindFirstChild(name)
	if existing then return existing end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local RF_GetData = remotes:WaitForChild("RF_GetData")
local RF_BuyAnimal = remotes:WaitForChild("RF_BuyAnimal")
local RF_ExpandSlots = remotes:WaitForChild("RF_ExpandSlots")
local RF_UnlockZone = remotes:WaitForChild("RF_UnlockZone")
local RF_UpgradeLorry = remotes:WaitForChild("RF_UpgradeLorry")
local RF_Rebirth = remotes:WaitForChild("RF_Rebirth")
local RF_BuyProduct = remotes:WaitForChild("RF_BuyProduct")
local RF_DepartLorry = ensureRemote("RemoteFunction", "RF_DepartLorry")
local RF_ToggleAuto = ensureRemote("RemoteFunction", "RF_ToggleAuto")
local RF_UpgradeBelt = ensureRemote("RemoteFunction", "RF_UpgradeBelt")
local RF_UpgradeSpeed = ensureRemote("RemoteFunction", "RF_UpgradeSpeed")
local RF_SetBeltPriority = ensureRemote("RemoteFunction", "RF_SetBeltPriority")
local RF_UpgradeHub = ensureRemote("RemoteFunction", "RF_UpgradeHub")
local RF_UpgradeLorrySpeed = ensureRemote("RemoteFunction", "RF_UpgradeLorrySpeed")
local RF_UpgradeEggSpeed = ensureRemote("RemoteFunction", "RF_UpgradeEggSpeed")
local RF_UnlockTrain = ensureRemote("RemoteFunction", "RF_UnlockTrain")
local RF_UpgradeTrain = ensureRemote("RemoteFunction", "RF_UpgradeTrain")
local RF_ToggleTrainAuto = ensureRemote("RemoteFunction", "RF_ToggleTrainAuto")
local RF_DepartTrain = ensureRemote("RemoteFunction", "RF_DepartTrain")
local RF_ClaimDaily = ensureRemote("RemoteFunction", "RF_ClaimDaily")
local RF_ClaimQuest = ensureRemote("RemoteFunction", "RF_ClaimQuest")
local RF_GetLeaderboard = ensureRemote("RemoteFunction", "RF_GetLeaderboard")
-- V8 MASTER Remotes
local RF_FactoryAction = ensureRemote("RemoteFunction", "RF_FactoryAction")
local RF_AnimalAction = ensureRemote("RemoteFunction", "RF_AnimalAction")
local RF_ContractAction = ensureRemote("RemoteFunction", "RF_ContractAction")
local RF_LabAction = ensureRemote("RemoteFunction", "RF_LabAction")
local RF_VehicleAction = ensureRemote("RemoteFunction", "RF_VehicleAction")
local RF_SimAction = ensureRemote("RemoteFunction", "RF_SimAction")
local RE_Popup = ensureRemote("RemoteEvent", "RE_Popup")

local rateBuckets = {} -- [player] = { [remoteName] = lastClock }
local function allowRate(player, name, minGap)
	local now = os.clock()
	local b = rateBuckets[player]
	if not b then
		b = {}
		rateBuckets[player] = b
	end
	if now - (b[name] or 0) < (minGap or 0.08) then
		return false
	end
	b[name] = now
	return true
end

local function isFiniteNumber(v)
	return type(v) == "number" and v == v and math.abs(v) < math.huge
end

local function pushData(player)
	local re = remotes:FindFirstChild("RE_DataUpdate")
	if re then re:FireClient(player, EconomyService.GetSnapshot(player)) end
end

local function validPlayer(player)
	return AnimalService.playerData[player] ~= nil
end

RF_GetData.OnServerInvoke = function(player)
	if not allowRate(player, "GetData", 0.15) then return nil end
	return EconomyService.GetSnapshot(player)
end

RF_BuyAnimal.OnServerInvoke = function(player, level, quantity)
	if not validPlayer(player) or not allowRate(player, "BuyAnimal", 0.06) then return false, "Rate limited" end
	if not isFiniteNumber(level) or level ~= math.floor(level) or level < 1 or level > 25 then
		return false, "Invalid level"
	end
	if quantity ~= nil and (not isFiniteNumber(quantity) or quantity < 1 or quantity > 1000) then
		return false, "Invalid quantity"
	end
	local q = quantity and math.floor(quantity) or 1
	local ok, err = AnimalService.BuyAnimal(player, level, q)
	if ok then ProgressionService.AddXP(player, 12 * math.min(q, 5), false) end
	if not ok and err then EconomyService.Notify(player, "error", err) end
	pushData(player)
	return ok, err
end

RF_ExpandSlots.OnServerInvoke = function(player, zoneId)
	if not validPlayer(player) or not allowRate(player, "ExpandSlots", 0.08) then return false, "Rate limited" end
	if type(zoneId) ~= "string" or not ZoneData.ById[zoneId] then
		return false, "Invalid zone"
	end
	local ok, err = AnimalService.ExpandZoneSlots(player, zoneId)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and err then EconomyService.Notify(player, "error", err) end
	pushData(player)
	return ok, err
end

RF_UnlockZone.OnServerInvoke = function(player, zoneId)
	if not validPlayer(player) or not allowRate(player, "UnlockZone", 0.1) then return false, "Rate limited" end
	if type(zoneId) ~= "string" or not ZoneData.ById[zoneId] then
		return false, "Invalid zone"
	end
	local ok, err = AnimalService.UnlockZone(player, zoneId)
	if ok then
		ProgressionService.AddXP(player, 120, true)
		ProgressionService.RefreshWorldCallouts(player)
		EconomyService.Notify(player, "zone", (err or "Zone") .. " UNLOCKED!")
	elseif err then
		EconomyService.Notify(player, "error", err)
	end
	pushData(player)
	return ok, err
end

RF_UpgradeLorry.OnServerInvoke = function(player, amount)
	if not validPlayer(player) or not allowRate(player, "UpgradeLorry", 0.08) then return false, "Rate limited" end
	if amount ~= nil and amount ~= "max" and (not isFiniteNumber(amount) or amount < 1 or amount > 500) then
		return false, "Invalid amount"
	end
	local ok, res = LorryService.UpgradeLorry(player, amount)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_Rebirth.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "Rebirth", 0.5) then return false, "Rate limited" end
	local ok, err = EconomyService.DoRebirth(player)
	if not ok and err then EconomyService.Notify(player, "error", err) end
	return ok, err
end

RF_BuyProduct.OnServerInvoke = function(player, action, key)
	if not allowRate(player, "BuyProduct", 0.25) then return false, "Rate limited" end
	if type(action) ~= "string" or type(key) ~= "string" then
		return false, "Invalid request"
	end
	if action == "product" then
		local ok, err = MonetizationService.PromptProduct(player, key)
		if not ok and err then EconomyService.Notify(player, "error", err) end
		return ok, err
	elseif action == "pass" then
		local ok, err = MonetizationService.PromptPass(player, key)
		if not ok and err then EconomyService.Notify(player, "error", err) end
		return ok, err
	end
	return false, "Invalid action"
end

RF_DepartLorry.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "DepartLorry", 0.25) then return false, "Rate limited" end
	local ok = LorryService.Depart(player)
	pushData(player)
	return ok == true
end

RF_ToggleAuto.OnServerInvoke = function(player, autoOn)
	if not validPlayer(player) or not allowRate(player, "ToggleAuto", 0.1) then return false, "Rate limited" end
	local ok = LorryService.SetAutoDepart(player, autoOn == true)
	pushData(player)
	return ok
end

RF_UpgradeBelt.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "UpgradeBelt", 0.08) then return false, "Rate limited" end
	local ok, err = BeltUpgradeService.Upgrade(player)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and err then EconomyService.Notify(player, "error", err) end
	pushData(player)
	return ok, err
end

RF_UpgradeSpeed.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "UpgradeSpeed", 0.08) then return false, "Rate limited" end
	local ok, err = PlayerUpgradeService.Upgrade(player)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and err then EconomyService.Notify(player, "error", err) end
	pushData(player)
	return ok, err
end

RF_SetBeltPriority.OnServerInvoke = function(player, priority)
	if not validPlayer(player) or not allowRate(player, "SetBeltPriority", 0.08) then return false, "Rate limited" end
	if type(priority) ~= "string" then return false, "Invalid priority" end
	local ok, res = BeltRoutingService.SetPriority(player, priority)
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_UpgradeHub.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "UpgradeHub", 0.1) then return false, "Rate limited" end
	local ok, res = LorryService.UpgradeHub(player)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_UpgradeLorrySpeed.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "UpgradeLorrySpeed", 0.08) then return false, "Rate limited" end
	local ok, res = LorryService.UpgradeLorrySpeed(player)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_UpgradeEggSpeed.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "UpgradeEggSpeed", 0.08) then return false, "Rate limited" end
	local ok, res = AnimalService.UpgradeEggSpeed(player)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_UnlockTrain.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "UnlockTrain", 0.25) then return false, "Rate limited" end
	local ok, err = TrainService.UnlockTrain(player)
	if ok then
		EconomyService.Notify(player, "train", "TRAIN UNLOCKED! Set belt priority to route eggs east.")
	elseif err then
		EconomyService.Notify(player, "error", err)
	end
	pushData(player)
	return ok, err
end

RF_UpgradeTrain.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "UpgradeTrain", 0.1) then return false, "Rate limited" end
	local ok, res = TrainService.UpgradeCars(player)
	if ok then QuestService.Track(player, "upgrade", 1) end
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_ToggleTrainAuto.OnServerInvoke = function(player, autoOn)
	if not validPlayer(player) or not allowRate(player, "ToggleTrainAuto", 0.1) then return false, "Rate limited" end
	local ok = TrainService.SetAutoDepart(player, autoOn == true)
	pushData(player)
	return ok
end

RF_DepartTrain.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "DepartTrain", 0.25) then return false, "Rate limited" end
	local ok = TrainService.Depart(player)
	pushData(player)
	return ok == true
end

RF_ClaimDaily.OnServerInvoke = function(player)
	if not validPlayer(player) or not allowRate(player, "ClaimDaily", 0.25) then return false, "Rate limited" end
	local ok, res = DailyRewardService.Claim(player)
	if ok then
		local msg = (type(res) == "table" and res.summary)
			and ("Day " .. res.day .. " Gift! " .. res.summary)
			or ("Day " .. tostring(res.day) .. " reward: +$" .. FormatNumber.fmt(res.reward))
		EconomyService.Notify(player, "daily", msg)
	elseif res then
		EconomyService.Notify(player, "error", res)
	end
	pushData(player)
	return ok, res
end

RF_ClaimQuest.OnServerInvoke = function(player, questId)
	if not validPlayer(player) or not allowRate(player, "ClaimQuest", 0.2) then return false, "Rate limited" end
	if type(questId) ~= "string" then return false, "Invalid quest" end
	local ok, res = QuestService.Claim(player, questId)
	if ok then
		EconomyService.Notify(player, "quest", "Quest complete: +$" .. FormatNumber.fmt(res))
	elseif res then
		EconomyService.Notify(player, "error", res)
	end
	pushData(player)
	return ok, res
end

RF_GetLeaderboard.OnServerInvoke = function(player)
	if not allowRate(player, "GetLeaderboard", 0.5) then return { money = {}, rebirths = {} } end
	return LeaderboardService.GetTopForClient()
end

-- ===== V8 MASTER Remotes =====

RF_FactoryAction.OnServerInvoke = function(player, action, arg)
	if not validPlayer(player) or not allowRate(player, "FactoryAction", 0.08) then return false, "Rate limited" end
	if type(action) ~= "string" then return false, "Invalid action" end
	local ok, res = FactoryService.HandleAction(player, action, arg)
	if ok then
		ProgressionService.AddXP(player, 25, false)
		if action == "upgradePacker" then
			ProgressionService.RefreshWorldCallouts(player)
		end
	end
	if not ok and res then
		EconomyService.Notify(player, "error", res)
	elseif ok and action == "buyMachine" then
		EconomyService.Notify(player, "zone", tostring(res) .. " BUILT!")
	elseif ok and action == "unlockHeli" then
		EconomyService.Notify(player, "train", "CARGO HELIPAD UNLOCKED! +50% Export Bonus!")
	elseif ok and action == "buyGuardDog" then
		EconomyService.Notify(player, "zone", "Guard Dog adopted! Your farm is protected.")
	end
	pushData(player)
	return ok, res
end

RF_AnimalAction.OnServerInvoke = function(player, action, arg1, arg2)
	if not validPlayer(player) or not allowRate(player, "AnimalAction", 0.1) then return false, "Rate limited" end
	if type(action) ~= "string" then return false, "Invalid action" end
	local ok, res = AnimalService.HandleAnimalAction(player, action, arg1, arg2)
	if ok then
		if action == "merge" then
			EconomyService.Notify(player, "phase", "Merged into Starred Animal! (+" .. tostring(res) .. ")")
		elseif action == "instantHatch" and type(res) == "table" then
			EconomyService.Notify(player, "zone", (res.emoji or "") .. " HATCHED " .. tostring(res.mutName) .. " " .. tostring(res.animal) .. " (" .. tostring(res.mult) .. "x)!")
		end
	elseif res then
		EconomyService.Notify(player, "error", res)
	end
	pushData(player)
	return ok, res
end

RF_ContractAction.OnServerInvoke = function(player, action, slotIndex)
	if not validPlayer(player) or not allowRate(player, "ContractAction", 0.15) then return false, "Rate limited" end
	if type(action) ~= "string" then return false, "Invalid action" end
	local ok, res = WorldEventService.HandleContractAction(player, action, slotIndex)
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_LabAction.OnServerInvoke = function(player, action, skillId)
	if not validPlayer(player) or not allowRate(player, "LabAction", 0.12) then return false, "Rate limited" end
	if type(action) ~= "string" then return false, "Invalid action" end
	local ok, res = EconomyService.HandleLabAction(player, action, skillId)
	if ok and type(res) == "table" then
		EconomyService.Notify(player, "rebirth", "Lab: " .. tostring(res.skill) .. " Lv" .. tostring(res.level) .. "!")
	elseif not ok and res then
		EconomyService.Notify(player, "error", res)
	end
	pushData(player)
	return ok, res
end

RF_VehicleAction.OnServerInvoke = function(player, action)
	if not validPlayer(player) or not allowRate(player, "VehicleAction", 0.25) then return false, "Rate limited" end
	if type(action) ~= "string" then return false, "Invalid action" end
	local ok, res = WorldEventService.HandleVehicleAction(player, action)
	if not ok and res then EconomyService.Notify(player, "error", res) end
	pushData(player)
	return ok, res
end

RF_SimAction.OnServerInvoke = function(player, action, arg1, arg2)
	if not validPlayer(player) or not allowRate(player, "SimAction", 0.1) then return false, "Rate limited" end
	if type(action) ~= "string" then return false, "Invalid action" end
	local ok, res = ProgressionService.HandleAction(player, action, arg1, arg2)
	if not ok and res then
		EconomyService.Notify(player, "error", tostring(res))
	end
	pushData(player)
	return ok, res
end

-- ===== Safe DataStore Persistence (V8 FIX: No Wipe on Failed GetAsync!) =====

local function defaultData()
	return {
		money = 0,
		owned = { [1] = 1 },
		starred = {},
		mutations = {},
		codex = {},
		zonesUnlocked = { Coop = true },
		zoneSlots = { Coop = ZoneData.ById.Coop.BaseSlots },
		rebirthCount = 0,
		totalEarned = 0,
		goldenYolks = 0,
		labSkills = {},
		lorryTier = 1,
		beltTier = 1,
		walkTier = 1,
		lorryHubTier = 1,
		lorrySpeedTier = 0,
		eggSpeedTier = 0,
		beltPriority = "Balanced",
		trainUnlocked = false,
		trainCars = 2,
		packerTier = 0,
		machines = {},
		siloTier = 0,
		cushionTier = 0,
		autoFeeder = false,
		heliUnlocked = false,
		heliTier = 1,
		staff = {},
		guardDog = false,
		hatchDivert = 0,
		hatchProgress = 0,
		contracts = nil,
		processedReceipts = {},
		extraSlotsPassApplied = false,
		lastPayout = 0,
		lastDailyClaim = 0,
		dailyDay = 1,
		dailyStreakTotal = 0,
		dailyBoostMult = 1,
		dailyBoostUntil = 0,
		gems = 50,
		level = 1,
		xp = 0,
		redeemedCodes = {},
		inventory = { SpinTicket = 1, SuperFeed = 1 },
		gemPerks = {},
		settings = { musicOn = true, sfxOn = true, popupsOn = true, cameraFX = true },
		autoCollect = true,
		lastFreeSpin = 0,
		spinCount = 0,
		goldenEggsCount = 0,
	}
end

local function encodeNumKeyTable(tbl)
	local out = {}
	if type(tbl) == "table" then
		for k, v in pairs(tbl) do
			if type(v) == "table" then
				out[tostring(k)] = encodeNumKeyTable(v)
			else
				out[tostring(k)] = v
			end
		end
	end
	return out
end

local function decodeOwned(raw)
	local clean = {}
	if type(raw) == "table" then
		for lvl, count in pairs(raw) do
			local n = tonumber(lvl)
			if n and n == math.floor(n) and n >= 1 and n <= 25 and isFiniteNumber(count) and count > 0 then
				clean[n] = math.floor(count)
			end
		end
	end
	if next(clean) == nil then clean[1] = 1 end
	return clean
end

local function decodeStarred(raw)
	local out = {}
	if type(raw) == "table" then
		for lvl, stars in pairs(raw) do
			local nl = tonumber(lvl)
			if nl and type(stars) == "table" then
				local sMap = {}
				for s, cnt in pairs(stars) do
					local ns = tonumber(s)
					if ns and ns >= 1 and ns <= 3 and isFiniteNumber(cnt) and cnt > 0 then
						sMap[ns] = math.floor(cnt)
					end
				end
				if next(sMap) ~= nil then
					out[nl] = sMap
				end
			end
		end
	end
	return out
end

local function loadPlayer(player)
	local key = "u_" .. player.UserId
	local saved = nil
	local loadFailed = false

	if store then
		for attempt = 1, 3 do
			local ok, res = pcall(function() return store:GetAsync(key) end)
			if ok then
				saved = res
				loadFailed = false
				break
			end
			local msg = tostring(res)
			if msg:find("StudioAccessToApisNotAllowed", 1, true) or msg:find("API Services rejected", 1, true) then
				-- Studio API disabled; run cleanly in session-only mode without warning spam
				loadFailed = true
				break
			end
			loadFailed = true
			warn("[DataStore] GetAsync attempt " .. attempt .. " failed for " .. player.Name .. ": " .. msg)
			if attempt < 3 then task.wait(0.6 * attempt) end
		end
	end

	-- Soft session-lock notice (UpdateAsync on save handles lock release)
	if type(saved) == "table" and saved._sessionLock then
		local lock = saved._sessionLock
		if type(lock) == "table" and lock.serverId ~= SERVER_ID and (os.time() - (lock.ts or 0)) < SESSION_LOCK_TIMEOUT then
			warn("[DataStore] Active session lock detected for " .. player.Name .. "; loading read-only snapshot.")
			loadFailed = true
		end
	end

	local data = (type(saved) == "table" and saved) or defaultData()
	local def = defaultData()
	for k, v in pairs(def) do
		if data[k] == nil then data[k] = v end
	end
	data.owned = decodeOwned(data.owned)
	data.starred = decodeStarred(data.starred)
	data.mutations = (type(data.mutations) == "table") and data.mutations or {}
	data.codex = (type(data.codex) == "table") and data.codex or {}
	data.labSkills = (type(data.labSkills) == "table") and data.labSkills or {}
	data.machines = (type(data.machines) == "table") and data.machines or {}
	data.staff = (type(data.staff) == "table") and data.staff or {}
	data.processedReceipts = (type(data.processedReceipts) == "table") and data.processedReceipts or {}
	data.zonesUnlocked = (type(data.zonesUnlocked) == "table") and data.zonesUnlocked or { Coop = true }
	data.zonesUnlocked.Coop = true
	data.zoneSlots = (type(data.zoneSlots) == "table") and data.zoneSlots or { Coop = ZoneData.ById.Coop.BaseSlots }
	data._loadFailed = loadFailed

	return data
end

local function savePlayer(player, releaseLock)
	local data = AnimalService.playerData[player]
	if not data then return end
	if data._loadFailed then
		-- NEVER overwrite a real player save if GetAsync failed or locked!
		return
	end
	if not store then return end

	local key = "u_" .. player.UserId
	local snap = {
		money = data.money,
		owned = encodeNumKeyTable(data.owned),
		starred = encodeNumKeyTable(data.starred),
		mutations = data.mutations,
		codex = data.codex,
		zonesUnlocked = data.zonesUnlocked,
		zoneSlots = data.zoneSlots,
		rebirthCount = data.rebirthCount,
		totalEarned = data.totalEarned,
		goldenYolks = data.goldenYolks or 0,
		labSkills = data.labSkills,
		lorryTier = data.lorryTier,
		beltTier = data.beltTier or 1,
		walkTier = data.walkTier or 1,
		lorryHubTier = data.lorryHubTier or 1,
		lorrySpeedTier = data.lorrySpeedTier or 0,
		eggSpeedTier = data.eggSpeedTier or 0,
		beltPriority = data.beltPriority or "Balanced",
		trainUnlocked = data.trainUnlocked == true,
		trainCars = data.trainCars or 2,
		packerTier = data.packerTier or 0,
		machines = data.machines,
		siloTier = data.siloTier or 0,
		cushionTier = data.cushionTier or 0,
		autoFeeder = data.autoFeeder == true,
		heliUnlocked = data.heliUnlocked == true,
		heliTier = data.heliTier or 1,
		staff = data.staff,
		guardDog = data.guardDog == true,
		hatchDivert = data.hatchDivert or 0,
		hatchProgress = data.hatchProgress or 0,
		contracts = data.contracts,
		processedReceipts = data.processedReceipts,
		extraSlotsPassApplied = data.extraSlotsPassApplied == true,
		lastPayout = data.lastPayout or 0,
		lastDailyClaim = data.lastDailyClaim or 0,
		dailyDay = data.dailyDay or 1,
		dailyStreakTotal = data.dailyStreakTotal or 0,
		dailyBoostMult = data.dailyBoostMult or 1,
		dailyBoostUntil = data.dailyBoostUntil or 0,
		quests = data.quests,
		gems = data.gems or 50,
		level = data.level or 1,
		xp = data.xp or 0,
		redeemedCodes = data.redeemedCodes,
		inventory = data.inventory,
		gemPerks = data.gemPerks,
		settings = data.settings,
		autoCollect = data.autoCollect ~= false,
		lastFreeSpin = data.lastFreeSpin or 0,
		spinCount = data.spinCount or 0,
		goldenEggsCount = data.goldenEggsCount or 0,
		_sessionLock = (not releaseLock) and { serverId = SERVER_ID, ts = os.time() } or nil,
	}

	local ok, err = pcall(function()
		store:UpdateAsync(key, function()
			return snap
		end)
	end)
	if not ok then
		local msg = tostring(err)
		if not msg:find("StudioAccessToApisNotAllowed", 1, true) and not msg:find("API Services rejected", 1, true) then
			warn("[DataStore] Save failed for " .. player.Name .. ": " .. msg)
		end
	end
end

-- ===== Boot Multi-Plot World (order matters: PlotService FIRST!) =====
PlotService.Init()
HubService.Init()
RoamingAnimalService.Init()
SideAreaService.Init()
LeaderboardService.Init()
WorldEventService.Init()

-- ===== Player Lifecycle =====

local function setupPlayer(player)
	if AnimalService.playerData[player] then return end
	local plotIdx = PlotService.ClaimPlot(player)
	HubService.EnsurePlotBuilt(player)

	local data = loadPlayer(player)
	if not player.Parent then
		PlotService.ReleasePlot(player)
		return
	end

	AnimalService.LoadPlayer(player, data)
	MonetizationService.LoadPlayer(player)
	FactoryService.InitPlayer(player)
	LorryService.InitPlayer(player, data.lorryTier, plotIdx)
	TrainService.InitPlayer(player)
	BeltRoutingService.ClearPlayer(player)
	PlayerUpgradeService.InitPlayer(player)
	WorldEventService.InitPlayer(player)
	ProgressionService.InitPlayer(player)

	if data._loadFailed then
		EconomyService.Notify(player, "error", "Save read-only (offline/API off) — progress won't overwrite cloud save.")
	end
	pushData(player)
end

Players.PlayerAdded:Connect(setupPlayer)
for _, plr in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, plr)
end

Players.PlayerRemoving:Connect(function(player)
	savePlayer(player, true)
	rateBuckets[player] = nil
	ProgressionService.UnloadPlayer(player)
	WorldEventService.UnloadPlayer(player)
	FactoryService.UnloadPlayer(player)
	MonetizationService.UnloadPlayer(player)
	AnimalService.UnloadPlayer(player)
	ConveyorService.ClearPlayerQueues(player)
	EggService.UnloadPlayer(player)
	LorryService.UnloadPlayer(player)
	TrainService.UnloadPlayer(player)
	BeltRoutingService.ClearPlayer(player)
	PlayerUpgradeService.UnloadPlayer(player)
	PlotService.ReleasePlot(player)
end)

-- Parallel BindToClose save so all players save fast within Roblox shutdown budget
game:BindToClose(function()
	local plrs = Players:GetPlayers()
	local remaining = #plrs
	if remaining == 0 then return end
	for _, plr in ipairs(plrs) do
		task.spawn(function()
			pcall(savePlayer, plr, true)
			remaining -= 1
		end)
	end
	local deadline = os.clock() + 20
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(GameConfig.AutosaveInterval)
		for _, plr in ipairs(Players:GetPlayers()) do
			task.spawn(savePlayer, plr, false)
		end
	end
end)

-- Keep 3D animal-count billboards synced
task.spawn(function()
	while true do
		task.wait(2)
		for _, plr in ipairs(Players:GetPlayers()) do
			local data = AnimalService.playerData[plr]
			if data then
				for _, zone in ipairs(ZoneData.Zones) do
					if data.zonesUnlocked[zone.Id] then
						CageManager.SetAnimalCount(plr, zone.Id, AnimalService.GetZoneUsedSlots(plr, zone.Id))
					end
				end
			end
		end
	end
end)

-- Live HUD snapshot push (1s cadence)
task.spawn(function()
	while true do
		task.wait(1)
		for _, plr in ipairs(Players:GetPlayers()) do
			pushData(plr)
		end
	end
end)
