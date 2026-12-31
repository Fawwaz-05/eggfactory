-- TrainData.lua
-- V8 FIX: Double track sits cleanly south of the road at local Z = 78 & Z = 86,
-- both fully enclosed inside the covered TrainHub station (Z = 72..94),
-- with a diagonal crossover switch track in the east rail yard.

local TrainData = {}

TrainData.BaseCarWeight = 500
TrainData.CarSteps = { 2, 4, 6, 8, 10 }
TrainData.TripTime = 10
TrainData.ReturnTime = 1.5
TrainData.IdleDepartSeconds = 12

-- Local plot coordinates (add PlotService.GetPlotOffset(player).Z for world Z).
TrainData.Track = {
	A = { Z = 78, Dir = -1 },  -- FORWARD: farm -> market (heads west)
	B = { Z = 86, Dir = 1 },   -- BACKWARD: market -> farm (heads east)
	EastX = 560,               -- east rail yard end (holds full 10-car train + crossover)
	WestX = -95,               -- market terminal end
	HubDoorX = 380,            -- overhead conveyor bridge unloads here
}

function TrainData.GetCarsOwned(stepIndex)
	stepIndex = math.clamp(math.floor(tonumber(stepIndex) or 1), 1, #TrainData.CarSteps)
	return TrainData.CarSteps[stepIndex]
end

function TrainData.GetCapacity(cars)
	return (cars or 2) * TrainData.BaseCarWeight
end

function TrainData.GetCarUpgradeCost(currentCars)
	local idx = nil
	for i, c in ipairs(TrainData.CarSteps) do
		if c == currentCars then idx = i end
	end
	if idx == nil or idx >= #TrainData.CarSteps then return nil end
	return math.floor(50000 * 5 ^ (idx - 1) + 0.5)
end

return TrainData
