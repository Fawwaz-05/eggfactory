-- QuestService.lua
-- V8 FIX: Credits via EconomyService.AddMoney + supports AutoManager Research Lab auto-claim!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local QuestData = require(ReplicatedStorage.Modules.QuestData)
local AnimalData = require(ReplicatedStorage.Modules.AnimalData)

local QuestService = {}

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

local function today()
	return os.date("%Y-%m-%d")
end

local function ensureQuests(player)
	local data = dataFor(player)
	if not data then return nil end
	if type(data.quests) ~= "table" or data.quests.date ~= today() then
		data.quests = {
			date = today(),
			progress = { golden = 0, eggs = 0, trips = 0, upgrades = 0 },
			claimed = { golden = false, eggs = false, trips = false, upgrades = false },
		}
	end
	data.quests.progress = data.quests.progress or {}
	data.quests.claimed = data.quests.claimed or {}
	return data.quests
end

local function eggValueEach(player)
	local data = dataFor(player)
	if not data then return 10 end
	local highest = math.max(1, AnimalData.GetHighestOwnedLevel(data.owned, data.starred))
	return AnimalData.GetEggValue(highest, GameConfig.GetRebirthMultiplier(data.rebirthCount))
end

function QuestService.Track(player, action, delta)
	local data = dataFor(player)
	local quests = ensureQuests(player)
	if not quests then return end
	local stat = QuestData.Action[action]
	if not stat then return end
	quests.progress[stat] = (quests.progress[stat] or 0) + math.max(1, tonumber(delta) or 1)

	-- Idea #15: AutoManager Lab skill auto-claims finished quests!
	if data and data.labSkills and (tonumber(data.labSkills.AutoManager) or 0) >= 1 then
		local target = GameConfig.QuestTargets[stat] or 1
		if not quests.claimed[stat] and quests.progress[stat] >= target then
			QuestService.Claim(player, stat)
		end
	end
end

function QuestService.GetInfo(player)
	local data = dataFor(player)
	local quests = ensureQuests(player)
	if not data or not quests then return nil end
	local out = {}
	local baseVal = eggValueEach(player)
	for _, def in ipairs(QuestData.Defs) do
		local target = GameConfig.QuestTargets[def.Id] or 1
		local progress = math.min(quests.progress[def.Id] or 0, target)
		local rewardFn = GameConfig.QuestRewards[def.Id]
		table.insert(out, {
			id = def.Id,
			icon = def.Icon,
			title = def.Title,
			progress = progress,
			target = target,
			claimed = quests.claimed[def.Id] == true,
			reward = rewardFn and rewardFn(baseVal) or 1000,
			gems = def.Gems or 15,
		})
	end
	return { quests = out, date = quests.date }
end

function QuestService.Claim(player, questId)
	local data = dataFor(player)
	local quests = ensureQuests(player)
	if not data or not quests then return false, "No data" end
	local def = nil
	for _, d in ipairs(QuestData.Defs) do
		if d.Id == questId then def = d end
	end
	if not def then return false, "Invalid quest" end
	if quests.claimed[questId] then return false, "Already claimed" end
	local target = GameConfig.QuestTargets[questId] or 1
	if (quests.progress[questId] or 0) < target then
		return false, "Not complete"
	end
	local rewardFn = GameConfig.QuestRewards[questId]
	local reward = rewardFn and rewardFn(eggValueEach(player)) or 1000
	quests.claimed[questId] = true
	local EconomyService = require(ServerScriptService.Services.EconomyService)
	EconomyService.AddMoney(player, reward)
	pcall(function()
		local ProgressionService = require(ServerScriptService.Services.ProgressionService)
		ProgressionService.AddGems(player, def.Gems or 15, true)
		ProgressionService.AddXP(player, 55, false)
	end)
	return true, reward
end

return QuestService
