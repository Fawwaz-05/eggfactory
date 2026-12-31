-- QuestData.lua
-- V6 MASTER Part J: 3 daily quests + 7-day daily reward cycle.

local QuestData = {}

QuestData.Defs = {
	{ Id = "golden",   Icon = "🌟", Title = "Collect 12 Special/Gold Eggs", Stat = "golden",   Gems = 25 },
	{ Id = "eggs",     Icon = "🥚", Title = "Produce 150 Farm Eggs",        Stat = "eggs",     Gems = 15 },
	{ Id = "trips",    Icon = "🚛", Title = "Deliver 3 Truck Loads",        Stat = "trips",    Gems = 20 },
	{ Id = "upgrades", Icon = "⬆",  Title = "Buy 2 Factory Upgrades",       Stat = "upgrades", Gems = 20 },
}

-- Which quest stat each action increments.
QuestData.Action = {
	goldenEgg = "golden",
	eggLaid = "eggs",
	sellTrip = "trips",
	upgrade = "upgrades",
}

return QuestData
