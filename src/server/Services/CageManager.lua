-- CageManager.lua
-- V8 MASTER: Multi-Plot + Species Habitat Enclosures!
-- Fixes:
--  1. Per-plot Z-offset & per-plot base fence hiding (zero cross-player interference).
--  2. All 8 animal emojis supported from AnimalData.Types (fixes 🐾 on Turtle/Eagle/Python).
--  3. Tall & Open-Top Habitat architecture for Croc, Dino (27-stud Jurassic Paddock),
--     Dragon (29-stud Open-Top Obsidian Fortress), Turtle (Beach Lagoon),
--     Eagle (26-stud High Glass Aviary), and Python (19-stud Glass Biosphere) so giant
--     animals NEVER poke their heads or wings through a low 8-stud barn roof!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ZoneData = require(ReplicatedStorage.Modules.ZoneData)
local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local PlotService = require(ServerScriptService.Services.PlotService)

local CageManager = {}

CageManager.GrowthPerExpansion = 0.08
CageManager.MaxGrowth = 0.80

local STAGE_NAMES = {
	[1] = "Starter Pen",
	[2] = "Expanded Fence",
	[3] = "Reinforced Habitat",
	[4] = "Deluxe Enclosure",
	[5] = "Grand Sanctuary",
}

local STAGE_COLORS = {
	[1] = Color3.fromRGB(139, 90, 43),
	[2] = Color3.fromRGB(160, 105, 50),
	[3] = Color3.fromRGB(120, 130, 140),
	[4] = Color3.fromRGB(140, 120, 100),
	[5] = Color3.fromRGB(175, 62, 50),
}

local ROOF_COLORS = {
	[3] = Color3.fromRGB(90, 95, 105),
	[4] = Color3.fromRGB(105, 78, 60),
	[5] = Color3.fromRGB(120, 40, 35),
}

local playerOverlay = {} -- [player] = { [zoneId] = true }
local playerCounts = {}  -- [player] = { [zoneId] = n }

function CageManager.GetCageLevel(zoneId, slots)
	local zone = ZoneData.ById[zoneId]
	if not zone then return 0 end
	local cur = slots or zone.BaseSlots
	local expansions = (cur - zone.BaseSlots) / math.max(1, zone.SlotExpansionStep)
	return math.max(0, math.floor(expansions + 0.001))
end

function CageManager.GetStage(zoneId, slots)
	local cageLevel = CageManager.GetCageLevel(zoneId, slots)
	return math.clamp(math.floor(cageLevel / 5) + 1, 1, 5)
end

function CageManager.GetStageName(stage)
	return STAGE_NAMES[math.clamp(stage, 1, 5)]
end

function CageManager.GetRepresentativeCount(zoneId, slots, count)
	local stage = CageManager.GetStage(zoneId, slots)
	if stage >= 5 then return math.min(count, 5) end
	if stage >= 4 then return math.min(count, 8) end
	if count > 20 then
		return math.clamp(math.ceil(count / 5), 5, 10)
	end
	return count
end

-- Returns world-space xMin, xMax, zMin, zMax for this player's plot!
function CageManager.GetCageExtents(zoneId, slots, player)
	local zone = ZoneData.ById[zoneId]
	if not zone then return nil end
	local zOff = player and PlotService.GetPlotZ(player) or 0
	local cx, cz = zone.Origin.X, zone.Origin.Z
	local hx, hz = zone.PenSize.X / 2, zone.PenSize.Z / 2
	local xMin, xMax = cx - hx, cx + hx
	local zMin, zMax = cz - hz, cz + hz
	local cageLevel = CageManager.GetCageLevel(zoneId, slots)
	if cageLevel > 0 then
		local growth = math.min(CageManager.MaxGrowth, CageManager.GrowthPerExpansion * cageLevel)
		xMin -= zone.PenSize.X * growth
		local halfZ = zone.PenSize.Z * growth / 2
		zMin -= halfZ
		zMax += halfZ
	end
	zMax = math.min(zMax, 42.5)
	return xMin, xMax, zMin + zOff, zMax + zOff
end

local function applyPlotBaseFenceState(player, zoneId, hidden)
	local farm = PlotService.GetFarmFolder(player)
	local pen = farm and farm:FindFirstChild(zoneId)
	if not pen then return end
	for _, part in ipairs(pen:GetChildren()) do
		if part:IsA("BasePart") and (part.Name == "Fence" or part.Name == "FencePost") then
			part.Transparency = hidden and 1 or 0
			part.CanCollide = not hidden
		end
	end
