-- PlotData.lua
-- Idea #17: Multi-Plot Neighborhood (4 separate player farm plots connected by Town Boulevard).
-- Every plot preserves the exact local X/Z coordinates of the farm and shifts Z by PlotZ.

local PlotData = {}

PlotData.MaxPlots = 4
PlotData.PlotSpacingZ = 280

PlotData.Plots = {
	{ Index = 1, ZOffset = 0,    Name = "Sunny Meadow Plot #1", Color = Color3.fromRGB(76, 175, 80) },
	{ Index = 2, ZOffset = 280,  Name = "Riverbend Plot #2",    Color = Color3.fromRGB(52, 152, 219) },
	{ Index = 3, ZOffset = -280, Name = "Golden Hill Plot #3",  Color = Color3.fromRGB(243, 156, 18) },
	{ Index = 4, ZOffset = 560,  Name = "Emerald Ridge Plot #4", Color = Color3.fromRGB(155, 89, 182) },
}

-- Local spawn pad inside each plot (clear of pens Z=-20..20, trunk Z=45, road Z=58, tracks Z=78..86)
PlotData.LocalSpawn = Vector3.new(-28, 3.2, 34)
PlotData.LocalATVPad = Vector3.new(-28, 1.2, 46)

-- Shared Town Boulevard running North-South at X = -132 connecting all 4 plot roads
PlotData.TownBoulevardX = -132
PlotData.TownPlazaCenter = Vector3.new(-205, 0, 140)

return PlotData