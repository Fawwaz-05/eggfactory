-- ZoneData.lua
-- Exact V3 coordinate system: every zone part, pen, conveyor, slot grid, and lorry dock
-- is positioned relative to zone.Origin.
-- V6 MASTER: +3 zones east of DragonLair (TurtleCove, EagleNest, PythonPit).

local ZoneData = {}

ZoneData.Zones = {
	{
		Id = "Coop", Name = "Chicken Coop", AnimalType = "Chicken",
		UnlockCost = 0, BaseSlots = 20, SlotExpansionCost = 1000, SlotExpansionStep = 5,
		GroundEggCap = 50, Theme = "Barn",
		Origin = Vector3.new(0, 0, 0),
		Size = Vector3.new(40, 12, 40),
		PenSize = Vector3.new(24, 4, 24),
		ConveyorStart = Vector3.new(16, 0, -8),
		ConveyorEnd = Vector3.new(16, 0, 12),
		LorryDock = Vector3.new(22, 0, 12),
		AnimalSlotGrid = Vector2.new(5, 4),
	},
	{
		Id = "DuckPond", Name = "Duck Pond", AnimalType = "Duck",
		UnlockCost = 100000000, BaseSlots = 15, SlotExpansionCost = 500000000, SlotExpansionStep = 5,
		GroundEggCap = 50, Theme = "Pond",
		Origin = Vector3.new(100, 0, 0),
		Size = Vector3.new(50, 12, 50),
		PenSize = Vector3.new(30, 4, 30),
		ConveyorStart = Vector3.new(20, 0, -10),
		ConveyorEnd = Vector3.new(20, 0, 15),
		LorryDock = Vector3.new(28, 0, 15),
		AnimalSlotGrid = Vector2.new(5, 3),
	},
	{
		Id = "CrocPit", Name = "Croc Pit", AnimalType = "Crocodile",
		UnlockCost = 6000000000, BaseSlots = 10, SlotExpansionCost = 30000000000, SlotExpansionStep = 3,
		GroundEggCap = 50, Theme = "Swamp",
		Origin = Vector3.new(220, 0, 0),
		Size = Vector3.new(60, 14, 60),
		PenSize = Vector3.new(36, 4, 36),
		ConveyorStart = Vector3.new(24, 0, -12),
		ConveyorEnd = Vector3.new(24, 0, 18),
		LorryDock = Vector3.new(32, 0, 18),
		AnimalSlotGrid = Vector2.new(5, 2),
	},
	{
		Id = "DinoPen", Name = "Dino Pen", AnimalType = "Dinosaur",
		UnlockCost = 100000000000, BaseSlots = 10, SlotExpansionCost = 500000000000, SlotExpansionStep = 3,
		GroundEggCap = 50, Theme = "Jungle",
		Origin = Vector3.new(360, 0, 0),
		Size = Vector3.new(70, 18, 70),
		PenSize = Vector3.new(44, 6, 44),
		ConveyorStart = Vector3.new(28, 0, -14),
		ConveyorEnd = Vector3.new(28, 0, 22),
		LorryDock = Vector3.new(38, 0, 22),
		AnimalSlotGrid = Vector2.new(5, 2),
	},
	{
		Id = "DragonLair", Name = "Dragon Lair", AnimalType = "Dragon",
		UnlockCost = 25000000000000, BaseSlots = 6, SlotExpansionCost = 100000000000000, SlotExpansionStep = 2,
		GroundEggCap = 30, Theme = "VolcanicCave",
		Origin = Vector3.new(520, 0, 0),
		Size = Vector3.new(90, 22, 90),
		PenSize = Vector3.new(56, 8, 56),
		ConveyorStart = Vector3.new(34, 0, -18),
		ConveyorEnd = Vector3.new(34, 0, 28),
		LorryDock = Vector3.new(46, 0, 28),
		AnimalSlotGrid = Vector2.new(3, 2),
	},
	{
		Id = "TurtleCove", Name = "Turtle Cove", AnimalType = "Turtle",
		UnlockCost = 500000000000000, BaseSlots = 8, SlotExpansionCost = 2500000000000000, SlotExpansionStep = 2,
		GroundEggCap = 40, Theme = "Beach",
		Origin = Vector3.new(660, 0, 0),
		Size = Vector3.new(64, 14, 64),
		PenSize = Vector3.new(42, 4, 42),
		ConveyorStart = Vector3.new(24, 0, -16),
		ConveyorEnd = Vector3.new(24, 0, 20),
		LorryDock = Vector3.new(32, 0, 20),
		AnimalSlotGrid = Vector2.new(4, 2),
	},
	{
		Id = "EagleNest", Name = "Eagle Nest", AnimalType = "Eagle",
		UnlockCost = 10000000000000000, BaseSlots = 6, SlotExpansionCost = 40000000000000000, SlotExpansionStep = 2,
		GroundEggCap = 30, Theme = "Cliff",
		Origin = Vector3.new(780, 0, 0),
		Size = Vector3.new(74, 16, 74),
		PenSize = Vector3.new(50, 6, 50),
		ConveyorStart = Vector3.new(28, 0, -18),
		ConveyorEnd = Vector3.new(28, 0, 24),
		LorryDock = Vector3.new(38, 0, 24),
		AnimalSlotGrid = Vector2.new(4, 2),
	},
	{
		Id = "PythonPit", Name = "Python Pit", AnimalType = "Python",
		UnlockCost = 180000000000000000, BaseSlots = 5, SlotExpansionCost = 900000000000000000, SlotExpansionStep = 2,
		GroundEggCap = 25, Theme = "DeepJungle",
		Origin = Vector3.new(910, 0, 0),
		Size = Vector3.new(84, 20, 84),
		PenSize = Vector3.new(60, 8, 60),
		ConveyorStart = Vector3.new(34, 0, -22),
		ConveyorEnd = Vector3.new(34, 0, 28),
		LorryDock = Vector3.new(46, 0, 28),
		AnimalSlotGrid = Vector2.new(3, 2),
	},
}

ZoneData.Order = { "Coop", "DuckPond", "CrocPit", "DinoPen", "DragonLair", "TurtleCove", "EagleNest", "PythonPit" }

ZoneData.ById = {}
ZoneData.Layout = {}
for _, z in ipairs(ZoneData.Zones) do
	ZoneData.ById[z.Id] = z
	ZoneData.Layout[z.Id] = {
		Center = z.Origin,
		Size = z.PenSize,
	}
end

-- Shared road coordinates (clear of all zone footprints up to Z=45)
ZoneData.Dock = {
	CrossRoadZ = 58,
	RoadEndX = -110,
}

return ZoneData
