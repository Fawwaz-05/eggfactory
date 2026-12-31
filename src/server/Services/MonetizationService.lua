-- MonetizationService.lua
-- V8 FIX:
--  1. ProcessReceipt checks PurchaseId idempotency in playerData.processedReceipts,
--     verifies GrantProduct actually returned true, and only then returns PurchaseGranted (SE-3).
--  2. ExtraSlots pass records `data.extraSlotsPassApplied` so rejoining never adds +5 slots infinitely!

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProductData = require(ReplicatedStorage.Modules.ProductData)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)

local MonetizationService = {}

local boostState = {}
local permanentMult = {}
local eggValueBoost = {}
local passesCache = {}

local function getAnimal()
	return require(game.ServerScriptService.Services.AnimalService)
end

local function getEconomy()
	return require(game.ServerScriptService.Services.EconomyService)
end

function MonetizationService.GetPlayerMoneyMultiplier(player)
	local mult = 1
	if permanentMult[player] then mult *= permanentMult[player] end
	local b = boostState[player]
	if b and b.expiresAt > os.clock() then
		mult *= b.multiplier
	end
	return mult
end

function MonetizationService.GetPlayerEggValueMultiplier(player)
	return eggValueBoost[player] or 1
end

function MonetizationService.GetPassOwned(player, passKey)
	local cache = passesCache[player]
	if cache and cache[passKey] ~= nil then return cache[passKey] end
	local entry = ProductData.Passes[passKey]
	if not entry or entry.Id == 0 then return false end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, entry.Id)
	end)
	owns = (ok and owns) or false
	passesCache[player] = passesCache[player] or {}
	passesCache[player][passKey] = owns
	return owns
end

function MonetizationService.GetOwnedPassesSnapshot(player)
	local out = {}
	local cache = passesCache[player]
	if not cache then return out end
	for key, owned in pairs(cache) do
		if owned then out[key] = true end
	end
	return out
end

function MonetizationService.ProcessReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = getAnimal().playerData[player]
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- 1. Idempotency check (SE-3)
	data.processedReceipts = data.processedReceipts or {}
	if table.find(data.processedReceipts, receiptInfo.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local productKey = nil
	for key, entry in pairs(ProductData.Products) do
		if entry.Id ~= 0 and entry.Id == receiptInfo.ProductId then
			productKey = key
			break
		end
	end
	if not productKey then
		warn("[Monetization] Unknown or unconfigured product id:", receiptInfo.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local entry = ProductData.Products[productKey]

	-- 2. Grant item & verify boolean success BEFORE recording PurchaseGranted
	local ok, granted = pcall(MonetizationService.GrantProduct, player, entry)
	if not ok or granted ~= true then
		warn("[Monetization] Grant failed:", granted)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	table.insert(data.processedReceipts, receiptInfo.PurchaseId)
	if #data.processedReceipts > 80 then
		table.remove(data.processedReceipts, 1)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.GrantProduct(player, entry)
	if entry.Type == "Cash" then
		getEconomy().AddMoney(player, entry.Amount)
		getEconomy().Notify(player, "purchase", "+" .. entry.Name .. " granted!")
		return true
	elseif entry.Type == "InstantRebirth" then
		local data = getAnimal().playerData[player]
		if not data then return false end
		local ok = getEconomy().DoRebirthBypass(player)
		return ok == true
	elseif entry.Type == "MoneyBoost" then
		boostState[player] = {
			multiplier = entry.Multiplier,
			expiresAt = os.clock() + entry.Duration,
		}
		getEconomy().Notify(player, "purchase", entry.Name .. " active!")
		return true
	elseif entry.Type == "EggValueBoost" then
		eggValueBoost[player] = math.max(eggValueBoost[player] or 1, entry.Multiplier)
		getEconomy().Notify(player, "purchase", entry.Name .. " active!")
		return true
	end
	return false
end

function MonetizationService.ApplyPass(player, passKey)
	local entry = ProductData.Passes[passKey]
	if not entry then return false end

	if entry.Type == "PermanentMultiplier" then
		permanentMult[player] = math.max(permanentMult[player] or 1, entry.Multiplier)
	elseif entry.Type == "EggValueBoost" then
		eggValueBoost[player] = math.max(eggValueBoost[player] or 1, entry.Multiplier)
	elseif entry.Type == "ExtraSlots" then
		local data = getAnimal().playerData[player]
		if data and not data.extraSlotsPassApplied then
			data.extraSlotsPassApplied = true
			for zId, zone in pairs(ZoneData.ById) do
				if data.zonesUnlocked[zId] then
					local cur = data.zoneSlots[zId] or zone.BaseSlots
					data.zoneSlots[zId] = cur + entry.SlotsPerZone
				end
			end
		end
	elseif entry.Type == "Bundle" then
		if entry.Includes then
			for _, sub in ipairs(entry.Includes) do
				MonetizationService.ApplyPass(player, sub)
			end
		end
	end

	passesCache[player] = passesCache[player] or {}
	passesCache[player][passKey] = true
	return true
end

function MonetizationService.LoadPlayer(player)
	for key, entry in pairs(ProductData.Passes) do
		if type(entry) == "table" and entry.Id ~= 0 then
			pcall(function()
				if MonetizationService.GetPassOwned(player, key) then
					MonetizationService.ApplyPass(player, key)
				end
			end)
		end
	end
end

function MonetizationService.UnloadPlayer(player)
	boostState[player] = nil
	permanentMult[player] = nil
	eggValueBoost[player] = nil
	passesCache[player] = nil
end

function MonetizationService.PromptProduct(player, productKey)
	local entry = ProductData.Products[productKey]
	if not entry then return false, "Invalid product" end
	if entry.Id == 0 then return false, "Product ID not configured in ProductData yet" end
	MarketplaceService:PromptProductPurchase(player, entry.Id)
	return true
end

function MonetizationService.PromptPass(player, passKey)
	local entry = ProductData.Passes[passKey]
	if not entry then return false, "Invalid pass" end
	if entry.Id == 0 then return false, "Game Pass ID not configured in ProductData yet" end
	MarketplaceService:PromptGamePassPurchase(player, entry.Id)
	return true
end

return MonetizationService
