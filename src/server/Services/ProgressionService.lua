-- ProgressionService.lua
-- V10 SIMULATOR EDITION: Server-authoritative Player Level & XP, Gems, Lucky Spin Wheel,
-- Timed Playtime Gift Chests, Promo Codes, Consumable Inventory, Gem Shop, Market & Neighbor
-- Trading, Overdrive ("SPEED UP [⚡]"), Quick-Sell, Settings, Overhead Level Nametags, and
-- 3D In-World Interactive Prompts (Unlock Area [E], Upgrade Packer [E], Collect [E], Deliver [E]).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local FactoryData = require(ReplicatedStorage.Modules.FactoryData)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local SimulatorData = require(ReplicatedStorage.Modules.SimulatorData)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)

local ProgressionService = {}

local runtime = {} -- [player] = { chestTier, chestReadyAt, overdriveUntil, overdriveCooldownUntil, lastGiftAt, worldFolder, lockModel, packerLbl, charConn }

local PROMO_CODES = {
	EGGFACTORY  = { Cash = 5000,  Gems = 50, Yolks = 0, ItemId = "BoostPotion", ItemQty = 1, Label = "+$5,000, +50 Gems & 2x Potion!" },
	GOLDENYOLK  = { Cash = 2500,  Gems = 35, Yolks = 2, ItemId = nil,           ItemQty = 0, Label = "+2 Golden Eggs, +35 Gems & +$2,500!" },
	SUPERCHICK  = { Cash = 3500,  Gems = 25, Yolks = 0, ItemId = "SuperFeed",   ItemQty = 2, Label = "+2 Golden Grain Sacks, +25 Gems & +$3,500!" },
	MEGAFARM    = { Cash = 15000, Gems = 40, Yolks = 0, ItemId = "SpinTicket",  ItemQty = 1, Label = "+$15,000, +40 Gems & +1 Spin Ticket!" },
	WELCOME2026 = { Cash = 10000, Gems = 75, Yolks = 1, ItemId = "HatchTicket", ItemQty = 1, Label = "+$10,000, +75 Gems, +1 Golden Egg & Mutant Capsule!" },
}

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

local function notify(player, kind, msg)
	local ok, EconomyService = pcall(function()
		return require(ServerScriptService.Services.EconomyService)
	end)
	if ok and EconomyService then
		EconomyService.Notify(player, kind, msg)
	end
end

local function firePopup(player, kind, text, worldPos)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local re = remotes and remotes:FindFirstChild("RE_Popup")
	if re then
		local data = dataFor(player)
		if data and data.settings and data.settings.popupsOn == false then
			return
		end
		re:FireClient(player, kind, text, worldPos)
	end
end

local function addMoney(player, amount)
	local ok, EconomyService = pcall(function()
		return require(ServerScriptService.Services.EconomyService)
	end)
	if ok and EconomyService then
		EconomyService.AddMoney(player, amount)
	end
end

local function currentEggBaseValue(player)
	local data = dataFor(player)
	if not data then return 10 end
	local highest = math.max(1, AnimalData.GetHighestOwnedLevel(data.owned, data.starred))
	return AnimalData.GetEggValue(highest, GameConfig.GetRebirthMultiplier(data.rebirthCount))
end

local function ensureTables(data)
	if not data then return end
	data.gems = math.max(0, math.floor(tonumber(data.gems) or 50))
	data.level = math.clamp(math.floor(tonumber(data.level) or 1), 1, SimulatorData.MaxLevel)
	data.xp = math.max(0, math.floor(tonumber(data.xp) or 0))
	data.redeemedCodes = (type(data.redeemedCodes) == "table") and data.redeemedCodes or {}
	data.inventory = (type(data.inventory) == "table") and data.inventory or {}
	data.gemPerks = (type(data.gemPerks) == "table") and data.gemPerks or {}
	if type(data.settings) ~= "table" then
		data.settings = {
			musicOn = true,
			sfxOn = true,
			popupsOn = true,
			cameraFX = true,
		}
	end
	if data.autoCollect == nil then
		data.autoCollect = true
	end
	data.lastFreeSpin = tonumber(data.lastFreeSpin) or 0
	data.spinCount = math.max(0, math.floor(tonumber(data.spinCount) or 0))
	data.goldenEggsCount = math.max(0, math.floor(tonumber(data.goldenEggsCount) or 0))
end

-- ===== Overhead Player Level Nametag ("EggMaster99 [LVL 14]") =====

