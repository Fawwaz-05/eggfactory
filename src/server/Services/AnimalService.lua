-- AnimalService.lua
-- V8 MASTER: Multi-Plot + Star Evolution (#8) + Hatchery Mutations (#7) + Feed (#6) + Weather (#12) + Codex (#16)!
-- Fixes:
--  1. Per-plot pen coordinates & floor heights via PlotService.
--  2. ExpandZoneSlots immediately rebuilds CageManager visuals & billboard!
--  3. Star Merge (5 identical animals -> 1 higher-star animal freeing 4 slots + +20% output).
--  4. Hatchery Incubator diversion (0/10/25%) & Instant Hatch rolling Shiny/Golden/Crystal/Giant mutants!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local FactoryData = require(ReplicatedStorage.Modules.FactoryData)
local AnimalBuilder = require(ServerScriptService.Services.AnimalBuilder)
local CageManager = require(ServerScriptService.Services.CageManager)
local PlotService = require(ServerScriptService.Services.PlotService)

local AnimalService = {}
AnimalService.playerData = {}

local layThreads = {}    -- [player] = { [level] = thread }
local animalVisuals = {} -- [player] = Folder in plot.Dynamic
local roamAgents = {}    -- [player] = { agent, ... }
local onEggLaid = nil
function AnimalService.SetEggCallback(fn) onEggLaid = fn end

local typeZoneId = {}
local levelsByType = {}
for _, zone in ipairs(ZoneData.Zones) do
	typeZoneId[zone.AnimalType] = zone.Id
end
for _, entry in ipairs(AnimalData.Levels) do
	levelsByType[entry.Type] = levelsByType[entry.Type] or {}
	table.insert(levelsByType[entry.Type], entry.Level)
end

-- Total physical slots occupied in a zone (base 0-star + ★1..★3 animals; each animal takes 1 slot!)
local function countInZone(data, zoneId)
	local zone = ZoneData.ById[zoneId]
	if not zone or not data then return 0 end
	local total = 0
	for _, lvl in ipairs(levelsByType[zone.AnimalType] or {}) do
		total += (data.owned[lvl] or 0)
		local st = data.starred and data.starred[lvl]
		if type(st) == "table" then
			for s = 1, AnimalData.MaxStar do
				total += (tonumber(st[s]) or tonumber(st[tostring(s)]) or 0)
			end
		end
	end
	return total
end

local function getStarCount(data, level, star)
	if star <= 0 then
		return (data.owned and data.owned[level]) or 0
	end
	local st = data.starred and (data.starred[level] or data.starred[tostring(level)])
	if type(st) ~= "table" then return 0 end
	return tonumber(st[star]) or tonumber(st[tostring(star)]) or 0
end

local function setStarCount(data, level, star, val)
	val = math.max(0, math.floor(val))
	if star <= 0 then
		data.owned[level] = val > 0 and val or nil
		return
	end
	data.starred = data.starred or {}
	data.starred[level] = data.starred[level] or {}
	data.starred[level][tostring(star)] = nil
	data.starred[level][star] = val > 0 and val or nil
end

local function levelHasAnyAnimals(data, level)
	if (data.owned[level] or 0) > 0 then return true end
	for s = 1, AnimalData.MaxStar do
		if getStarCount(data, level, s) > 0 then return true end
	end
	local info = AnimalData.Get(level)
	local zId = info and typeZoneId[info.Type]
	for _, m in ipairs((data.mutations and zId and data.mutations[zId]) or {}) do
		if m.level == level then return true end
	end
	return false
end

local function markCodex(player, key)
	local ok, FactoryService = pcall(function()
		return require(ServerScriptService.Services.FactoryService)
	end)
	if ok and FactoryService then
		FactoryService.MarkCodex(player, key)
	end
end

-- ===== Cage bounds per player plot =====

local function getFloorTop(zoneId, player)
	local farm = PlotService.GetFarmFolder(player)
	local pen = farm and farm:FindFirstChild(zoneId)
	local floor = pen and pen:FindFirstChild("Floor")
	if floor then return floor.Position.Y + floor.Size.Y / 2 end
	return 0.15
end

local function getWorldRoamBounds(zoneId, sizeScale, player)
	local zone = ZoneData.ById[zoneId]
	local floorTop = getFloorTop(zoneId, player)
	local margin = math.min(6.5, 1.2 + 1.2 * (sizeScale or 1))
	local data = player and AnimalService.playerData[player]
	local xMin, xMax, zMin, zMax = CageManager.GetCageExtents(zoneId, data and data.zoneSlots[zoneId], player)
	if not xMin then
		local zOff = PlotService.GetPlotZ(player)
		xMin, xMax = zone.Origin.X - zone.PenSize.X / 2, zone.Origin.X + zone.PenSize.X / 2
		zMin, zMax = zone.Origin.Z - zone.PenSize.Z / 2 + zOff, zone.Origin.Z + zone.PenSize.Z / 2 + zOff
	end
	local cx, cz = (xMin + xMax) / 2, (zMin + zMax) / 2
	local rxMin = math.min(cx - 1, xMin + margin)
	local rxMax = math.max(cx + 1, xMax - margin)
	local rzMin = math.min(cz - 1, zMin + margin)
	local rzMax = math.max(cz + 1, zMax - margin)
	return rxMin, rxMax, rzMin, rzMax, floorTop
end

local function clampToCage(zoneId, sizeScale, pos, player)
	local minX, maxX, minZ, maxZ, floorTop = getWorldRoamBounds(zoneId, sizeScale, player)
	return Vector3.new(
		math.clamp(pos.X, minX, maxX),
		floorTop,
		math.clamp(pos.Z, minZ, maxZ)
	)
end

local function randomCagePoint(zoneId, sizeScale, player)
	local minX, maxX, minZ, maxZ, floorTop = getWorldRoamBounds(zoneId, sizeScale, player)
	return Vector3.new(
		minX + math.random() * math.max(1, maxX - minX),
		floorTop,
		minZ + math.random() * math.max(1, maxZ - minZ)
	)
end

local OPPOSITE_CONVEYOR_YAW = math.pi

local function extractJoints(model)
	local joints = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Motor6D") then
			joints[desc.Name] = { joint = desc, baseC0 = desc.C0 }
		elseif desc:IsA("Sound") and desc.Name == "CluckSound" then
			joints.sound = desc
		end
	end
	return joints
end

local function setJointOffset(joints, name, offsetCF)
	local entry = joints[name]
	if entry and entry.joint and entry.joint.Parent then
		entry.joint.C0 = entry.baseC0 * offsetCF
	end
end

local function triggerLayForLevel(player, level)
	local list = roamAgents[player]
	if not list then return end
	local now = os.clock()
	local soundsPlayed = 0
	for _, agent in ipairs(list) do
		if agent.level == level and agent.model and agent.model.Parent then
			agent.state = "lay"
			agent.layUntil = now + 0.72
			agent.nextActionAt = agent.layUntil + 0.4 + math.random() * 1.4
			agent.targetYaw = OPPOSITE_CONVEYOR_YAW
			if agent.joints.sound and soundsPlayed < 2 then
				soundsPlayed += 1
				agent.joints.sound.PlaybackSpeed = 0.92 + math.random() * 0.22
				agent.joints.sound:Play()
			end
		end
	end
end

-- Shared Heartbeat animator
RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.05)
	local now = os.clock()
	for player, list in pairs(roamAgents) do
		if not AnimalService.playerData[player] then continue end
		for _, agent in ipairs(list) do
			local model = agent.model
			local root = model and model.PrimaryPart
			if not model or not model.Parent or not root then continue end

			if now >= (agent.nextHideCheck or 0) then
				agent.nextHideCheck = now + 0.3
				local pivotPos = model:GetPivot().Position
				local nearest = math.huge
				for _, plr in ipairs(Players:GetPlayers()) do
					local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
					if hrp then
						local dist = (hrp.Position - pivotPos).Magnitude
						if dist < nearest then nearest = dist end
					end
				end
				local shouldHide = nearest > 110
				if shouldHide ~= agent.hidden then
					agent.hidden = shouldHide
					if not agent.parts then
						agent.parts = {}
						for _, inst in ipairs(model:GetDescendants()) do
							if inst:IsA("BasePart") and inst ~= root then
								table.insert(agent.parts, { part = inst, orig = inst.Transparency })
							end
						end
					end
					for _, pe in ipairs(agent.parts) do
						pe.part.Transparency = shouldHide and 1 or pe.orig
					end
				end
			end
			if agent.hidden then continue end

			local s = agent.sizeScale or 1
			local j = agent.joints

			if agent.state == "lay" then
				if now >= agent.layUntil then
					agent.state = "idle"
					setJointOffset(j, "BodyJoint", CFrame.new())
					setJointOffset(j, "HeadJoint", CFrame.new())
					setJointOffset(j, "WingLJoint", CFrame.new())
					setJointOffset(j, "WingRJoint", CFrame.new())
					setJointOffset(j, "LegLJoint", CFrame.new())
					setJointOffset(j, "LegRJoint", CFrame.new())
				else
					local p = 1 - (agent.layUntil - now) / 0.72
					local squatY = (p < 0.55) and (-0.22 * math.min(2, s) * math.sin(p / 0.55 * math.pi)) or (0.30 * math.min(2, s) * math.sin((p - 0.55) / 0.45 * math.pi))
					local flap = math.sin(p * math.pi * 6) * math.rad(35)
					local headUp = math.rad(16) * math.sin(p * math.pi)
					agent.yaw += (agent.targetYaw - agent.yaw) * math.min(1, dt * 10)
					root.CFrame = CFrame.new(agent.pos.X, agent.pos.Y + 0.1, agent.pos.Z) * CFrame.Angles(0, agent.yaw, 0)
					setJointOffset(j, "BodyJoint", CFrame.new(0, squatY, 0))
					setJointOffset(j, "HeadJoint", CFrame.Angles(headUp, 0, 0))
					setJointOffset(j, "WingLJoint", CFrame.Angles(0, 0, flap))
					setJointOffset(j, "WingRJoint", CFrame.Angles(0, 0, -flap))
				end
			elseif agent.state == "walk" then
				local toTarget = Vector3.new(agent.targetPos.X - agent.pos.X, 0, agent.targetPos.Z - agent.pos.Z)
				local dist = toTarget.Magnitude
				if dist < 0.35 then
					agent.state = "idle"
					agent.nextActionAt = now + 0.8 + math.random() * 1.8
					agent.targetYaw = OPPOSITE_CONVEYOR_YAW + (math.random() - 0.5) * 0.6
					setJointOffset(j, "BodyJoint", CFrame.new())
					setJointOffset(j, "WingLJoint", CFrame.new())
					setJointOffset(j, "WingRJoint", CFrame.new())
					setJointOffset(j, "LegLJoint", CFrame.new())
					setJointOffset(j, "LegRJoint", CFrame.new())
				else
					local step = math.min(dist, agent.walkSpeed * dt)
					local dir = toTarget.Unit
					agent.pos = clampToCage(agent.zoneId, s, agent.pos + dir * step, player)
					local desiredYaw = math.atan2(-dir.X, -dir.Z)
					local diff = math.atan2(math.sin(desiredYaw - agent.yaw), math.cos(desiredYaw - agent.yaw))
					agent.yaw = agent.yaw + diff * math.min(1, dt * 8)

					agent.phase += dt * 11
					local hop = math.abs(math.sin(agent.phase)) * 0.12 * math.min(2, s)
					local waddle = math.sin(agent.phase) * math.rad(5)
					local stride = math.sin(agent.phase) * math.rad(30)
					local flutter = math.sin(agent.phase * 1.5) * math.rad(10)
					local bob = math.sin(agent.phase * 2) * math.rad(7)

					root.CFrame = CFrame.new(agent.pos.X, agent.pos.Y + 0.1 + hop, agent.pos.Z) * CFrame.Angles(0, agent.yaw, waddle)
					setJointOffset(j, "BodyJoint", CFrame.new())
					setJointOffset(j, "HeadJoint", CFrame.Angles(bob, 0, 0))
					setJointOffset(j, "WingLJoint", CFrame.Angles(0, 0, flutter))
					setJointOffset(j, "WingRJoint", CFrame.Angles(0, 0, -flutter))
					setJointOffset(j, "LegLJoint", CFrame.Angles(stride, 0, 0))
					setJointOffset(j, "LegRJoint", CFrame.Angles(-stride, 0, 0))
				end
			else
				local diff = math.atan2(math.sin(agent.targetYaw - agent.yaw), math.cos(agent.targetYaw - agent.yaw))
				agent.yaw = agent.yaw + diff * math.min(1, dt * 5)
				root.CFrame = CFrame.new(agent.pos.X, agent.pos.Y + 0.1, agent.pos.Z) * CFrame.Angles(0, agent.yaw, 0)

				local peck = 0
				if now < (agent.peckUntil or 0) then
					peck = -math.abs(math.sin((agent.peckUntil - now) * 14)) * math.rad(35)
				end
				local breathe = math.sin(now * 2.2 + (agent.phase or 0)) * 0.02 * math.min(2, s)
				setJointOffset(j, "BodyJoint", CFrame.new(0, breathe, 0))
				setJointOffset(j, "HeadJoint", CFrame.Angles(peck, 0, 0))

				if now >= agent.nextActionAt then
					local roll = math.random()
					if roll < 0.65 then
						agent.state = "walk"
						agent.targetPos = randomCagePoint(agent.zoneId, s, player)
					elseif roll < 0.9 then
						agent.peckUntil = now + 0.45
						agent.nextActionAt = now + 0.8 + math.random() * 1.2
					else
						if j.sound then
							j.sound.PlaybackSpeed = 0.95 + math.random() * 0.2
							j.sound:Play()
						end
						agent.nextActionAt = now + 1.0 + math.random() * 1.4
					end
				end
			end
		end
	end
