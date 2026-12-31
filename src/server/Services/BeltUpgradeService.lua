-- BeltUpgradeService.lua
-- V5: per-player conveyor upgrades. 10 tiers:
--   speed 8 -> 30 studs/s, queue 15 -> 100 eggs, weight cap 50 -> 300.
-- The physical belt is shared, but each player's eggs use their own
-- speed / queue / weight limits (their own belt tier).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local AnimalService = require(ServerScriptService.Services.AnimalService)

local BeltUpgradeService = {}

BeltUpgradeService.MaxTier = 10

BeltUpgradeService.Tiers = {}
do
	local n = BeltUpgradeService.MaxTier
	for t = 1, n do
		local f = (t - 1) / (n - 1) -- 0 -> 1 across the 10 tiers
		BeltUpgradeService.Tiers[t] = {
			Tier = t,
			Speed = math.floor(8 + (30 - 8) * f + 0.5),          -- 8 -> 30 studs/s
			QueueMax = math.floor(15 + (100 - 15) * f + 0.5),    -- 15 -> 100 eggs
			WeightCap = math.floor(50 + (300 - 50) * f + 0.5),   -- 50 -> 300 weight
			-- Cost to upgrade TO this tier (tier 1 is free / starting point).
			Cost = (t == 1) and 0 or math.floor(2500 * 2.2 ^ (t - 2) + 0.5),
		}
	end
end

function BeltUpgradeService.GetTierInfo(tier)
	return BeltUpgradeService.Tiers[math.clamp(math.floor(tier or 1), 1, BeltUpgradeService.MaxTier)]
end

-- Live limits for a player (falls back to tier 1 / GameConfig defaults).
function BeltUpgradeService.GetInfo(player)
	local data = AnimalService.playerData[player]
	local tier = data and data.beltTier or 1
	local info = BeltUpgradeService.GetTierInfo(tier)
	local nextInfo = BeltUpgradeService.Tiers[tier + 1]
	return {
		tier = tier,
		speed = info.Speed,
		queueMax = info.QueueMax,
		weightCap = info.WeightCap,
		cost = info.Cost,
		nextCost = nextInfo and nextInfo.Cost or nil,
		baseQueueMax = GameConfig.MaxBeltQueue or 15,
		baseWeightCap = GameConfig.EggWeightCap or 50,
	}
end

function BeltUpgradeService.Upgrade(player)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local tier = data.beltTier or 1
	local nextInfo = BeltUpgradeService.Tiers[tier + 1]
	if not nextInfo then return false, "Max belt tier" end
	if data.money < nextInfo.Cost then return false, "Not enough money" end
	data.money -= nextInfo.Cost
	data.beltTier = tier + 1
	return true
end

return BeltUpgradeService