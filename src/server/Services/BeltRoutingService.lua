-- BeltRoutingService.lua
-- V8 MASTER: Routes arriving eggs across 5-Bay Lorry Hub, Egg Train, Cargo Helicopter (#5),
-- and falls back to the Cold-Storage Silo (#4) whenever vehicles are full/away!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)

local BeltRoutingService = {}

local window = {}

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

function BeltRoutingService.SetPriority(player, priority)
	local data = dataFor(player)
	if not data then return false, "No data" end
	if type(priority) ~= "string" or not table.find(GameConfig.BeltPriorities, priority) then
		return false, "Invalid priority"
	end
	data.beltPriority = priority
	return true, priority
end

function BeltRoutingService.GetPriority(player)
	local data = dataFor(player)
	local p = data and data.beltPriority
	if type(p) ~= "string" or not table.find(GameConfig.BeltPriorities, p) then
		return "Balanced"
	end
	return p
end

local function lorryReady(player)
	local ok, LorryService = pcall(function() return require(ServerScriptService.Services.LorryService) end)
	return ok and LorryService and LorryService.CanAcceptEggs(player) or false
end

local function trainReady(player)
	local ok, TrainService = pcall(function() return require(ServerScriptService.Services.TrainService) end)
	if not ok or not TrainService then return false end
	local info = TrainService.GetInfo(player)
	return info and info.unlocked and not info.isAway and info.loadedWeight < info.capacity
end

local function airReady(player)
	local ok, FactoryService = pcall(function() return require(ServerScriptService.Services.FactoryService) end)
	return ok and FactoryService and FactoryService.CanAcceptHeli(player) or false
end

local function siloReady(player)
	local ok, FactoryService = pcall(function() return require(ServerScriptService.Services.FactoryService) end)
	return ok and FactoryService and FactoryService.CanAcceptSilo(player) or false
end

local function pickBranch(player, lOk, tOk, aOk)
	local prio = BeltRoutingService.GetPriority(player)
	if prio == "Air" and aOk then return "Air" end
	if not tOk and not aOk then return "Lorry" end
	if aOk and not lOk and not tOk then return "Air" end
	if tOk and not lOk and not aOk then return "Train" end

	local w = window[player]
	if not w then w = {}; window[player] = w end
	local target = GameConfig.BeltPriorityRatio[prio] or 5
	local lCount = 0
	for _, b in ipairs(w) do
		if b == "Lorry" then lCount += 1 end
	end
	local branch
	if lOk and lCount < target then
		branch = "Lorry"
	elseif aOk and prio == "Balanced" and (#w % 3 == 0) then
		branch = "Air"
	elseif tOk then
		branch = "Train"
	elseif aOk then
		branch = "Air"
	else
		branch = "Lorry"
	end
	table.insert(w, branch)
	if #w > 10 then table.remove(w, 1) end
	return branch
end

local function tryBranch(branch, player, egg, zoneId)
	if branch == "Air" then
		local FactoryService = require(ServerScriptService.Services.FactoryService)
		return FactoryService.TryLoadHeliEgg(player, egg, zoneId)
	elseif branch == "Train" then
		local TrainService = require(ServerScriptService.Services.TrainService)
		return TrainService.TryLoadEgg(player, egg, zoneId)
	elseif branch == "Silo" then
		local FactoryService = require(ServerScriptService.Services.FactoryService)
		return FactoryService.TryStoreInSilo(player, egg, zoneId)
	end
	local LorryService = require(ServerScriptService.Services.LorryService)
	return LorryService.TryLoadEgg(player, egg, zoneId)
end

function BeltRoutingService.RouteEgg(player, egg, zoneId)
	if not egg or not egg.Parent then return false end
	local lOk = lorryReady(player)
	local tOk = trainReady(player)
	local aOk = airReady(player)

	if lOk or tOk or aOk then
		local primary = pickBranch(player, lOk, tOk, aOk)
		if tryBranch(primary, player, egg, zoneId) then return true end
		for _, fallback in ipairs({ "Lorry", "Train", "Air" }) do
			if fallback ~= primary and tryBranch(fallback, player, egg, zoneId) then
				return true
			end
		end
	end

	-- Overflow into Cold-Storage Silo (#4) so pens keep producing!
	if siloReady(player) then
		return tryBranch("Silo", player, egg, zoneId)
	end
	return false
end

function BeltRoutingService.CanLoadAnywhere(player)
	return lorryReady(player) or trainReady(player) or airReady(player) or siloReady(player)
end

function BeltRoutingService.GetStatus(player)
	local LorryService = require(ServerScriptService.Services.LorryService)
	local TrainService = require(ServerScriptService.Services.TrainService)
	local FactoryService = require(ServerScriptService.Services.FactoryService)
	local lInfo = LorryService.GetInfo(player)
	local tInfo = TrainService.GetInfo(player)
	local fSnap = FactoryService.GetSnapshot(player)
	local p = BeltRoutingService.GetPriority(player)
	local lorryPct = (GameConfig.BeltPriorityRatio[p] or 5) * 10
	return {
		priority = p,
		ratioText = (p == "Air") and "Air Freight Priority" or (lorryPct .. "% Lorry / " .. (100 - lorryPct) .. "% Rail & Air"),
		lorryQueue = FormatNumber.fmtWeight(lInfo.loadedWeight) .. " / " .. FormatNumber.fmtWeight(lInfo.capacity),
		trainQueue = FormatNumber.fmtWeight(tInfo.loadedWeight) .. " / " .. FormatNumber.fmtWeight(tInfo.capacity),
		heliQueue = FormatNumber.fmtWeight(fSnap.heliWeight or 0) .. " / " .. FormatNumber.fmtWeight(fSnap.heliCap or 4000),
		siloQueue = FormatNumber.fmtWeight(fSnap.siloWeight or 0) .. " / " .. FormatNumber.fmtWeight(fSnap.siloCap or 200),
		trainUnlocked = tInfo.unlocked,
		heliUnlocked = fSnap.heliUnlocked,
	}
end

function BeltRoutingService.ClearPlayer(player)
	window[player] = nil
end

return BeltRoutingService