end

local function makePart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do p[k] = v end
	return p
end

local function playerCageRoot(player)
	local dyn = PlotService.GetDynamicFolder(player)
	local root = dyn:FindFirstChild("Cages")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Cages"
		root.Parent = dyn
	end
	return root
end

local function ensureZoneFolder(root, zoneId)
	local folder = root:FindFirstChild(zoneId)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = zoneId
		folder.Parent = root
	end
	return folder
end

local function attachCountLabel(folder, cx, cz, topY)
	local anchor = folder:FindFirstChild("CountAnchor")
	if not anchor then
		anchor = Instance.new("Part")
		anchor.Name = "CountAnchor"
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.Parent = folder
	end
	anchor.CFrame = CFrame.new(cx, topY, cz)

	local bb = anchor:FindFirstChild("CageCount")
	if not bb then
		bb = Instance.new("BillboardGui")
		bb.Name = "CageCount"
		bb.Size = UDim2.new(0, 210, 0, 50)
		bb.StudsOffset = Vector3.new(0, 1.6, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 260

		local bg = Instance.new("Frame")
		bg.Name = "Backing"
		bg.Size = UDim2.new(1, 0, 1, 0)
		bg.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
		bg.BackgroundTransparency = 0.25
		bg.BorderSizePixel = 0
		bg.Parent = bb

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Name = "CountText"
		lbl.Size = UDim2.new(1, -10, 1, 0)
		lbl.Position = UDim2.new(0, 5, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 14
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextStrokeTransparency = 0.5
		lbl.TextWrapped = true
		lbl.Text = ""
		lbl.Parent = bg

		bb.Parent = anchor
	end
	return bb
end

function CageManager.SetAnimalCount(player, zoneId, count, slotsOverride)
	local zone = ZoneData.ById[zoneId]
	if not zone or not player then return end
	playerCounts[player] = playerCounts[player] or {}
	playerCounts[player][zoneId] = count or 0

	local root = playerCageRoot(player)
	local folder = ensureZoneFolder(root, zoneId)
	local slots = slotsOverride or (zone.BaseSlots + (folder:GetAttribute("CageLevel") or 0) * zone.SlotExpansionStep)
	local xMin, xMax, zMin, zMax = CageManager.GetCageExtents(zoneId, slots, player)
	local cx, cz = (xMin + xMax) / 2, (zMin + zMax) / 2
	local topY = folder:GetAttribute("LabelY") or 7.5

	local bb = attachCountLabel(folder, cx, cz, topY)
	local lbl = bb:FindFirstChild("Backing") and bb.Backing:FindFirstChild("CountText")
	if lbl then
		local tInfo = AnimalData.Types[zone.AnimalType]
		local emoji = (tInfo and tInfo.Emoji) or "🥚"
		local stg = folder:GetAttribute("Stage") or 1
		lbl.Text = zone.Name .. " (Stg " .. stg .. ")\n" .. emoji .. " " .. tostring(count or 0) .. " / " .. tostring(slots)
	end
end

local function picketSide(folder, axis, fixed, from, to, height, floorTop, color, postColor)
	local length = to - from
	local mid = (from + to) / 2
	local n = math.max(2, math.ceil(math.abs(length) / 5))
	for i = 0, n do
		local t = from + length * (i / n)
		local pos = (axis == "x") and Vector3.new(t, floorTop + height / 2, fixed)
			or Vector3.new(fixed, floorTop + height / 2, t)
		makePart({
			Name = "FencePost",
			Size = Vector3.new(0.45, height, 0.45),
			Color = postColor,
			CFrame = CFrame.new(pos),
			Parent = folder,
		})
	end
	for _, hFrac in ipairs({ 0.3, 0.65, 0.92 }) do
		local size = (axis == "x") and Vector3.new(math.abs(length), 0.24, 0.2)
			or Vector3.new(0.2, 0.24, math.abs(length))
		local pos = (axis == "x") and Vector3.new(mid, floorTop + height * hFrac, fixed)
			or Vector3.new(fixed, floorTop + height * hFrac, mid)
		makePart({
			Name = "FenceRail",
			Size = size,
			Color = color,
			CFrame = CFrame.new(pos),
			Parent = folder,
		})
	end
end

local function pitchedRoof(folder, cx, cz, w, d, baseY, rise, color, isGlass)
	local half = d / 2
	local slopeLen = math.sqrt(half * half + rise * rise) + 0.35
	local angle = math.atan2(rise, half)
	for _, sideSign in ipairs({ -1, 1 }) do
		makePart({
			Name = "RoofSlab",
			Size = Vector3.new(w + 1.7, 0.35, slopeLen),
			Color = isGlass and Color3.fromRGB(165, 225, 245) or color,
			Material = isGlass and Enum.Material.Glass or Enum.Material.SmoothPlastic,
			Transparency = isGlass and 0.45 or 0,
			CanCollide = false,
			CFrame = CFrame.new(cx, baseY + rise / 2 + 0.15, cz + sideSign * (half / 2))
				* CFrame.Angles(sideSign * angle, 0, 0),
			Parent = folder,
		})
	end
	makePart({
		Name = "RidgeCap",
		Size = Vector3.new(w + 2.1, 0.35, 0.75),
		Color = color,
		CanCollide = false,
		CFrame = CFrame.new(cx, baseY + rise + 0.3, cz),
		Parent = folder,
	})
	return baseY + rise + 0.6
end

function CageManager.BuildCageVisuals(player, zoneId, slots)
	local zone = ZoneData.ById[zoneId]
	if not zone or not player then return nil end
	local tInfo = AnimalData.Types[zone.AnimalType] or {}

	local root = playerCageRoot(player)
	local old = root:FindFirstChild(zoneId)
	if old then old:Destroy() end

	local stage = CageManager.GetStage(zoneId, slots)
	playerOverlay[player] = playerOverlay[player] or {}
	local hasOverlay = stage > 1
	playerOverlay[player][zoneId] = hasOverlay or nil
	applyPlotBaseFenceState(player, zoneId, hasOverlay)

	local cageLevel = CageManager.GetCageLevel(zoneId, slots)
	local xMin, xMax, zMin, zMax = CageManager.GetCageExtents(zoneId, slots, player)
	local w = xMax - xMin
	local d = zMax - zMin
	local cx = (xMin + xMax) / 2
	local cz = (zMin + zMax) / 2

	local folder = Instance.new("Folder")
	folder.Name = zoneId
	folder.Parent = root
	folder:SetAttribute("Stage", stage)
	folder:SetAttribute("CageLevel", cageLevel)

	local speciesClearance = tInfo.WallHeight or 8
	if not hasOverlay then
		folder:SetAttribute("LabelY", math.max(6.5, speciesClearance * 0.55))
		local c = (playerCounts[player] or {})[zoneId]
		CageManager.SetAnimalCount(player, zoneId, c or 0, slots)
		return folder
	end

	local floorTop = 0.15
	local color = STAGE_COLORS[stage]
	local postColor = Color3.fromRGB(85, 68, 54)
	local trimColor = Color3.fromRGB(240, 234, 218)
	local openTop = tInfo.OpenTop == true
	local isAviaryOrGlass = (tInfo.Habitat == "Aviary" or tInfo.Habitat == "Terrarium")

	if stage == 2 or openTop then
		-- Open-top heavy habitat fencing / fortress parapet for giants (Croc, Dino, Dragon, Turtle) or Stage 2 picket!
		local fenceH = (stage == 2) and 5.0 or math.min(11, 5.5 + stage * 1.1)
		local railCol = openTop and (tInfo.Color or color) or color
		picketSide(folder, "x", zMin, xMin, xMax, fenceH, floorTop, railCol, postColor)
		picketSide(folder, "x", zMax, xMin, xMax, fenceH, floorTop, railCol, postColor)
		picketSide(folder, "z", xMin, zMin, zMax, fenceH, floorTop, railCol, postColor)
		picketSide(folder, "z", xMax, zMin, zMax, fenceH, floorTop, railCol, postColor)

		-- Corner watchtowers / neon habitat beacons at Stage 3+
		for _, off in ipairs({ { xMin, zMin }, { xMax, zMin }, { xMin, zMax }, { xMax, zMax } }) do
			local pillarH = fenceH + (stage >= 3 and 2.5 or 0.8)
			makePart({
				Name = "CornerTower",
				Size = Vector3.new(1.2, pillarH, 1.2),
				Color = postColor,
				Material = Enum.Material.Slate,
				CFrame = CFrame.new(off[1], floorTop + pillarH / 2, off[2]),
				Parent = folder,
			})
			makePart({
				Name = "Beacon",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.8, 0.8, 0.8),
				Color = tInfo.Color or Color3.fromRGB(255, 200, 90),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CFrame = CFrame.new(off[1], floorTop + pillarH + 0.5, off[2]),
				Parent = folder,
			})
		end
		folder:SetAttribute("LabelY", math.max(floorTop + fenceH + 3.5, speciesClearance + 1.5))
	else
		-- Covered Barn / High Glass Aviary / Jungle Biosphere sized ABOVE speciesClearance!
		local height = math.max(speciesClearance, ({ [3] = 7, [4] = 8, [5] = 9 })[stage] or 8)
		local wallT = 0.6
		local wallMat = isAviaryOrGlass and Enum.Material.Glass or Enum.Material.SmoothPlastic
		local wallTrans = isAviaryOrGlass and 0.48 or 0
		local wallCol = isAviaryOrGlass and Color3.fromRGB(170, 225, 235) or color

		local y = floorTop + height / 2
		for _, ws in ipairs({
			{ "CageWallN", Vector3.new(w, height, wallT), CFrame.new(cx, y, zMin) },
			{ "CageWallS", Vector3.new(w, height, wallT), CFrame.new(cx, y, zMax) },
			{ "CageWallW", Vector3.new(wallT, height, d), CFrame.new(xMin, y, cz) },
			{ "CageWallE", Vector3.new(wallT, height, d), CFrame.new(xMax, y, cz) },
		}) do
			makePart({ Name = ws[1], Size = ws[2], Color = wallCol, Material = wallMat, Transparency = wallTrans, CFrame = ws[3], Parent = folder })
		end

		local trimY = floorTop + height + 0.15
		makePart({ Name = "TrimN", Size = Vector3.new(w + 0.4, 0.38, wallT + 0.35), Color = trimColor, CanCollide = false, CFrame = CFrame.new(cx, trimY, zMin), Parent = folder })
		makePart({ Name = "TrimS", Size = Vector3.new(w + 0.4, 0.38, wallT + 0.35), Color = trimColor, CanCollide = false, CFrame = CFrame.new(cx, trimY, zMax), Parent = folder })
		makePart({ Name = "TrimW", Size = Vector3.new(wallT + 0.35, 0.38, d + 0.4), Color = trimColor, CanCollide = false, CFrame = CFrame.new(xMin, trimY, cz), Parent = folder })
		makePart({ Name = "TrimE", Size = Vector3.new(wallT + 0.35, 0.38, d + 0.4), Color = trimColor, CanCollide = false, CFrame = CFrame.new(xMax, trimY, cz), Parent = folder })

		if not isAviaryOrGlass then
			local windows = 4
			local span = w - 2
			for i = 1, windows do
				local lx = cx - span / 2 + span * (i - 0.5) / windows
				makePart({
					Name = "CageWindow",
					Size = Vector3.new(span / windows - 0.6, math.min(4.5, height * 0.42), 0.16),
					Color = Color3.fromRGB(150, 205, 235),
					Material = Enum.Material.Glass,
					Transparency = 0.3,
					CanCollide = false,
					CFrame = CFrame.new(lx, floorTop + height * 0.38, zMin - wallT / 2 - 0.08),
					Parent = folder,
				})
			end
		end

		local rise = ({ [3] = 1.8, [4] = 2.3, [5] = 3.0 })[stage] or 2.0
		local roofTop = pitchedRoof(folder, cx, cz, w, d, floorTop + height + 0.3, rise, ROOF_COLORS[stage] or ROOF_COLORS[5], isAviaryOrGlass)
		folder:SetAttribute("LabelY", roofTop + 1.8)
	end

	local c = (playerCounts[player] or {})[zoneId]
	CageManager.SetAnimalCount(player, zoneId, c or 0, slots)
	return folder
end

function CageManager.ClearPlayerCages(player)
	if not player then return end
	for zoneId in pairs(playerOverlay[player] or {}) do
		pcall(applyPlotBaseFenceState, player, zoneId, false)
	end
	playerOverlay[player] = nil
	playerCounts[player] = nil
	local ok, dyn = pcall(PlotService.GetDynamicFolder, player)
	local root = ok and dyn and dyn:FindFirstChild("Cages")
	if root then root:Destroy() end
end

return CageManager