local function refreshNametag(player)
	local data = dataFor(player)
	local char = player and player.Character
	local head = char and char:FindFirstChild("Head")
	if not data or not head then return end

	local bb = head:FindFirstChild("SimLevelTag")
	if not bb then
		bb = Instance.new("BillboardGui")
		bb.Name = "SimLevelTag"
		bb.Size = UDim2.new(0, 200, 0, 44)
		bb.StudsOffset = Vector3.new(0, 2.7, 0)
		bb.MaxDistance = 120
		bb.AlwaysOnTop = false
		bb.Parent = head

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLbl"
		nameLbl.Size = UDim2.new(1, 0, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextSize = 16
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.TextStrokeColor3 = Color3.fromRGB(28, 48, 78)
		nameLbl.TextStrokeTransparency = 0.15
		nameLbl.Parent = bb

		local lvlLbl = Instance.new("TextLabel")
		lvlLbl.Name = "LvlLbl"
		lvlLbl.Position = UDim2.new(0, 0, 0, 21)
		lvlLbl.Size = UDim2.new(1, 0, 0, 19)
		lvlLbl.BackgroundTransparency = 1
		lvlLbl.Font = Enum.Font.GothamBold
		lvlLbl.TextSize = 13
		lvlLbl.TextColor3 = Color3.fromRGB(255, 218, 75)
		lvlLbl.TextStrokeColor3 = Color3.fromRGB(28, 48, 78)
		lvlLbl.TextStrokeTransparency = 0.2
		lvlLbl.Parent = bb
	end

	local isVIP = (data.gemPerks and data.gemPerks.VIPCrown == true)
	local okM, MonetizationService = pcall(function()
		return require(ServerScriptService.Services.MonetizationService)
	end)
	if okM and MonetizationService and MonetizationService.GetPassOwned(player, "VIP_2X") then
		isVIP = true
	end

	local nameLbl = bb:FindFirstChild("NameLbl")
	local lvlLbl = bb:FindFirstChild("LvlLbl")
	if nameLbl then
		nameLbl.Text = (isVIP and "[VIP] " or "") .. player.DisplayName
	end
	if lvlLbl then
		local r = tonumber(data.rebirthCount) or 0
		lvlLbl.Text = "[LVL " .. tostring(data.level or 1) .. "]" .. (r > 0 and ("  •  Rebirth " .. r) or "")
	end
end

-- ===== Gems, XP & Perks =====

function ProgressionService.GetGemCoinMultiplier(player)
	local data = dataFor(player)
	if data and data.gemPerks and data.gemPerks.VIPCrown == true then
		return 1.25
	end
	return 1
end

function ProgressionService.AddGems(player, amount, reason)
	local data = dataFor(player)
	if not data then return end
	ensureTables(data)
	local n = math.floor(tonumber(amount) or 0)
	if n <= 0 then return end
	data.gems += n
	if reason then
		firePopup(player, "gems", "+" .. tostring(n) .. " Gems!")
	end
end

function ProgressionService.RecordGoldenEgg(player, delta)
	local data = dataFor(player)
	if not data then return end
	ensureTables(data)
	local d = math.max(1, math.floor(tonumber(delta) or 1))
	data.goldenEggsCount = (data.goldenEggsCount or 0) + d
	local okQ, QuestService = pcall(function()
		return require(ServerScriptService.Services.QuestService)
	end)
	if okQ and QuestService then
		QuestService.Track(player, "goldenEgg", d)
	end
end

function ProgressionService.AddXP(player, amount, showFloat)
	local data = dataFor(player)
	if not data then return end
	ensureTables(data)
	local n = tonumber(amount) or 0
	if n <= 0 then return end
	if data.gemPerks and data.gemPerks.AutoPerk == true then
		n *= 1.20
	end
	n = math.max(1, math.floor(n + 0.5))
	data.xp += n

	local leveled = false
	while data.level < SimulatorData.MaxLevel do
		local need = SimulatorData.GetXPForLevel(data.level)
		if data.xp >= need then
			data.xp -= need
			data.level += 1
			leveled = true
			local gemPrize = SimulatorData.GetLevelGemReward(data.level)
			data.gems += gemPrize
			local coinPrize = math.floor(currentEggBaseValue(player) * 180 + data.level * 500)
			addMoney(player, coinPrize)
			notify(player, "rebirth", "LEVEL UP! LVL " .. data.level .. "! +" .. gemPrize .. " Gems & +$" .. FormatNumber.fmt(coinPrize) .. "!")
			firePopup(player, "levelup", "LEVEL " .. data.level .. "! +" .. gemPrize .. " Gems")
		else
			break
		end
	end
	if leveled then
		refreshNametag(player)
	elseif showFloat then
		firePopup(player, "xp", "+" .. n .. " XP")
	end
end

function ProgressionService.AddInventoryItem(player, itemId, qty)
	local data = dataFor(player)
	if not data or not SimulatorData.ItemById[itemId] then return false end
	ensureTables(data)
	local n = math.max(1, math.floor(tonumber(qty) or 1))
	data.inventory[itemId] = (tonumber(data.inventory[itemId]) or 0) + n
	return true
end

-- ===== Overdrive ("SPEED UP [⚡]") =====

function ProgressionService.GetOverdriveMultiplier(player)
	local rt = runtime[player]
	if rt and (rt.overdriveUntil or 0) > os.clock() then
		return SimulatorData.OverdriveSpeedMult
	end
	return 1
end

function ProgressionService.ActivateOverdrive(player, spendGems)
	local data = dataFor(player)
	local rt = runtime[player]
	if not data or not rt then return false, "Not ready" end
	ensureTables(data)
	local now = os.clock()

	if (rt.overdriveUntil or 0) > now and not spendGems then
		local left = math.ceil(rt.overdriveUntil - now)
		return false, "Overdrive already active (" .. left .. "s left)!"
	end

	if (rt.overdriveCooldownUntil or 0) > now then
		if spendGems == true then
			if data.gems < SimulatorData.OverdriveGemCost then
				return false, "Need " .. SimulatorData.OverdriveGemCost .. " Gems for instant Speed Up"
			end
			data.gems -= SimulatorData.OverdriveGemCost
		else
			local cd = math.ceil(rt.overdriveCooldownUntil - now)
			return false, "Speed Up cooling down (" .. cd .. "s) — or boost in Shop!"
		end
	end

	rt.overdriveUntil = math.max(now, rt.overdriveUntil or 0) + SimulatorData.OverdriveDuration
	rt.overdriveCooldownUntil = now + SimulatorData.OverdriveCooldown
	ProgressionService.AddXP(player, 18, true)
	notify(player, "zone", "FACTORY OVERDRIVE! 1.75x Egg & Belt Speed for " .. SimulatorData.OverdriveDuration .. "s!")
	firePopup(player, "boost", "1.75x SPEED UP!")
	return true, SimulatorData.OverdriveDuration
end

-- ===== Live Factory Telemetry (Production/sec + Storage Capacity) =====

function ProgressionService.GetFactoryTelemetry(player)
	local data = dataFor(player)
	if not data then
		return { eggsPerSec = 0, coinsPerSec = 0, storedWeight = 0, maxCapacity = 220 }
	end
	local FactoryService = require(ServerScriptService.Services.FactoryService)
	local WorldEventService = require(ServerScriptService.Services.WorldEventService)
	local LorryService = require(ServerScriptService.Services.LorryService)
	local ConveyorService = require(ServerScriptService.Services.ConveyorService)

	local baseLayMult = GameConfig.GetEggLayMult(data.eggSpeedTier or 0)
	if FactoryService.IsFed(player) then
		baseLayMult /= FactoryData.FeedLaySpeedMult
	end
	baseLayMult /= ProgressionService.GetOverdriveMultiplier(player)

	local rebirthMult = GameConfig.GetRebirthMultiplier(data.rebirthCount)
	local eggsPerSec = 0
	local coinsPerSec = 0

	for _, entry in ipairs(AnimalData.Levels) do
		local lvl = entry.Level
		local baseCnt = tonumber(data.owned and (data.owned[lvl] or data.owned[tostring(lvl)])) or 0
		local units = baseCnt
		local st = data.starred and (data.starred[lvl] or data.starred[tostring(lvl)])
		if type(st) == "table" then
			for s = 1, AnimalData.MaxStar do
				local sc = tonumber(st[s] or st[tostring(s)]) or 0
				if sc > 0 then
					units += sc * (AnimalData.StarOutputMult[s] or 1)
				end
			end
		end
		for _, zList in pairs(data.mutations or {}) do
			for _, m in ipairs(zList) do
				if m.level == lvl then
					local mDef = AnimalData.MutationById[m.mut]
					units += (mDef and mDef.Mult or 2)
				end
			end
		end

		if units > 0 then
			local wMult = WorldEventService.GetWeatherLayMultiplier(entry.Type)
			local interval = math.max(0.18, entry.LaySpeed * (baseLayMult / math.max(0.1, wMult)))
			local eps = units / interval
			eggsPerSec += eps
			local proc = FactoryService.GetProcessingMultiplier(player, lvl, "Lorry")
			coinsPerSec += eps * AnimalData.GetEggValue(lvl, rebirthMult) * proc
		end
	end

	local lorry = LorryService.GetInfo(player)
	local fSnap = FactoryService.GetSnapshot(player)
	local beltWeight = 0
	for _, z in ipairs(ZoneData.Zones) do
		beltWeight += (ConveyorService.GetQueueWeight(z.Id, player) or 0)
	end

	local storedWeight = math.floor((lorry.loadedWeight or 0) + (fSnap.siloWeight or 0) + (fSnap.heliWeight or 0) + beltWeight + 0.5)
	local maxCap = math.max(20, math.floor((lorry.capacity or 20) + (fSnap.siloCap or 200) + (fSnap.heliUnlocked and (fSnap.heliCap or 0) or 0) + 0.5))

	return {
		eggsPerSec = math.floor(eggsPerSec * 10 + 0.5) / 10,
		coinsPerSec = math.floor(coinsPerSec + 0.5),
		storedWeight = math.min(storedWeight, maxCap),
		maxCapacity = maxCap,
	}
end

-- ===== Quick-Sell & Dispatch ("SELL EGGS" / "COLLECT EGGS [E]") =====

function ProgressionService.SellAllEggs(player)
	local data = dataFor(player)
	if not data then return false, "No data" end
	local LorryService = require(ServerScriptService.Services.LorryService)
	local TrainService = require(ServerScriptService.Services.TrainService)
	local FactoryService = require(ServerScriptService.Services.FactoryService)

	local sentAny = false
	if LorryService.Depart(player) then
		sentAny = true
	end
	if data.trainUnlocked and TrainService.Depart(player) then
		sentAny = true
	end
	if data.heliUnlocked and FactoryService.DepartHeli(player) then
		sentAny = true
	end

	local siloCash, siloCount = 0, 0
	if FactoryService.QuickSellSilo then
		siloCash, siloCount = FactoryService.QuickSellSilo(player)
	end

	if siloCash > 0 then
		ProgressionService.AddXP(player, math.clamp(siloCount * 2, 10, 120), false)
		firePopup(player, "coins", "+$" .. FormatNumber.fmt(siloCash))
		notify(player, "payout", "SOLD " .. siloCount .. " STORED EGGS +$" .. FormatNumber.fmt(siloCash) .. "!")
		return true, siloCash
	elseif sentAny then
		ProgressionService.AddXP(player, 15, false)
		firePopup(player, "coins", "DELIVERY SENT!")
		notify(player, "payout", "Delivery fleet dispatched to Egg Market!")
		return true, 0
	end

	return false, "Waiting for eggs to load onto the truck or silo!"
end

-- ===== Grant Reward Helper =====

local function grantHatchedMutant(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	local data = dataFor(player)
	if not data then return "Mutant Pet" end
	local topZone = "Coop"
	for _, zid in ipairs(ZoneData.Order) do
		if data.zonesUnlocked and data.zonesUnlocked[zid] then
			topZone = zid
		end
	end
	local zone = ZoneData.ById[topZone]
	local zoneLevels = {}
	for _, e in ipairs(AnimalData.Levels) do
		if e.Type == zone.AnimalType then
			table.insert(zoneLevels, e.Level)
		end
	end
	local chosenIdx = 1
	for idx, lvl in ipairs(zoneLevels) do
		local baseOwned = tonumber(data.owned and (data.owned[lvl] or data.owned[tostring(lvl)])) or 0
		local hasStar = false
		local st = data.starred and (data.starred[lvl] or data.starred[tostring(lvl)])
		if type(st) == "table" then
			for _, sc in pairs(st) do
				if (tonumber(sc) or 0) > 0 then hasStar = true break end
			end
		end
		if baseOwned > 0 or hasStar then
			chosenIdx = idx
		end
	end
	-- Lucky 30% chance to hatch +1 tier higher within the same unlocked habitat!
	if chosenIdx < #zoneLevels and math.random() < 0.30 then
		chosenIdx += 1
	end
	local chosenLvl = zoneLevels[chosenIdx] or 1

	local mut = AnimalData.Mutations[math.random(1, #AnimalData.Mutations)]
	data.mutations = data.mutations or {}
	data.mutations[topZone] = data.mutations[topZone] or {}
	table.insert(data.mutations[topZone], { level = chosenLvl, mut = mut.Id })
	data.codex = data.codex or {}
	data.codex["L" .. chosenLvl] = true
	data.codex["M_" .. mut.Id] = true
	AnimalService.RebuildAllVisuals(player)
	-- Also ensure lay thread runs for the newly hatched mutant level!
	if AnimalService.LoadPlayer then
		AnimalService.LoadPlayer(player, data)
	end
	ProgressionService.RecordGoldenEgg(player, 1)
	local info = AnimalData.Get(chosenLvl)
	return mut.Name .. " " .. (info and info.Name or zone.AnimalType) .. " (" .. mut.Mult .. "x)"
end

-- ===== Lucky Spin Wheel =====

function ProgressionService.SpinWheel(player, useGemsIfCooldown)
	local data = dataFor(player)
	if not data then return false, "No data" end
	ensureTables(data)

	local now = os.time()
	local freeReady = (data.lastFreeSpin == 0) or ((now - data.lastFreeSpin) >= SimulatorData.WheelCooldownSeconds)
	local tickets = tonumber(data.inventory.SpinTicket) or 0

	if freeReady then
		data.lastFreeSpin = now
	elseif tickets > 0 then
		data.inventory.SpinTicket = (tickets - 1 > 0) and (tickets - 1) or nil
	elseif useGemsIfCooldown == true then
		if data.gems < SimulatorData.GemSpinCost then
			return false, "Need " .. SimulatorData.GemSpinCost .. " Gems for an extra spin"
		end
		data.gems -= SimulatorData.GemSpinCost
	else
		local rem = math.max(1, SimulatorData.WheelCooldownSeconds - (now - data.lastFreeSpin))
		return false, "Next free spin in " .. math.ceil(rem / 60) .. "m (or use 35 Gems!)"
	end

	data.spinCount = (data.spinCount or 0) + 1

	local totalW = 0
	for _, p in ipairs(SimulatorData.WheelPrizes) do totalW += p.Weight end
	local r = math.random() * totalW
	local acc = 0
	local chosen = SimulatorData.WheelPrizes[1]
	for _, p in ipairs(SimulatorData.WheelPrizes) do
		acc += p.Weight
		if r <= acc then
			chosen = p
			break
		end
	end

	local summary = chosen.Label
	if chosen.Kind == "CashMult" then
		local cash = math.max(1500, math.floor(currentEggBaseValue(player) * chosen.Mult))
		addMoney(player, cash)
		summary = "+$" .. FormatNumber.fmt(cash) .. " Coins!"
		firePopup(player, "coins", "+$" .. FormatNumber.fmt(cash))
	elseif chosen.Kind == "Gems" then
		ProgressionService.AddGems(player, chosen.Amount, true)
		summary = "+" .. chosen.Amount .. " Gems!"
	elseif chosen.Kind == "HatchEggs" then
		data.hatchProgress = (tonumber(data.hatchProgress) or 0) + chosen.Amount
		summary = "+" .. chosen.Amount .. " Hatcher Eggs!"
	elseif chosen.Kind == "Yolks" then
		data.goldenYolks = (tonumber(data.goldenYolks) or 0) + chosen.Amount
		ProgressionService.RecordGoldenEgg(player, chosen.Amount)
		summary = "+" .. chosen.Amount .. " Golden Egg!"
		firePopup(player, "golden", "+1 Golden Egg!")
	elseif chosen.Kind == "Item" and chosen.ItemId then
		ProgressionService.AddInventoryItem(player, chosen.ItemId, chosen.Amount or 1)
		local def = SimulatorData.ItemById[chosen.ItemId]
		summary = "+1 " .. (def and def.Name or chosen.ItemId) .. " (in Inventory)!"
	end

	ProgressionService.AddXP(player, 35, false)
	notify(player, "daily", "SPIN WHEEL PRIZE: " .. summary)
	return true, {
		slice = chosen.Index,
		id = chosen.Id,
		label = chosen.Label,
		summary = summary,
	}
end

-- ===== Timed Playtime Treasure Chest =====

function ProgressionService.ClaimPlaytimeChest(player)
	local data = dataFor(player)
	local rt = runtime[player]
	if not data or not rt then return false, "No data" end
	ensureTables(data)

	local now = os.clock()
	if now < (rt.chestReadyAt or 0) then
		local rem = math.ceil((rt.chestReadyAt or 0) - now)
		return false, string.format("Chest opens in %02d:%02d!", math.floor(rem / 60), rem % 60)
	end

	local tier = math.clamp(rt.chestTier or 1, 1, #SimulatorData.PlaytimeChests)
	local def = SimulatorData.PlaytimeChests[tier]
	local cash = math.max(1000 * tier, math.floor(currentEggBaseValue(player) * def.CashMult))
	addMoney(player, cash)
	ProgressionService.AddGems(player, def.Gems, true)

	local parts = { "+$" .. FormatNumber.fmt(cash), "+" .. def.Gems .. " Gems" }
	if (def.Yolks or 0) > 0 then
		data.goldenYolks = (tonumber(data.goldenYolks) or 0) + def.Yolks
		ProgressionService.RecordGoldenEgg(player, def.Yolks)
		table.insert(parts, "+" .. def.Yolks .. " Golden Egg")
	end
	if def.ItemId then
		ProgressionService.AddInventoryItem(player, def.ItemId, 1)
		local it = SimulatorData.ItemById[def.ItemId]
		table.insert(parts, "+1 " .. (it and it.Name or def.ItemId))
	end

	local nextTier = (tier % #SimulatorData.PlaytimeChests) + 1
	rt.chestTier = nextTier
	rt.chestReadyAt = now + SimulatorData.PlaytimeChests[nextTier].WaitSec

	ProgressionService.AddXP(player, 45, false)
	local summary = table.concat(parts, " • ")
	notify(player, "daily", def.Title .. "! " .. summary)
	firePopup(player, "coins", "+$" .. FormatNumber.fmt(cash))
	return true, { tier = tier, title = def.Title, summary = summary }
end

-- ===== Promo Codes =====

function ProgressionService.RedeemCode(player, rawCode)
	local data = dataFor(player)
	if not data then return false, "No data" end
	ensureTables(data)
	if type(rawCode) ~= "string" then return false, "Enter a code first!" end

	local clean = rawCode:upper():gsub("%s+", "")
	if clean == "" or #clean > 24 then
		return false, "Invalid promo code"
	end
	local def = PROMO_CODES[clean]
	if not def then
		return false, "Unknown code '" .. clean .. "'"
	end
	if data.redeemedCodes[clean] then
		return false, "Code '" .. clean .. "' already redeemed!"
	end

	data.redeemedCodes[clean] = true
	if (def.Cash or 0) > 0 then addMoney(player, def.Cash) end
	if (def.Gems or 0) > 0 then ProgressionService.AddGems(player, def.Gems, true) end
	if (def.Yolks or 0) > 0 then
		data.goldenYolks = (tonumber(data.goldenYolks) or 0) + def.Yolks
		ProgressionService.RecordGoldenEgg(player, def.Yolks)
	end
	if def.ItemId and (def.ItemQty or 0) > 0 then
		ProgressionService.AddInventoryItem(player, def.ItemId, def.ItemQty)
	end
	ProgressionService.AddXP(player, 60, false)
	notify(player, "purchase", "CODE '" .. clean .. "' REDEEMED! " .. def.Label)
	return true, def.Label
end

-- ===== Consumable Inventory Usage =====

function ProgressionService.UseInventoryItem(player, itemId)
	local data = dataFor(player)
	if not data or type(itemId) ~= "string" then return false, "Invalid item" end
	ensureTables(data)
	local have = tonumber(data.inventory[itemId]) or 0
	if have <= 0 then
		return false, "You don't own any " .. tostring(itemId)
	end
	data.inventory[itemId] = (have - 1 > 0) and (have - 1) or nil

	if itemId == "BoostPotion" then
		data.dailyBoostMult = math.max(2, tonumber(data.dailyBoostMult) or 2)
		data.dailyBoostUntil = math.max(os.time(), tonumber(data.dailyBoostUntil) or 0) + 180
		if runtime[player] then
			runtime[player].overdriveUntil = os.clock() + 60
		end
		notify(player, "purchase", "2x Turbo Potion activated for 3 minutes!")
		firePopup(player, "boost", "2X BOOST (3m)!")
		return true, "2x Boost Active!"
	elseif itemId == "SpinTicket" then
		-- Refund ticket into SpinWheel which consumes it cleanly
		data.inventory[itemId] = (tonumber(data.inventory[itemId]) or 0) + 1
		return ProgressionService.SpinWheel(player, false)
	elseif itemId == "HatchTicket" then
		local petDesc = grantHatchedMutant(player)
		ProgressionService.AddXP(player, 75, false)
		notify(player, "zone", "CAPSULE HATCHED: " .. petDesc .. "!")
		firePopup(player, "golden", "NEW " .. petDesc)
		return true, petDesc
	elseif itemId == "SuperFeed" then
		local FactoryService = require(ServerScriptService.Services.FactoryService)
		FactoryService.RefillFeed(player)
		ProgressionService.AddXP(player, 250, true)
		notify(player, "daily", "Golden Grain Sack used! All troughs full + 250 XP!")
		return true, "Troughs Full + 250 XP!"
	end

	return false, "Unknown item"
end

-- ===== Gem Shop Purchases =====

function ProgressionService.BuyGemItem(player, shopId)
	local data = dataFor(player)
	if not data or type(shopId) ~= "string" then return false, "Invalid item" end
	ensureTables(data)
	local def = SimulatorData.GemShopById[shopId]
	if not def then return false, "Unknown Gem Shop item" end

	if def.Kind == "Perk" and data.gemPerks[def.PerkId] == true then
		return false, "Already owned!"
	end
	if data.gems < def.Gems then
		return false, "Need " .. def.Gems .. " Gems (have " .. data.gems .. ")"
	end
	data.gems -= def.Gems

	if def.Kind == "CashMult" then
		local cash = math.max(def.MinCash or 5000, math.floor(currentEggBaseValue(player) * def.Mult))
		addMoney(player, cash)
		notify(player, "purchase", "Bought " .. def.Name .. " (+$" .. FormatNumber.fmt(cash) .. ")!")
		firePopup(player, "coins", "+$" .. FormatNumber.fmt(cash))
	elseif def.Kind == "Item" then
		ProgressionService.AddInventoryItem(player, def.ItemId, def.Amount or 1)
		notify(player, "purchase", def.Name .. " added to your Inventory!")
	elseif def.Kind == "Yolks" then
		data.goldenYolks = (tonumber(data.goldenYolks) or 0) + (def.Amount or 1)
		ProgressionService.RecordGoldenEgg(player, def.Amount or 1)
		notify(player, "purchase", "+" .. (def.Amount or 1) .. " Golden Egg acquired!")
	elseif def.Kind == "Perk" then
		data.gemPerks[def.PerkId] = true
		if def.PerkId == "AutoPerk" then
			data.autoCollect = true
			local LorryService = require(ServerScriptService.Services.LorryService)
			LorryService.SetAutoDepart(player, true)
		end
		refreshNametag(player)
		notify(player, "rebirth", def.Name .. " UNLOCKED PERMANENTLY!")
	end

	ProgressionService.AddXP(player, 40, false)
	return true, def.Name
end

-- ===== Trading (Wholesale Market & Neighbor Care Packages) =====

function ProgressionService.ExecuteTrade(player, offerId)
	local data = dataFor(player)
	if not data or type(offerId) ~= "string" then return false, "Invalid offer" end
	ensureTables(data)

	if offerId == "tr_hatch_gems" then
		local cur = tonumber(data.hatchProgress) or 0
		if cur < 15 then return false, "Need 15 Hatcher Eggs (divert eggs in Chickens/Pets!)" end
		data.hatchProgress = cur - 15
		ProgressionService.AddGems(player, 35, true)
		ProgressionService.AddXP(player, 30, false)
		notify(player, "daily", "Traded 15 Hatcher Eggs for +35 Gems!")
		return true
	elseif offerId == "tr_yolk_gems" then
		local cur = math.floor(tonumber(data.goldenYolks) or 0)
		if cur < 1 then return false, "Need 1 Golden Egg to trade" end
		data.goldenYolks = cur - 1
		ProgressionService.AddGems(player, 65, true)
		ProgressionService.AddXP(player, 35, false)
		notify(player, "daily", "Traded 1 Golden Egg for +65 Gems!")
		return true
	elseif offerId == "tr_gems_yolk" then
		if data.gems < 85 then return false, "Need 85 Gems" end
		data.gems -= 85
		data.goldenYolks = math.floor(tonumber(data.goldenYolks) or 0) + 1
		ProgressionService.RecordGoldenEgg(player, 1)
		ProgressionService.AddXP(player, 35, false)
		notify(player, "daily", "Exchanged 85 Gems for +1 Golden Egg!")
		return true
	elseif offerId == "tr_coins_pack" then
		local cost = math.max(1500, math.floor(currentEggBaseValue(player) * 350))
		if data.money < cost then return false, "Need $" .. FormatNumber.fmt(cost) .. " Coins" end
		data.money -= cost
		ProgressionService.AddInventoryItem(player, "SuperFeed", 1)
		ProgressionService.AddGems(player, 15, true)
		ProgressionService.AddXP(player, 25, false)
		notify(player, "daily", "Traded $" .. FormatNumber.fmt(cost) .. " for Grain Sack + 15 Gems!")
		return true
	end

	return false, "Unknown trade offer"
end

function ProgressionService.SendNeighborGift(player, targetUserId)
	local data = dataFor(player)
	local rt = runtime[player]
	if not data or not rt then return false, "Not ready" end
	local uid = tonumber(targetUserId)
	if not uid or uid == player.UserId then
		return false, "Pick another farmer in the neighborhood!"
	end
	local target = Players:GetPlayerByUserId(uid)
	local tData = target and dataFor(target)
	if not target or not tData then
		return false, "Neighbor is not in the server right now"
	end
	local now = os.clock()
	if now - (rt.lastGiftAt or 0) < 35 then
		local waitSec = math.ceil(35 - (now - rt.lastGiftAt))
		return false, "Wait " .. waitSec .. "s before sending another gift crate!"
	end
	rt.lastGiftAt = now

	local bonusCash = math.max(2000, math.floor(currentEggBaseValue(target) * 200))
	addMoney(target, bonusCash)
	tData.hatchProgress = (tonumber(tData.hatchProgress) or 0) + 5
	ProgressionService.AddGems(player, 15, true)
	ProgressionService.AddXP(player, 40, false)

	notify(player, "daily", "Sent Egg Gift Crate to " .. target.DisplayName .. "! (+15 Generosity Gems)")
	notify(target, "daily", player.DisplayName .. " sent you an Egg Gift Crate! (+$" .. FormatNumber.fmt(bonusCash) .. " & +5 Hatcher Eggs!)")
	return true
end

-- ===== Auto-Collect & Settings =====

function ProgressionService.SetAutoCollect(player, enabled)
	local data = dataFor(player)
	if not data then return false end
	ensureTables(data)
	local on = (enabled == true)
	data.autoCollect = on
	local LorryService = require(ServerScriptService.Services.LorryService)
	local TrainService = require(ServerScriptService.Services.TrainService)
	LorryService.SetAutoDepart(player, on)
	if data.trainUnlocked then
		TrainService.SetAutoDepart(player, on)
	end
	return true, on
end

function ProgressionService.UpdateSetting(player, key, val)
	local data = dataFor(player)
	if not data or type(key) ~= "string" then return false, "Invalid setting" end
	ensureTables(data)
	local allowed = { musicOn = true, sfxOn = true, popupsOn = true, cameraFX = true }
	if not allowed[key] then return false, "Unknown setting" end
	local b = (val == true)
	data.settings[key] = b
	if key == "musicOn" then
		player:SetAttribute("MusicMuted", not b)
	elseif key == "sfxOn" then
		player:SetAttribute("SFXMuted", not b)
	end
	return true, b
end

-- ===== 3D In-World Interactive Prompts & Floating Callouts (Image 2 Polish) =====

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

local function makeCalloutBillboard(parent, title, bgCol, strokeCol, offsetY, width)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, width or 180, 0, 44)
	bb.StudsOffset = Vector3.new(0, offsetY or 3.0, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 145
	bb.Parent = parent

	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, 0, 1, 0)
	f.BackgroundColor3 = bgCol
	f.BorderSizePixel = 0
	f.Parent = bb
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 12)
	local st = Instance.new("UIStroke")
	st.Color = strokeCol or Color3.fromRGB(255, 255, 255)
	st.Thickness = 2.5
	st.Parent = f

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -12, 1, -4)
	lbl.Position = UDim2.new(0, 6, 0, 2)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextStrokeColor3 = Color3.fromRGB(24, 40, 24)
	lbl.TextStrokeTransparency = 0.25
	lbl.TextWrapped = true
	lbl.Text = title
	lbl.Parent = f
	return lbl, bb
end

function ProgressionService.RefreshWorldCallouts(player)
	local data = dataFor(player)
	local rt = runtime[player]
	if not data or not rt or not rt.worldFolder or not rt.worldFolder.Parent then return end
	local PlotService = require(ServerScriptService.Services.PlotService)
	local zOff = PlotService.GetPlotZ(player)

	-- Update Packer Upgrade billboard text
	if rt.packerLbl then
		local pTier = data.packerTier or 0
		local cost = FactoryData.GetPackerCost(pTier)
		local pName = FactoryData.PackerNames[pTier] or "Egg Washer"
		if cost then
			rt.packerLbl.Text = "UPGRADE [E]  •  $" .. FormatNumber.fmt(cost) .. "\n" .. pName
		else
			rt.packerLbl.Text = "EGG PACKER MAX!\n" .. pName
		end
	end

	-- Position Unlock Area Padlock Hologram at the NEXT locked zone!
	local nextZone = nil
	for _, zId in ipairs(ZoneData.Order) do
		if not (data.zonesUnlocked and data.zonesUnlocked[zId]) then
			nextZone = ZoneData.ById[zId]
			break
		end
	end

	if nextZone then
		if not rt.lockModel or not rt.lockModel.Parent then
			local m = Instance.new("Model")
			m.Name = "UnlockZoneHolo"
			local ring = makePart({
				Name = "HoloRing",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.25, 11, 11),
				Color = Color3.fromRGB(115, 238, 255),
				Material = Enum.Material.Neon,
				Transparency = 0.45,
			}, m)
			m.PrimaryPart = ring
			local shackle = makePart({
				Name = "LockShackle",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.7, 2.8, 2.8),
				Color = Color3.fromRGB(210, 218, 228),
				Material = Enum.Material.Metal,
			}, m)
			local body = makePart({
				Name = "LockBody",
				Size = Vector3.new(3.2, 2.8, 1.2),
				Color = Color3.fromRGB(255, 200, 48),
				Material = Enum.Material.Metal,
			}, m)
			local lbl = makeCalloutBillboard(
				body,
				"UNLOCK AREA [E]",
				Color3.fromRGB(48, 138, 218),
				Color3.fromRGB(165, 238, 255),
				3.4,
				210
			)
			local pr = Instance.new("ProximityPrompt")
			pr.ObjectText = "Locked Habitat"
			pr.ActionText = "Unlock Area"
			pr.HoldDuration = 0.15
			pr.MaxActivationDistance = 18
			pr.RequiresLineOfSight = false
			pr.Parent = body
			pr.Triggered:Connect(function(plr)
				if plr ~= player then return end
				local curNext = rt.nextZoneId
				if not curNext then return end
				local AnimalService = require(ServerScriptService.Services.AnimalService)
				local ok, res = AnimalService.UnlockZone(player, curNext)
				if ok then
					ProgressionService.AddXP(player, 120, true)
					notify(player, "zone", tostring(res) .. " UNLOCKED!")
					ProgressionService.RefreshWorldCallouts(player)
				elseif res then
					notify(player, "error", res)
				end
				local EconomyService = require(ServerScriptService.Services.EconomyService)
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local re = remotes and remotes:FindFirstChild("RE_DataUpdate")
				if re then re:FireClient(player, EconomyService.GetSnapshot(player)) end
			end)
			m.Parent = rt.worldFolder
			rt.lockModel = m
			rt.lockLbl = lbl
			rt.lockPrompt = pr
		end

		rt.nextZoneId = nextZone.Id
		local pos = Vector3.new(nextZone.Origin.X, 0.3, nextZone.Origin.Z + nextZone.PenSize.Z / 2 + 4 + zOff)
		local ring = rt.lockModel:FindFirstChild("HoloRing")
		local body = rt.lockModel:FindFirstChild("LockBody")
		local shackle = rt.lockModel:FindFirstChild("LockShackle")
		if ring then ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)) end
		if body then body.CFrame = CFrame.new(pos + Vector3.new(0, 3.0, 0)) end
		if shackle then shackle.CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)) end
		if rt.lockLbl then
			rt.lockLbl.Text = "UNLOCK " .. nextZone.Name:upper() .. "\n$" .. FormatNumber.fmt(nextZone.UnlockCost) .. " Earned [E]"
		end
		if rt.lockPrompt then
			rt.lockPrompt.ObjectText = nextZone.Name
			rt.lockPrompt.ActionText = "Unlock ($" .. FormatNumber.fmt(nextZone.UnlockCost) .. " Earned)"
		end
	elseif rt.lockModel then
		rt.lockModel:Destroy()
		rt.lockModel = nil
		rt.nextZoneId = nil
	end
