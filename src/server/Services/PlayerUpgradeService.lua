-- PlayerUpgradeService.lua
-- V8 FIX: Stores & disconnects per-player CharacterAdded connection on leave (fixes SE-4 memory leak).

local ServerScriptService = game:GetService("ServerScriptService")
local AnimalService = require(ServerScriptService.Services.AnimalService)

local PlayerUpgradeService = {}

PlayerUpgradeService.MaxTier = 10
PlayerUpgradeService.MinSpeed = 16
PlayerUpgradeService.MaxSpeed = 42

local charConns = {}

PlayerUpgradeService.Tiers = {}
do
	local n = PlayerUpgradeService.MaxTier
	for t = 1, n do
		local f = (t - 1) / (n - 1)
		PlayerUpgradeService.Tiers[t] = {
			Tier = t,
			Speed = math.floor(16 + (42 - 16) * f + 0.5),
			Cost = (t == 1) and 0 or math.floor(500 * 2.5 ^ (t - 2) + 0.5),
		}
	end
end

function PlayerUpgradeService.GetTierInfo(tier)
	return PlayerUpgradeService.Tiers[math.clamp(math.floor(tier or 1), 1, PlayerUpgradeService.MaxTier)]
end

function PlayerUpgradeService.GetInfo(player)
	local data = AnimalService.playerData[player]
	local tier = data and data.walkTier or 1
	local info = PlayerUpgradeService.GetTierInfo(tier)
	local nextInfo = PlayerUpgradeService.Tiers[tier + 1]
	return {
		tier = tier,
		speed = info.Speed,
		nextCost = nextInfo and nextInfo.Cost or nil,
	}
end

local function applySpeed(player)
	local info = PlayerUpgradeService.GetInfo(player)
	local char = player and player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = math.clamp(info.speed, PlayerUpgradeService.MinSpeed, PlayerUpgradeService.MaxSpeed)
	end
end

function PlayerUpgradeService.Upgrade(player)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local tier = data.walkTier or 1
	local nextInfo = PlayerUpgradeService.Tiers[tier + 1]
	if not nextInfo then return false, "Max speed tier" end
	if data.money < nextInfo.Cost then return false, "Not enough money" end
	data.money -= nextInfo.Cost
	data.walkTier = tier + 1
	applySpeed(player)
	return true
end

function PlayerUpgradeService.ApplySpeed(player)
	applySpeed(player)
end

function PlayerUpgradeService.InitPlayer(player)
	PlayerUpgradeService.UnloadPlayer(player)
	applySpeed(player)
	charConns[player] = player.CharacterAdded:Connect(function()
		task.wait(0.1)
		if charConns[player] then applySpeed(player) end
	end)
end

function PlayerUpgradeService.UnloadPlayer(player)
	if charConns[player] then
		charConns[player]:Disconnect()
		charConns[player] = nil
	end
end

return PlayerUpgradeService
