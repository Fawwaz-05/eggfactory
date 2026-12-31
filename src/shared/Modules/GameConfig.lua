-- GameConfig.lua
-- V8 MASTER: balanced rebirth curve (exponential by rebirthCount, never penalizing
-- animal upgrades), Golden Yolk token rewards, routing & speed tiers.

local GameConfig = {}

GameConfig.AutosaveInterval = 60
GameConfig.RebirthMultiplierPerCount = 0.75
GameConfig.LorryIdleDepartSeconds = 12
GameConfig.ConveyorSpeed = 8
GameConfig.MaxBeltQueue = 15
GameConfig.ConveyorQueueMax = GameConfig.MaxBeltQueue
GameConfig.EggWeightCap = 50

-- ===== Belt routing =====
GameConfig.BeltPriorities = { "Lorry", "Balanced", "Train", "Air" }
-- Weights out of 10 when multiple hubs are unlocked
GameConfig.BeltPriorityRatio = {
	Lorry = 7,
	Balanced = 5,
	Train = 3,
	Air = 2,
}

-- ===== Lorry speed upgrade =====
GameConfig.LorrySpeedMaxTier = 10
function GameConfig.GetLorrySpeedMult(tier)
	return 1 + math.clamp(tonumber(tier) or 0, 0, GameConfig.LorrySpeedMaxTier) * 0.1
end
function GameConfig.GetLorrySpeedCost(tier)
	tier = math.clamp(tonumber(tier) or 0, 0, GameConfig.LorrySpeedMaxTier)
	if tier >= GameConfig.LorrySpeedMaxTier then return nil end
	return math.floor(5000 * 2.5 ^ tier + 0.5)
end

-- ===== Egg production speed upgrade =====
GameConfig.EggSpeedMaxTier = 10
function GameConfig.GetEggLayMult(tier)
	return 1 - math.clamp(tonumber(tier) or 0, 0, GameConfig.EggSpeedMaxTier) * 0.05
end
function GameConfig.GetEggSpeedMult(tier)
	return 1 / GameConfig.GetEggLayMult(tier)
end
function GameConfig.GetEggSpeedCost(tier)
	tier = math.clamp(tonumber(tier) or 0, 0, GameConfig.EggSpeedMaxTier)
	if tier >= GameConfig.EggSpeedMaxTier then return nil end
	return math.floor(8000 * 2.5 ^ tier + 0.5)
end

-- ===== Train & Air Freight unlock =====
GameConfig.TrainUnlockLorryPhase = 5
GameConfig.TrainUnlockTotalEarned = 1e12
GameConfig.HeliUnlockTotalEarned = 5e14

-- ===== Daily rewards (7-Day Kid-Friendly Gift Calendar!) =====
GameConfig.DailyRewardBase = 1000
GameConfig.DailyGifts = {
	{ Day = 1, Title = "Starter Coins",  Badge = "COINS",   Color = Color3.fromRGB(255, 209, 102), CashMult = 1,  Yolks = 0, HatchEggs = 5,  BoostMult = 0, BoostSec = 0,   FreeMut = false, FeedBonus = false },
	{ Day = 2, Title = "2x Coin Party",  Badge = "2x BOOST",Color = Color3.fromRGB(72, 202, 228),  CashMult = 2,  Yolks = 0, HatchEggs = 0,  BoostMult = 2, BoostSec = 180, FreeMut = false, FeedBonus = false },
	{ Day = 3, Title = "Golden Yolk",    Badge = "+1 YOLK", Color = Color3.fromRGB(255, 183, 3),   CashMult = 3,  Yolks = 1, HatchEggs = 0,  BoostMult = 0, BoostSec = 0,   FreeMut = false, FeedBonus = false },
	{ Day = 4, Title = "Happy Barn Pack",Badge = "FEED+EGG",Color = Color3.fromRGB(106, 212, 122), CashMult = 5,  Yolks = 0, HatchEggs = 10, BoostMult = 0, BoostSec = 0,   FreeMut = false, FeedBonus = true  },
	{ Day = 5, Title = "3x Turbo Boost", Badge = "3x BOOST",Color = Color3.fromRGB(181, 131, 255), CashMult = 8,  Yolks = 0, HatchEggs = 0,  BoostMult = 3, BoostSec = 240, FreeMut = false, FeedBonus = false },
	{ Day = 6, Title = "Twin Yolks!",    Badge = "+2 YOLK", Color = Color3.fromRGB(255, 145, 77),  CashMult = 12, Yolks = 2, HatchEggs = 0,  BoostMult = 0, BoostSec = 0,   FreeMut = false, FeedBonus = false },
	{ Day = 7, Title = "MEGA JACKPOT!",  Badge = "MUTANT!", Color = Color3.fromRGB(255, 99, 165),  CashMult = 25, Yolks = 3, HatchEggs = 15, BoostMult = 3, BoostSec = 300, FreeMut = true,  FeedBonus = true  },
}
function GameConfig.GetDailyReward(dayIndex, rebirthCount, eggValueEach)
	local d = math.clamp(dayIndex, 1, 7)
	local gift = GameConfig.DailyGifts[d] or GameConfig.DailyGifts[1]
	local mult = 1 + (rebirthCount or 0)
	return math.floor(GameConfig.DailyRewardBase * gift.CashMult * mult + (eggValueEach or 0) * d * 8 + 0.5)
end

GameConfig.QuestTargets = {
	golden = 12,
	eggs = 150,
	trips = 3,
	upgrades = 2,
}
GameConfig.QuestRewards = {
	golden = function(eggValueEach) return math.floor((eggValueEach or 10) * 900 + 4500) end,
	eggs = function(eggValueEach) return math.floor((eggValueEach or 10) * 500 + 2500) end,
	trips = function(eggValueEach) return math.floor((eggValueEach or 10) * 1200 + 5000) end,
	upgrades = function(eggValueEach) return math.floor((eggValueEach or 10) * 800 + 4000) end,
}

-- V8 FIX: Rebirth requirement grows exponentially by rebirthCount ONLY (4.5x per rebirth),
-- so buying higher-tier animals never makes rebirth harder and late-game eggs can't spam infinite rebirths.
function GameConfig.GetRebirthRequirement(rebirthCount, _highestLevel)
	local r = math.max(0, tonumber(rebirthCount) or 0)
	return math.floor(1e9 * (4.5 ^ r) + 0.5)
end

function GameConfig.GetRebirthMultiplier(rebirthCount)
	return 1 + ((tonumber(rebirthCount) or 0) * GameConfig.RebirthMultiplierPerCount)
end

-- Idea #15: Golden Yolk Tokens awarded on Rebirth
function GameConfig.GetRebirthYolkReward(rebirthCount, totalEarned)
	local earnedBonus = math.max(0, math.floor(math.log10(math.max(1e9, tonumber(totalEarned) or 1e9)) - 8))
	return math.max(1, 1 + math.floor((tonumber(rebirthCount) or 0) * 0.5) + earnedBonus)
end

return GameConfig