end

local function buildPlotCallouts(player, rt)
	local PlotService = require(ServerScriptService.Services.PlotService)
	local dyn = PlotService.GetDynamicFolder(player)
	local zOff = PlotService.GetPlotZ(player)

	local folder = Instance.new("Folder")
	folder.Name = "SimWorldPrompts"
	folder.Parent = dyn
	rt.worldFolder = folder

	-- 1. Wicker Egg Basket near Coop Conveyor ("COLLECT EGGS [E]")
	local basketPos = Vector3.new(11.5, 0.9, 13.5 + zOff)
	local basket = makePart({
		Name = "EggBasket",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.8, 3.4, 3.4),
		Color = Color3.fromRGB(194, 138, 68),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		CFrame = CFrame.new(basketPos) * CFrame.Angles(0, 0, math.rad(90)),
	}, folder)
	local eggColors = {
		Color3.fromRGB(255, 216, 66),
		Color3.fromRGB(122, 206, 255),
		Color3.fromRGB(255, 146, 196),
		Color3.fromRGB(255, 250, 235),
	}
	for i, col in ipairs(eggColors) do
		local ang = (i - 1) * (math.pi / 2)
		makePart({
			Name = "BasketEgg_" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.0, 1.25, 1.0),
			Color = col,
			CFrame = CFrame.new(basketPos + Vector3.new(math.cos(ang) * 0.75, 1.05, math.sin(ang) * 0.75)),
		}, folder)
	end
	makeCalloutBillboard(basket, "COLLECT / SELL [E]", Color3.fromRGB(235, 148, 38), Color3.fromRGB(255, 238, 175), 2.8, 170)
	local bPrompt = Instance.new("ProximityPrompt")
	bPrompt.ObjectText = "Farm Egg Basket"
	bPrompt.ActionText = "Collect & Dispatch Eggs"
	bPrompt.HoldDuration = 0
	bPrompt.MaxActivationDistance = 14
	bPrompt.RequiresLineOfSight = false
	bPrompt.Parent = basket
	bPrompt.Triggered:Connect(function(plr)
		if plr ~= player then return end
		ProgressionService.SellAllEggs(player)
		local EconomyService = require(ServerScriptService.Services.EconomyService)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local re = remotes and remotes:FindFirstChild("RE_DataUpdate")
		if re then re:FireClient(player, EconomyService.GetSnapshot(player)) end
	end)

	-- 2. Egg Wash & Sorting Station Upgrade Pad ("UPGRADE [E]") at Packer X=272, Z=45+zOff
	local packerAnchor = makePart({
		Name = "PackerUpgradeAnchor",
		Size = Vector3.new(1, 1, 1),
		Transparency = 1,
		CFrame = CFrame.new(272, 4.2, 45 + zOff),
	}, folder)
	rt.packerLbl = makeCalloutBillboard(packerAnchor, "UPGRADE [E]\nEgg Wash & Sorting", Color3.fromRGB(58, 194, 72), Color3.fromRGB(215, 255, 195), 2.6, 196)
	local pPrompt = Instance.new("ProximityPrompt")
	pPrompt.ObjectText = "Egg Wash & Sorting Station"
	pPrompt.ActionText = "Upgrade Station"
	pPrompt.HoldDuration = 0.1
	pPrompt.MaxActivationDistance = 16
	pPrompt.RequiresLineOfSight = false
	pPrompt.Parent = packerAnchor
	pPrompt.Triggered:Connect(function(plr)
		if plr ~= player then return end
		local FactoryService = require(ServerScriptService.Services.FactoryService)
		local ok, res = FactoryService.HandleAction(player, "upgradePacker")
		if ok then
			ProgressionService.AddXP(player, 45, true)
			notify(player, "zone", "Egg Wash & Sorting upgraded to Lv" .. tostring(res) .. "!")
			ProgressionService.RefreshWorldCallouts(player)
		elseif res then
			notify(player, "error", res)
		end
		local EconomyService = require(ServerScriptService.Services.EconomyService)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local re = remotes and remotes:FindFirstChild("RE_DataUpdate")
		if re then re:FireClient(player, EconomyService.GetSnapshot(player)) end
	end)

	-- 3. Glowing Green Delivery Ring at Lorry Bay #1 ("DELIVER EGGS [E]")
	local bayPos = Vector3.new(274, 0.56, 58 + zOff)
	local bayRing = makePart({
		Name = "DeliverRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.18, 13.5, 13.5),
		Color = Color3.fromRGB(82, 238, 118),
		Material = Enum.Material.Neon,
		Transparency = 0.45,
		CFrame = CFrame.new(bayPos) * CFrame.Angles(0, 0, math.rad(90)),
	}, folder)
	makeCalloutBillboard(bayRing, "DELIVER EGGS [E]", Color3.fromRGB(46, 178, 84), Color3.fromRGB(195, 255, 210), 6.2, 170)
	local dPrompt = Instance.new("ProximityPrompt")
	dPrompt.ObjectText = "Delivery Truck Bay"
	dPrompt.ActionText = "Send Delivery Truck!"
	dPrompt.HoldDuration = 0
	dPrompt.MaxActivationDistance = 18
	dPrompt.RequiresLineOfSight = false
	dPrompt.Parent = bayRing
	dPrompt.Triggered:Connect(function(plr)
		if plr ~= player then return end
		ProgressionService.SellAllEggs(player)
		local EconomyService = require(ServerScriptService.Services.EconomyService)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local re = remotes and remotes:FindFirstChild("RE_DataUpdate")
		if re then re:FireClient(player, EconomyService.GetSnapshot(player)) end
	end)
