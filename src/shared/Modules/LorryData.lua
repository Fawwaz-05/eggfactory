-- LorryData.lua
-- V5: smooth level-based progression, up to 300 levels.
-- capacity = 20 * 1.05^(level-1): +5% per level, no more 2x-5x jumps.
-- Upgrade cost grows 12% per level.
-- Visual phases change with LEVEL, not every level:
--   1 (1-10)   open tray           | individual eggs
--   2 (11-25)  container 1 deck    | bulk counter
--   3 (26-50)  container 2 decks   | bulk
--   4 (51-100) road train          | bulk
--   5 (101-300) mega road train    | bulk

local LorryData = {}

LorryData.MaxLevel = 300
LorryData.BaseCapacity = 20
LorryData.CapacityGrowth = 1.05 -- smooth +5% per level
LorryData.BaseCost = 1000
LorryData.CostGrowth = 1.12     -- +12% per level

LorryData.TripTime = 8     -- seconds away (drive to market and fade)
LorryData.ReturnTime = 1.5 -- seconds "inside" the market before returning

LorryData.Phases = {
	{ Phase = 1, MinLevel = 1,   Name = "Open Tray",        Bulk = false },
	{ Phase = 2, MinLevel = 11,  Name = "Container 1 Deck", Bulk = true },
	{ Phase = 3, MinLevel = 26,  Name = "Container 2 Deck", Bulk = true },
	{ Phase = 4, MinLevel = 51,  Name = "Road Train",       Bulk = true },
	{ Phase = 5, MinLevel = 101, Name = "Mega Road Train",  Bulk = true },
}

function LorryData.GetCapacity(level)
	level = math.clamp(math.floor(level or 1), 1, LorryData.MaxLevel)
	return math.floor(LorryData.BaseCapacity * LorryData.CapacityGrowth ^ (level - 1) + 0.5)
end

-- Cost to upgrade FROM this level to the next (nil at max level).
function LorryData.GetUpgradeCost(level)
	level = math.floor(level or 1)
	if level < 1 or level >= LorryData.MaxLevel then return nil end
	return math.floor(LorryData.BaseCost * LorryData.CostGrowth ^ (level - 1) + 0.5)
end

function LorryData.GetPhase(level)
	level = math.clamp(math.floor(level or 1), 1, LorryData.MaxLevel)
	local phase = 1
	for _, p in ipairs(LorryData.Phases) do
		if level >= p.MinLevel then phase = p.Phase end
	end
	return phase
end

function LorryData.GetPhaseInfo(phase)
	for _, p in ipairs(LorryData.Phases) do
		if p.Phase == phase then return p end
	end
	return LorryData.Phases[1]
end

-- True when the lorry is a closed container: eggs are counted, not placed.
function LorryData.IsBulk(level)
	return LorryData.GetPhaseInfo(LorryData.GetPhase(level)).Bulk == true
end

-- Back-compatible accessors (older code used Get(tier).Capacity / GetNext).
function LorryData.Get(level)
	local l = math.clamp(math.floor(level or 1), 1, LorryData.MaxLevel)
	return { Tier = l, Capacity = LorryData.GetCapacity(l), Phase = LorryData.GetPhase(l) }
end

function LorryData.GetNext(level)
	local cost = LorryData.GetUpgradeCost(level)
	if not cost then return nil end
	local l = math.floor(level or 1) + 1
	return { Tier = l, Capacity = LorryData.GetCapacity(l), Cost = cost, Phase = LorryData.GetPhase(l) }
end

return LorryData