end)

-- ===== Animal placement inside player plot pens =====

local function slotPosition(zoneId, index, sizeScale, totalSlots, player)
	local zone = ZoneData.ById[zoneId]
	local cols = math.max(1, (zone.AnimalSlotGrid and zone.AnimalSlotGrid.X) or 5)
	local needed = math.max(totalSlots or 0, cols)
	local rows = math.max((zone.AnimalSlotGrid and zone.AnimalSlotGrid.Y) or 1, math.ceil(needed / cols))
	local s = sizeScale or 1
	local baseSpacing = 4.6 * math.min(2.4, s)
	local margin = math.min(6, 1.2 * s)
	local data = player and AnimalService.playerData[player]
	local xMin, xMax, zMin, zMax = CageManager.GetCageExtents(zoneId, data and data.zoneSlots[zoneId], player)
	if not xMin then
		local zOff = PlotService.GetPlotZ(player)
		xMin, xMax = zone.Origin.X - zone.PenSize.X / 2, zone.Origin.X + zone.PenSize.X / 2
		zMin, zMax = zone.Origin.Z - zone.PenSize.Z / 2 + zOff, zone.Origin.Z + zone.PenSize.Z / 2 + zOff
	end
	local maxStepX = math.max(1, (xMax - xMin) - margin * 2) / math.max(1, cols - 1)
	local maxStepZ = math.max(1, (zMax - zMin) - margin * 2) / math.max(1, rows - 1)
	local spacing = math.max(1.2, math.min(baseSpacing, maxStepX, maxStepZ))
	local row = math.floor(index / cols)
	local col = index % cols
	return Vector3.new(
		(xMin + xMax) / 2 + (col - (cols - 1) / 2) * spacing,
		getFloorTop(zoneId, player),
		(zMin + zMax) / 2 + (row - (rows - 1) / 2) * spacing
	)