end

-- ===== Action Dispatcher for RF_SimAction =====

function ProgressionService.HandleAction(player, action, arg1, arg2)
	if action == "spinWheel" then
		return ProgressionService.SpinWheel(player, arg1 == true)
	elseif action == "claimChest" then
		return ProgressionService.ClaimPlaytimeChest(player)
	elseif action == "redeemCode" then
		return ProgressionService.RedeemCode(player, arg1)
	elseif action == "useItem" then
		return ProgressionService.UseInventoryItem(player, arg1)
	elseif action == "buyGemItem" then
		return ProgressionService.BuyGemItem(player, arg1)
	elseif action == "tradeOffer" then
		return ProgressionService.ExecuteTrade(player, arg1)
	elseif action == "giftNeighbor" then
		return ProgressionService.SendNeighborGift(player, arg1)
	elseif action == "speedUp" then
		return ProgressionService.ActivateOverdrive(player, arg1 == true)
	elseif action == "sellEggs" then
		return ProgressionService.SellAllEggs(player)
	elseif action == "setAutoCollect" then
		return ProgressionService.SetAutoCollect(player, arg1)
	elseif action == "setSetting" then
		return ProgressionService.UpdateSetting(player, arg1, arg2)
	end
	return false, "Unknown simulator action"
end

