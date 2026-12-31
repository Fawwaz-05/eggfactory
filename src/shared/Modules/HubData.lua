-- HubData.lua
-- V8 FIX: deterministic exponential Hub upgrade cost curve (fixes flat $10K exploit).

local HubData = {}

HubData.MaxTier = 10
HubData.MaxLorries = 5

function HubData.GetLorryCount(tier)
	return math.clamp(math.floor(tonumber(tier) or 1), 1, HubData.MaxLorries)
end

function HubData.GetSpeedMult(tier)
	return 1 + 0.1 * (math.clamp(math.floor(tonumber(tier) or 1), 1, HubData.MaxTier) - 1)
end

function HubData.GetCapacityMult(tier)
	return 1 + 0.15 * (math.clamp(math.floor(tonumber(tier) or 1), 1, HubData.MaxTier) - 1)
end

function HubData.GetUpgradeCost(tier, _lastPayout)
	tier = math.clamp(math.floor(tonumber(tier) or 1), 1, HubData.MaxTier)
	if tier >= HubData.MaxTier then return nil end
	return math.floor(15000 * (3.8 ^ (tier - 1)) + 0.5)
end

return HubData