end

local function spawnRoamModel(player, zoneFolder, zoneId, lvl, slots, slotIndex, starTier, mutationId)
	local model = AnimalBuilder.Build(lvl, starTier, mutationId)
	if not model then return end
	local s = model:GetAttribute("SizeScale") or 1
	local pos = slotPosition(zoneId, slotIndex, s, slots, player)
	local yaw = OPPOSITE_CONVEYOR_YAW
	model:PivotTo(CFrame.new(pos.X, pos.Y + 0.1, pos.Z) * CFrame.Angles(0, yaw, 0))
	model.Parent = zoneFolder
	table.insert(roamAgents[player], {
		model = model,
		zoneId = zoneId,
		level = lvl,
		sizeScale = s,
		pos = pos,
		yaw = yaw,
		targetYaw = yaw,
		state = "idle",
		targetPos = pos,
		walkSpeed = math.max(3.2, 4.5 / math.sqrt(math.max(1, s))),
		nextActionAt = os.clock() + 0.4 + math.random() * 1.8,
		layUntil = 0,
		phase = math.random() * 6,
		joints = extractJoints(model),
	})
end

local function rebuildZoneVisuals(player, zoneId)
	local data = AnimalService.playerData[player]
	if not data then return end
	local zone = ZoneData.ById[zoneId]

	local dyn = PlotService.GetDynamicFolder(player)
	local rootFolder = animalVisuals[player]
	if not rootFolder or not rootFolder.Parent then
		rootFolder = Instance.new("Folder")
		rootFolder.Name = "Animals"
		rootFolder.Parent = dyn
		animalVisuals[player] = rootFolder
	end

	local zoneFolder = rootFolder:FindFirstChild(zoneId)
	if zoneFolder then zoneFolder:Destroy() end
	zoneFolder = Instance.new("Folder")
	zoneFolder.Name = zoneId
	zoneFolder.Parent = rootFolder

	roamAgents[player] = roamAgents[player] or {}
	for i = #roamAgents[player], 1, -1 do
		if roamAgents[player][i].zoneId == zoneId then
			table.remove(roamAgents[player], i)
		end
	end

	if not data.zonesUnlocked[zoneId] then return end

	local slots = data.zoneSlots[zoneId] or zone.BaseSlots
	CageManager.BuildCageVisuals(player, zoneId, slots)
	CageManager.SetAnimalCount(player, zoneId, countInZone(data, zoneId), slots)

	local slotIndex = 0
	-- 1. Showcase Mutated Animals first (always visible!)
	local mutList = (data.mutations and data.mutations[zoneId]) or {}
	for i = 1, math.min(#mutList, 6) do
		local m = mutList[i]
		spawnRoamModel(player, zoneFolder, zoneId, m.level, slots, slotIndex, 0, m.mut)
		slotIndex += 1
	end

	-- 2. Starred (★3 -> ★1) & Base Animals
	for _, lvl in ipairs(levelsByType[zone.AnimalType] or {}) do
		for star = AnimalData.MaxStar, 1, -1 do
			local sc = getStarCount(data, lvl, star)
			local rep = CageManager.GetRepresentativeCount(zoneId, slots, sc)
			for _ = 1, rep do
				spawnRoamModel(player, zoneFolder, zoneId, lvl, slots, slotIndex, star, nil)
				slotIndex += 1
			end
		end
		local baseCount = data.owned[lvl] or 0
		local rep = CageManager.GetRepresentativeCount(zoneId, slots, baseCount)
		for _ = 1, rep do
			spawnRoamModel(player, zoneFolder, zoneId, lvl, slots, slotIndex, 0, nil)
			slotIndex += 1
		end
	end
end

function AnimalService.RebuildAllVisuals(player)
	for _, zoneId in ipairs(ZoneData.Order) do
		rebuildZoneVisuals(player, zoneId)
	end
end

-- ===== Hatchery Roll (#7) =====

local function rollMutation(player)
	local data = AnimalService.playerData[player]
	local breederLv = (data and data.staff and tonumber(data.staff.Breeder)) or 0
	local luckMult = 1 + breederLv * 0.30
	local totalW = 0
	local weights = {}
	for i, m in ipairs(AnimalData.Mutations) do
		local w = m.Weight
		if m.Id ~= "Shiny" then w *= luckMult end
		weights[i] = w
		totalW += w
	end
	local r = math.random() * totalW
	local acc = 0
	for i, m in ipairs(AnimalData.Mutations) do
		acc += weights[i]
		if r <= acc then return m end
	end
	return AnimalData.Mutations[1]
end

local function grantRandomDivertedMutation(player)
	local data = AnimalService.playerData[player]
	if not data then return end
	local unlockedZones = {}
	for _, zId in ipairs(ZoneData.Order) do
		if data.zonesUnlocked[zId] then table.insert(unlockedZones, zId) end
	end
	if #unlockedZones == 0 then return end
	local zId = unlockedZones[math.random(#unlockedZones)]
	local zone = ZoneData.ById[zId]
	local lvls = levelsByType[zone.AnimalType] or { 1 }
	local chosenLvl = lvls[1]
	for _, l in ipairs(lvls) do
		if levelHasAnyAnimals(data, l) then chosenLvl = l end
	end
	local mut = rollMutation(player)
	data.mutations = data.mutations or {}
	data.mutations[zId] = data.mutations[zId] or {}
	table.insert(data.mutations[zId], { level = chosenLvl, mut = mut.Id })
	markCodex(player, "L" .. chosenLvl)
	markCodex(player, "M_" .. mut.Id)
	ensureLayThread(player, chosenLvl)
	rebuildZoneVisuals(player, zId)

	local okE, EconomyService = pcall(function()
		return require(ServerScriptService.Services.EconomyService)
	end)
	if okE and EconomyService then
		local info = AnimalData.Get(chosenLvl)
		EconomyService.Notify(player, "zone", mut.Emoji .. " HATCHED " .. mut.Name:upper() .. " " .. (info and info.Name or "Animal") .. " (" .. mut.Mult .. "x)!")
	end
	local okW, WorldEventService = pcall(function()
		return require(ServerScriptService.Services.WorldEventService)
	end)
	if okW and WorldEventService and WorldEventService.TrackContract then
		WorldEventService.TrackContract(player, "hatches", 1)
	end
end

-- ===== Lay loops (combines Base + Starred ★1..★3 + Mutated output, Feed #6 & Weather #12!) =====

function ensureLayThread(player, level)
	local data = AnimalService.playerData[player]
	if not data then return end
	local info = AnimalData.Get(level)
	if not info then return end
	layThreads[player] = layThreads[player] or {}
	if layThreads[player][level] then return end

	layThreads[player][level] = task.spawn(function()
		task.wait(math.random() * 0.4 * info.LaySpeed)
		local ConveyorService = require(ServerScriptService.Services.ConveyorService)
		local zId = typeZoneId[info.Type]
		while AnimalService.playerData[player] == data do
			local layMult = GameConfig.GetEggLayMult(data.eggSpeedTier or 0)
			-- Idea #6: Feed Mill speed bonus
			local okF, FactoryService = pcall(function()
				return require(ServerScriptService.Services.FactoryService)
			end)
			if okF and FactoryService and FactoryService.IsFed(player) then
				layMult /= FactoryData.FeedLaySpeedMult
			end
			-- Idea #12: Weather species lay speed bonus
			local okW, WorldEventService = pcall(function()
				return require(ServerScriptService.Services.WorldEventService)
			end)
			if okW and WorldEventService then
				layMult /= WorldEventService.GetWeatherLayMultiplier(info.Type)
			end
			local okP, ProgressionService = pcall(function()
				return require(ServerScriptService.Services.ProgressionService)
			end)
			if okP and ProgressionService then
				layMult /= ProgressionService.GetOverdriveMultiplier(player)
			end

			task.wait(math.max(0.18, info.LaySpeed * layMult))
			if AnimalService.playerData[player] ~= data then break end
			if not levelHasAnyAnimals(data, level) then break end

			while zId and ConveyorService.IsBeltFull(zId, player) do
				task.wait(0.5)
				if AnimalService.playerData[player] ~= data then break end
			end
			if AnimalService.playerData[player] ~= data then break end

			-- Compute physical eggs to spawn + effective value multiplier (caps part spam by packing Star/Mutant power into bonusMult!)
			local baseCount = data.owned[level] or 0
			local totalUnits = baseCount
			local physicalCount = math.min(baseCount, 4)
			for s = 1, AnimalData.MaxStar do
				local sc = getStarCount(data, level, s)
				if sc > 0 then
					totalUnits += sc * (AnimalData.StarOutputMult[s] or 1)
					physicalCount += math.min(sc, 2)
				end
			end
			for _, m in ipairs((data.mutations and zId and data.mutations[zId]) or {}) do
				if m.level == level then
					local mDef = AnimalData.MutationById[m.mut]
					totalUnits += (mDef and mDef.Mult or 2)
					physicalCount += 1
				end
			end
			physicalCount = math.clamp(physicalCount, 1, 6)

			-- Idea #7: Divert % of output to Hatchery Incubator if enabled!
			local divertPct = tonumber(data.hatchDivert) or 0
			if divertPct > 0 and math.random(100) <= divertPct then
				data.hatchProgress = (tonumber(data.hatchProgress) or 0) + physicalCount
				if data.hatchProgress >= FactoryData.EggsPerHatch then
					data.hatchProgress -= FactoryData.EggsPerHatch
					grantRandomDivertedMutation(player)
				end
			else
				local perEggMult = math.max(1, totalUnits / physicalCount)
				triggerLayForLevel(player, level)
				if onEggLaid then
					for _ = 1, physicalCount do
						onEggLaid(player, level, perEggMult)
					end
				end
			end
		end
		if layThreads[player] then layThreads[player][level] = nil end
	end)
end

local function stopAllLayLoops(player)
	if layThreads[player] then
		for _, t in pairs(layThreads[player]) do
			pcall(task.cancel, t)
		end
		layThreads[player] = nil
	end
end

-- ===== Public API =====

function AnimalService.UpgradeEggSpeed(player)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local tier = data.eggSpeedTier or 0
	local cost = GameConfig.GetEggSpeedCost(tier)
	if not cost then return false, "Max speed level" end
	if data.money < cost then return false, "Not enough money" end
	data.money -= cost
	data.eggSpeedTier = tier + 1
	return true, data.eggSpeedTier
end

function AnimalService.BuyAnimal(player, level, quantity)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local info = AnimalData.Get(level)
	if not info then return false, "Invalid level" end

	local zId = typeZoneId[info.Type]
	if not zId then return false, "No zone" end
	if not data.zonesUnlocked[zId] then return false, "Zone locked" end

	local numQ = tonumber(quantity)
	if not numQ or numQ ~= numQ then numQ = 1 end
	quantity = math.max(1, math.floor(numQ))
	local zone = ZoneData.ById[zId]
	local slots = data.zoneSlots[zId] or zone.BaseSlots
	local room = slots - countInZone(data, zId)
	local afford = (info.Cost <= 0) and room or math.floor(data.money / info.Cost)
	local q = math.min(quantity, room, afford)
	if q <= 0 then
		if room <= 0 then return false, "Zone full — expand slots or Merge 5 -> ★!" end
		return false, "Not enough money"
	end
	local totalCost = info.Cost * q
	data.money -= totalCost
	data.owned[level] = (data.owned[level] or 0) + q
	markCodex(player, "L" .. level)

	ensureLayThread(player, level)
	rebuildZoneVisuals(player, zId)
	return true, q
end

-- Idea #8: Merge 5 identical animals -> 1 next-Star animal (frees 4 slots + +20% output!)
function AnimalService.MergeAnimals(player, level, fromStar)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local info = AnimalData.Get(level)
	if not info then return false, "Invalid level" end
	fromStar = math.clamp(math.floor(tonumber(fromStar) or 0), 0, AnimalData.MaxStar - 1)
	local have = getStarCount(data, level, fromStar)
	if have < AnimalData.MergeCount then
		return false, "Need 5 " .. (fromStar > 0 and string.rep("★", fromStar) .. " " or "") .. info.Name .. " to merge"
	end
	local batches = math.floor(have / AnimalData.MergeCount)
	setStarCount(data, level, fromStar, have - batches * AnimalData.MergeCount)
	local curNext = getStarCount(data, level, fromStar + 1)
	setStarCount(data, level, fromStar + 1, curNext + batches)
	markCodex(player, "L" .. level)

	local zId = typeZoneId[info.Type]
	ensureLayThread(player, level)
	rebuildZoneVisuals(player, zId)
	return true, batches
end

-- Idea #7: Hatchery actions (set divert % or buy instant mutation incubation)
function AnimalService.HandleAnimalAction(player, action, arg1, arg2)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end

	if action == "merge" then
		local lvl = tonumber(arg1)
		local fromStar = tonumber(arg2) or 0
		if not lvl then return false, "Invalid level" end
		return AnimalService.MergeAnimals(player, math.floor(lvl), fromStar)

	elseif action == "setHatchDivert" then
		local pct = tonumber(arg1) or 0
		if not table.find(FactoryData.HatchDivertOptions, pct) then
			return false, "Invalid divert %"
		end
		data.hatchDivert = pct
		return true, pct

	elseif action == "instantHatch" then
		local zId = type(arg1) == "string" and arg1 or "Coop"
		local zone = ZoneData.ById[zId]
		if not zone or not data.zonesUnlocked[zId] then return false, "Zone locked" end
		local cost = FactoryData.GetInstantHatchCost(zone.AnimalType, zone.UnlockCost)
		if data.money < cost then return false, "Not enough money" end
		data.money -= cost

		local lvls = levelsByType[zone.AnimalType] or { 1 }
		local chosenLvl = lvls[1]
		for _, l in ipairs(lvls) do
			if levelHasAnyAnimals(data, l) then chosenLvl = l end
		end
		local mut = rollMutation(player)
		data.mutations = data.mutations or {}
		data.mutations[zId] = data.mutations[zId] or {}
		table.insert(data.mutations[zId], { level = chosenLvl, mut = mut.Id })
		markCodex(player, "L" .. chosenLvl)
		markCodex(player, "M_" .. mut.Id)
		ensureLayThread(player, chosenLvl)
		rebuildZoneVisuals(player, zId)

		local okW, WorldEventService = pcall(function()
			return require(ServerScriptService.Services.WorldEventService)
		end)
		if okW and WorldEventService and WorldEventService.TrackContract then
			WorldEventService.TrackContract(player, "hatches", 1)
		end
		local aInfo = AnimalData.Get(chosenLvl)
		return true, { mut = mut.Id, mutName = mut.Name, emoji = mut.Emoji, mult = mut.Mult, animal = aInfo and aInfo.Name or zone.AnimalType }
	end
	return false, "Unknown action"
end

-- V8 FIX: ExpandZoneSlots immediately rebuilds the cage visuals & updates the 3D count billboard!
function AnimalService.ExpandZoneSlots(player, zoneId)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local zone = ZoneData.ById[zoneId]
	if not zone or not data.zonesUnlocked[zoneId] then return false, "Zone locked" end
	local cur = data.zoneSlots[zoneId] or zone.BaseSlots
	local cost = zone.SlotExpansionCost * cur
	if data.money < cost then return false, "Not enough money" end
	data.money -= cost
	local newSlots = cur + zone.SlotExpansionStep
	data.zoneSlots[zoneId] = newSlots
	CageManager.BuildCageVisuals(player, zoneId, newSlots)
	CageManager.SetAnimalCount(player, zoneId, countInZone(data, zoneId), newSlots)
	return true
end

function AnimalService.UnlockZone(player, zoneId)
	local data = AnimalService.playerData[player]
	if not data then return false, "No data" end
	local zone = ZoneData.ById[zoneId]
	if not zone then return false, "Invalid zone" end
	if data.zonesUnlocked[zoneId] then return false, "Already unlocked" end
	local idx = table.find(ZoneData.Order, zoneId)
	if idx and idx > 1 and not data.zonesUnlocked[ZoneData.Order[idx - 1]] then
		return false, "Unlock the previous zone first"
	end
	if data.totalEarned < zone.UnlockCost then return false, "Not enough total earned" end
	data.zonesUnlocked[zoneId] = true
	data.zoneSlots[zoneId] = data.zoneSlots[zoneId] or zone.BaseSlots
	rebuildZoneVisuals(player, zoneId)
	return true, zone.Name
end

function AnimalService.GetHighestOwnedLevel(player)
	local data = AnimalService.playerData[player]
	if not data then return 1 end
	return math.max(1, AnimalData.GetHighestOwnedLevel(data.owned, data.starred))
end

function AnimalService.GetZoneUsedSlots(player, zoneId)
	local data = AnimalService.playerData[player]
	if not data then return 0 end
	return countInZone(data, zoneId)
end

-- ===== Lifecycle =====

function AnimalService.LoadPlayer(player, data)
	if data and data.zoneSlots and data.zoneSlots.Coop and data.zoneSlots.Coop < ZoneData.ById.Coop.BaseSlots then
		data.zoneSlots.Coop = ZoneData.ById.Coop.BaseSlots
	end
	data.starred = data.starred or {}
	data.mutations = data.mutations or {}
	data.codex = data.codex or {}
	AnimalService.playerData[player] = data

	for lvl, c in pairs(data.owned or {}) do
		if c > 0 then markCodex(player, "L" .. tostring(lvl)) end
	end
	for _, zList in pairs(data.mutations) do
		for _, m in ipairs(zList) do
			if m.mut then markCodex(player, "M_" .. tostring(m.mut)) end
			if m.level then markCodex(player, "L" .. tostring(m.level)) end
		end
	end

	for _, entry in ipairs(AnimalData.Levels) do
		if levelHasAnyAnimals(data, entry.Level) then
			ensureLayThread(player, entry.Level)
		end
	end
	AnimalService.RebuildAllVisuals(player)
end

function AnimalService.UnloadPlayer(player)
	stopAllLayLoops(player)
	roamAgents[player] = nil
	AnimalService.playerData[player] = nil
	local rootFolder = animalVisuals[player]
	if rootFolder then rootFolder:Destroy() end
	animalVisuals[player] = nil
	CageManager.ClearPlayerCages(player)
end

return AnimalService