-- ===== Snapshot for Client UI =====

function ProgressionService.GetSnapshot(player)
	local data = dataFor(player)
	if not data then return {} end
	ensureTables(data)
	local rt = runtime[player]
	local nowClock = os.clock()
	local nowTime = os.time()

	local xpMax = SimulatorData.GetXPForLevel(data.level)
	local spinRem = 0
	if data.lastFreeSpin > 0 then
		spinRem = math.max(0, SimulatorData.WheelCooldownSeconds - (nowTime - data.lastFreeSpin))
	end

	local chestTier = (rt and rt.chestTier) or 1
	local chestDef = SimulatorData.PlaytimeChests[chestTier] or SimulatorData.PlaytimeChests[1]
	local chestRem = rt and math.max(0, math.ceil((rt.chestReadyAt or 0) - nowClock)) or 0

	local odRem = rt and math.max(0, math.ceil((rt.overdriveUntil or 0) - nowClock)) or 0
	local odCd = rt and math.max(0, math.ceil((rt.overdriveCooldownUntil or 0) - nowClock)) or 0

	local neighbors = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local pd = dataFor(plr)
			table.insert(neighbors, {
				userId = plr.UserId,
				name = plr.DisplayName,
				level = (pd and pd.level) or 1,
			})
		end
	end

	local mutTotal = 0
	for _, zList in pairs(data.mutations or {}) do
		mutTotal += #zList
	end

	local telem = ProgressionService.GetFactoryTelemetry(player)

	return {
		gems = data.gems,
		level = data.level,
		xp = data.xp,
		xpMax = xpMax,
		freeSpinReady = (spinRem <= 0),
		spinCooldown = spinRem,
		spinTickets = tonumber(data.inventory.SpinTicket) or 0,
		chestTier = chestTier,
		chestTitle = chestDef.Title,
		chestRemaining = chestRem,
		chestReady = (chestRem <= 0),
		overdriveRemaining = odRem,
		overdriveCooldown = odCd,
		inventory = data.inventory,
		gemPerks = data.gemPerks,
		redeemedCodes = data.redeemedCodes,
		settings = data.settings,
		autoCollect = data.autoCollect ~= false,
		mutantCount = mutTotal,
		mutantSlots = 6 + ((data.guardDog and 1) or 0),
		eggsPerSec = telem.eggsPerSec,
		coinsPerSec = telem.coinsPerSec,
		storedWeight = telem.storedWeight,
		maxCapacity = telem.maxCapacity,
		neighbors = neighbors,
	}
