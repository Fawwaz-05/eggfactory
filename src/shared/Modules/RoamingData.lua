-- RoamingData.lua
-- V6 MASTER Part G: light decorative animals that wander the farm.
-- Pure visual: no gameplay interaction, no collision.

local RoamingData = {}

RoamingData.Spawns = {
	{ Type = "Chicken", Anchor = Vector3.new(30, 0, 20),   Radius = 30, Count = 3 },
	{ Type = "Duck",    Anchor = Vector3.new(130, 0, 20),  Radius = 30, Count = 2 },
	{ Type = "Rabbit",  Anchor = Vector3.new(210, 0, -40), Radius = 30, Count = 3 },
	{ Type = "Sheep",   Anchor = Vector3.new(70, 0, 115),  Radius = 30, Count = 2 },
	{ Type = "Cow",     Anchor = Vector3.new(310, 0, 100), Radius = 30, Count = 3 },
}

RoamingData.WaypointInterval = { 5, 10 } -- min/max seconds between waypoints
RoamingData.HideDistance = 80
RoamingData.WalkSpeed = { 3, 6 }

return RoamingData
