-- DailyRewardService.lua
-- V9: 7-Day Kid-Friendly Gift Calendar with Coins, Golden Yolks, 2x/3x Coin Boosts,
-- Free Hatchery Eggs, Feed Refill, and a Day 7 MEGA JACKPOT Mutant Egg!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)

local DailyRewardService = {}

local DAY = 86400
local GRACE = DAY * 2

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

local function eggValueEach(player)
	local data = dataFor(player)
	if not data then return 10 end
	local highest = math.max(1, AnimalData.GetHighestOwnedLevel(data.owned, data.starred))
	return AnimalData.GetEggValue(highest, GameConfig.GetRebirthMultiplier(data.rebirthCount))
end

local function buildGiftSummary(gift, cash)
	local parts = { "$" .. FormatNumber.fmt(cash) }
	if gift.Yolks and gift.Yolks > 0 then
		table.insert(parts, gift.Yolks .. " Yolk")
	end
	if gift.HatchEggs and gift.HatchEggs > 0 then
		table.insert(parts, gift.HatchEggs .. " Eggs")
	end
	if gift.BoostMult and gift.BoostMult > 0 then
		table.insert(parts, gift.BoostMult .. "x " .. math.floor(gift.BoostSec / 60) .. "m")
	end
	if gift.FeedBonus then
		table.insert(parts, "Feed Fill")
	end
	if gift.FreeMut then
		table.insert(parts, "Free Mutant!")
	end
	return table.concat(parts, " + ")
end

function DailyRewardService.GetBoostMultiplier(player)
	local data = dataFor(player)
	if not data then return 1, 0 end
	local untilTs = tonumber(data.dailyBoostUntil) or 0
	local rem = untilTs - os.time()
	if rem > 0 then
		return math.max(1, tonumber(data.dailyBoostMult) or 1), math.floor(rem)
	end
	return 1, 0
end

function DailyRewardService.GetInfo(player)
	local data = dataFor(player)
	if not data then return nil end
	local last = data.lastDailyClaim or 0
	local dayIndex = math.clamp(data.dailyDay or 1, 1, 7)
	local now = os.time()
	local since = now - last
	local streakReset = last > 0 and since >= GRACE
	local day = streakReset and 1 or dayIndex
	local canClaim = last == 0 or since >= DAY
	local ev = eggValueEach(player)
	local boostMult, boostRem = DailyRewardService.GetBoostMultiplier(player)

	local days = {}
	for d = 1, 7 do
		local g = GameConfig.DailyGifts[d]
		local cash = GameConfig.GetDailyReward(d, data.rebirthCount, ev)
		table.insert(days, {
			day = d,
			title = g.Title,
			badge = g.Badge,
			cash = cash,
			yolks = g.Yolks or 0,
			hatchEggs = g.HatchEggs or 0,
			boostMult = g.BoostMult or 0,
			boostSec = g.BoostSec or 0,
			freeMut = g.FreeMut == true,
			feedBonus = g.FeedBonus == true,
			summary = buildGiftSummary(g, cash),
			claimed = (not streakReset) and (d < day or (d == day and not canClaim and last > 0)),
			isToday = (d == day),
			ready = (d == day and canClaim),
		})
	end

	return {
		dayIndex = day,
		canClaim = canClaim,
		nextClaimIn = canClaim and 0 or math.max(0, DAY - since),
		reward = GameConfig.GetDailyReward(day, data.rebirthCount, ev),
		streakCount = tonumber(data.dailyStreakTotal) or 0,
		boostMult = boostMult,
		boostRemaining = boostRem,
		days = days,
	}
end

function DailyRewardService.Claim(player)
	local data = dataFor(player)
	if not data then return false, "No data" end
	local info = DailyRewardService.GetInfo(player)
	if not info or not info.canClaim then
		return false, "Come back tomorrow!"
	end

	local day = info.dayIndex
	local gift = GameConfig.DailyGifts[day] or GameConfig.DailyGifts[1]
	local reward = info.reward

	data.lastDailyClaim = os.time()
	data.dailyDay = (day % 7) + 1
	data.dailyStreakTotal = (tonumber(data.dailyStreakTotal) or 0) + 1

	local EconomyService = require(ServerScriptService.Services.EconomyService)
	EconomyService.AddMoney(player, reward)

	if gift.Yolks and gift.Yolks > 0 then
		data.goldenYolks = math.floor(tonumber(data.goldenYolks) or 0) + gift.Yolks
	end
	if gift.HatchEggs and gift.HatchEggs > 0 then
		data.hatchProgress = (tonumber(data.hatchProgress) or 0) + gift.HatchEggs
	end
	if gift.BoostMult and gift.BoostMult > 0 and gift.BoostSec and gift.BoostSec > 0 then
		data.dailyBoostMult = math.max(1, gift.BoostMult)
		data.dailyBoostUntil = os.time() + gift.BoostSec
	end
	if gift.FeedBonus then
		pcall(function()
			require(ServerScriptService.Services.FactoryService).RefillFeed(player)
		end)
	end

	-- Day 7 MEGA JACKPOT: grant a free random mutation in the player's highest unlocked zone!
	local mutName = nil
	if gift.FreeMut then
		pcall(function()
			local AnimalService = require(ServerScriptService.Services.AnimalService)
			local zId = "Coop"
			for _, zid in ipairs(ZoneData.Order) do
				if data.zonesUnlocked and data.zonesUnlocked[zid] then zId = zid end
			end
			local zone = ZoneData.ById[zId]
			local chosenLvl = 1
			for _, e in ipairs(AnimalData.Levels) do
				if e.Type == zone.AnimalType then chosenLvl = e.Level break end
			end
			local mut = AnimalData.Mutations[math.random(2, #AnimalData.Mutations)] -- Guaranteed Golden+!
			data.mutations = data.mutations or {}
			data.mutations[zId] = data.mutations[zId] or {}
			table.insert(data.mutations[zId], { level = chosenLvl, mut = mut.Id })
			data.codex = data.codex or {}
			data.codex["L" .. chosenLvl] = true
			data.codex["M_" .. mut.Id] = true
			AnimalService.RebuildAllVisuals(player)
			mutName = mut.Name .. " " .. zone.AnimalType
		end)
	end

	local summary = buildGiftSummary(gift, reward)
	if mutName then
		summary ..= " (" .. mutName .. ")"
	end
	return true, { day = day, reward = reward, summary = summary, title = gift.Title }
end

return DailyRewardService