end

-- ===== Player Lifecycle =====

function ProgressionService.InitPlayer(player)
	ProgressionService.UnloadPlayer(player)
	local data = dataFor(player)
	ensureTables(data)

	local rt = {
		chestTier = 1,
		chestReadyAt = os.clock() + SimulatorData.PlaytimeChests[1].WaitSec,
		overdriveUntil = 0,
		overdriveCooldownUntil = 0,
		lastGiftAt = 0,
	}
	runtime[player] = rt

	if data then
		player:SetAttribute("MusicMuted", data.settings.musicOn == false)
		player:SetAttribute("SFXMuted", data.settings.sfxOn == false)
		if data.autoCollect ~= false then
			pcall(function()
				require(ServerScriptService.Services.LorryService).SetAutoDepart(player, true)
			end)
		end
	end

	buildPlotCallouts(player, rt)
	ProgressionService.RefreshWorldCallouts(player)

	rt.charConn = player.CharacterAdded:Connect(function()
		task.wait(0.25)
		if runtime[player] == rt then
			refreshNametag(player)
		end
	end)
	if player.Character then
		task.defer(refreshNametag, player)
	end
end

function ProgressionService.UnloadPlayer(player)
	local rt = runtime[player]
	if rt then
		if rt.charConn then rt.charConn:Disconnect() end
		if rt.worldFolder and rt.worldFolder.Parent then rt.worldFolder:Destroy() end
	end
	runtime[player] = nil
end

return ProgressionService
