-- EggService.lua
-- V8 MASTER: Per-player egg caps & multi-plot spawning (fixes 30-player global cap bug),
-- plus egg quality attributes (Star/Mutation/Feed/Moonlit bonusMult + Fragility crack roll #9).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)
local FactoryData = require(ReplicatedStorage.Modules.FactoryData)

local EggService = {}

local currentEggs = {}  -- [player] = { [zoneId] = count }
local eggParts = {}     -- [eggPart] = { zoneId, level, owner, bonusMult, isCracked, isMoonlit }
local laneCursor = {}   -- [player] = { [zoneId] = idx }

local onEggReady = nil
function EggService.SetSpawnCallback(fn) onEggReady = fn end

local typeZoneId = {}
for _, zone in ipairs(ZoneData.Zones) do
	typeZoneId[zone.AnimalType] = zone.Id
end

local function getEggsFolder()
	local f = Workspace:FindFirstChild("Eggs")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Eggs"
		f.Parent = Workspace
	end
	return f
end

function EggService.CreateEgg(player, level, zoneId, bonusMult, isMoonlit, isCracked)
	local info = AnimalData.Get(level)
	if not info then return nil end
	local s = math.clamp(0.8 + level * 0.05, 0.8, 2.0)

	local egg = Instance.new("Part")
	egg.Name = "Egg_L" .. level
	egg.Shape = Enum.PartType.Ball
	egg.Size = Vector3.new(s, s, s)
	if isMoonlit then
		egg.Color = Color3.fromRGB(195, 165, 255)
		egg.Material = Enum.Material.Neon
	elseif isCracked then
		egg.Color = info.EggColor:Lerp(Color3.fromRGB(120, 85, 50), 0.45)
		egg.Material = Enum.Material.Slate
	else
		egg.Color = info.EggColor
		egg.Material = Enum.Material.SmoothPlastic
	end
	egg.Anchored = true
	egg.CanCollide = false
	egg.CanTouch = false
	egg.CanQuery = false
	egg.Massless = true
	pcall(function() egg.CollisionGroup = "EggGroup" end)
	egg:SetAttribute("EggLevel", level)
	egg:SetAttribute("EggWeight", AnimalData.GetEggWeight(level))
	egg:SetAttribute("ZoneId", zoneId)
	egg:SetAttribute("OwnerUserId", player.UserId)
	egg:SetAttribute("BonusMult", bonusMult or 1)
	egg:SetAttribute("IsMoonlit", isMoonlit == true)
	egg:SetAttribute("IsCracked", isCracked == true)
	egg.Parent = getEggsFolder()
	return egg
end

function EggService.TrySpawnEgg(player, level, extraMult)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	local ConveyorService = require(ServerScriptService.Services.ConveyorService)
	local PlotService = require(ServerScriptService.Services.PlotService)

	local data = AnimalService.playerData[player]
	if not data then return nil end
	local info = AnimalData.Get(level)
	if not info then return nil end
	local zoneId = typeZoneId[info.Type]
	if not zoneId then return nil end
	local zone = ZoneData.ById[zoneId]

	currentEggs[player] = currentEggs[player] or {}
	local pCounts = currentEggs[player]
	pCounts[zoneId] = pCounts[zoneId] or 0
	if pCounts[zoneId] >= zone.GroundEggCap then
		return nil
	end
	if ConveyorService.IsBeltFull(zoneId, player) then
		return nil
	end

	-- Idea #12: Moonlit Egg proc during Starry Night
	local isMoonlit = false
	local okW, WorldEventService = pcall(function()
		return require(ServerScriptService.Services.WorldEventService)
	end)
	if okW and WorldEventService and WorldEventService.RollMoonlitEgg(player) then
		isMoonlit = true
	end

	-- Idea #9: Fragility crack roll vs Cushion upgrade
	local crackChance = FactoryData.GetCrackChance(data.beltTier or 1, data.cushionTier or 0)
	local isCracked = (not isMoonlit) and (crackChance > 0) and (math.random() < crackChance)

	local bonusMult = tonumber(extraMult) or 1
	if isMoonlit then
		bonusMult *= 5
	elseif isCracked then
		bonusMult *= 0.6
	else
		bonusMult *= FactoryData.GetCushionIntactMult(data.cushionTier or 0)
	end

	local egg = EggService.CreateEgg(player, level, zoneId, bonusMult, isMoonlit, isCracked)
	if not egg then return nil end

	local plotOffset = PlotService.GetPlotOffset(player)
	local beltStart = zone.Origin + zone.ConveyorStart + plotOffset
	local beltEnd = zone.Origin + zone.ConveyorEnd + plotOffset
	local convFolder = PlotService.GetConveyorsFolder(player)
	local belt = convFolder and convFolder:FindFirstChild(zoneId) and convFolder[zoneId]:FindFirstChild("Belt")
	local beltTopY = belt and (belt.Position.Y + belt.Size.Y / 2) or (beltStart.Y + 0.5)

	local lanes = ConveyorService.GetLaneOffsets(zoneId, player)
	laneCursor[player] = laneCursor[player] or {}
	local laneIndex = ((laneCursor[player][zoneId] or 0) % #lanes) + 1
	laneCursor[player][zoneId] = laneIndex
	local lane = lanes[laneIndex]
	egg:SetAttribute("BeltLane", lane)

	local yPos = beltTopY + egg.Size.Y / 2 + 0.05
	local startCF = CFrame.new(beltStart.X + lane, yPos, beltStart.Z)
	local endCF = CFrame.new(beltEnd.X + lane, yPos, beltEnd.Z)
	egg.CFrame = startCF

	pCounts[zoneId] += 1
	eggParts[egg] = {
		zoneId = zoneId,
		level = level,
		owner = player,
		bonusMult = bonusMult,
		isCracked = isCracked,
		isMoonlit = isMoonlit,
	}

	if onEggReady then
		onEggReady(egg, startCF, endCF, zoneId, player)
	end

	return egg
end

function EggService.ReleaseFromGround(egg)
	if not egg or not eggParts[egg] then return end
	local meta = eggParts[egg]
	if meta.owner and currentEggs[meta.owner] then
		currentEggs[meta.owner][meta.zoneId] = math.max(0, (currentEggs[meta.owner][meta.zoneId] or 1) - 1)
	end
	eggParts[egg] = nil
end

function EggService.RemoveEggFromTracking(egg)
	EggService.ReleaseFromGround(egg)
end

function EggService.RemoveEgg(egg)
	if not egg then return end
	local ok, ConveyorService = pcall(function()
		return require(ServerScriptService.Services.ConveyorService)
	end)
	if ok and ConveyorService then
		ConveyorService.CancelEgg(egg)
	end
	EggService.ReleaseFromGround(egg)
	if egg.Parent then egg:Destroy() end
end

function EggService.GetEggInfo(egg)
	return eggParts[egg]
end

function EggService.GetZoneEggCount(zoneId, player)
	if player then
		return (currentEggs[player] and currentEggs[player][zoneId]) or 0
	end
	local sum = 0
	for _, zt in pairs(currentEggs) do
		sum += (zt[zoneId] or 0)
	end
	return sum
end

function EggService.UnloadPlayer(player)
	for egg, meta in pairs(eggParts) do
		if meta.owner == player then
			EggService.RemoveEgg(egg)
		end
	end
	currentEggs[player] = nil
	laneCursor[player] = nil
end

return EggService