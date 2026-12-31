-- TrayManager.lua
-- Wooden basket/tray system mounted on the lorry flatbed.
-- Tray size scales with math.sqrt(capacity) * 1.2 (capped at 30x0.5x30 with stack layers),
-- grid uses math.ceil(math.sqrt(capacity)), and PlaceEgg tweens eggs smoothly (0.3s Quad Out).

local TweenService = game:GetService("TweenService")

local TrayManager = {}

function TrayManager.GetDimensions(capacity)
	local side = math.min(30, math.max(5.4, math.sqrt(capacity) * 1.2))
	local gridCols = math.ceil(math.sqrt(capacity))
	local gridRows = math.ceil(capacity / gridCols)
	-- Keep per-layer cells roomy enough for eggs; stack vertically on higher tiers
	local cols = math.min(gridCols, 18)
	local rows = math.min(gridRows, 18)
	local layers = math.max(1, math.ceil(capacity / (cols * rows)))
	return {
		width = side,
		depth = side,
		cols = cols,
		rows = rows,
		layers = layers,
	}
end

local function makeWoodPart(props)
	local p = Instance.new("Part")
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Wood
	p.Color = Color3.fromRGB(139, 90, 43)
	for k, v in pairs(props) do p[k] = v end
	return p
end

local function weldTo(basePart, part)
	local w = Instance.new("WeldConstraint")
	w.Part0 = basePart
	w.Part1 = part
	w.Parent = part
end

function TrayManager.CreateTray(lorryModel, capacity, flatbedPart)
	local oldTray = lorryModel:FindFirstChild("Tray")
	if oldTray then oldTray:Destroy() end
	local oldEggs = lorryModel:FindFirstChild("TrayEggs")
	if oldEggs then oldEggs:Destroy() end

	local flatbed = flatbedPart or lorryModel:FindFirstChild("Flatbed")
	local root = lorryModel.PrimaryPart or flatbed
	assert(flatbed and root, "[TrayManager] Lorry missing Flatbed or PrimaryPart")

	local dims = TrayManager.GetDimensions(capacity)
	local trayFolder = Instance.new("Folder")
	trayFolder.Name = "Tray"
	trayFolder.Parent = lorryModel

	local eggsFolder = Instance.new("Folder")
	eggsFolder.Name = "TrayEggs"
	eggsFolder.Parent = lorryModel

	local baseHeight = 0.5
	local wallHeight = 0.65
	local wallThick = 0.25

	local trayBase = makeWoodPart({
		Name = "TrayBase",
		Size = Vector3.new(dims.width, baseHeight, dims.depth),
		CFrame = flatbed.CFrame * CFrame.new(0, flatbed.Size.Y / 2 + baseHeight / 2, 0),
		Parent = trayFolder,
	})
	trayBase:SetAttribute("Capacity", capacity)
	trayBase:SetAttribute("Cols", dims.cols)
	trayBase:SetAttribute("Rows", dims.rows)
	trayBase:SetAttribute("Width", dims.width)
	trayBase:SetAttribute("Depth", dims.depth)
	weldTo(root, trayBase)

	local wallColor = Color3.fromRGB(115, 72, 34)
	local wallY = baseHeight / 2 + wallHeight / 2
	local walls = {
		{ Name = "WallFront", Size = Vector3.new(dims.width, wallHeight, wallThick), Offset = Vector3.new(0, wallY, -dims.depth / 2 + wallThick / 2) },
		{ Name = "WallBack",  Size = Vector3.new(dims.width, wallHeight, wallThick), Offset = Vector3.new(0, wallY,  dims.depth / 2 - wallThick / 2) },
		{ Name = "WallLeft",  Size = Vector3.new(wallThick, wallHeight, dims.depth - wallThick * 2), Offset = Vector3.new(-dims.width / 2 + wallThick / 2, wallY, 0) },
		{ Name = "WallRight", Size = Vector3.new(wallThick, wallHeight, dims.depth - wallThick * 2), Offset = Vector3.new( dims.width / 2 - wallThick / 2, wallY, 0) },
	}
	for _, wSpec in ipairs(walls) do
		local wp = makeWoodPart({
			Name = wSpec.Name,
			Size = wSpec.Size,
			Color = wallColor,
			CFrame = trayBase.CFrame * CFrame.new(wSpec.Offset),
			Parent = trayFolder,
		})
		weldTo(trayBase, wp)
	end

	-- Slot nest pads visible for capacities <= 100
	local innerW = dims.width - 0.7
	local innerD = dims.depth - 0.7
	local stepX = innerW / dims.cols
	local stepZ = innerD / dims.rows
	if dims.cols * dims.rows <= 100 then
		local padW = math.min(0.75, stepX * 0.7)
		local padD = math.min(0.75, stepZ * 0.7)
		for row = 0, dims.rows - 1 do
			for col = 0, dims.cols - 1 do
				local lx = -innerW / 2 + stepX * (col + 0.5)
				local lz = -innerD / 2 + stepZ * (row + 0.5)
				local pad = makeWoodPart({
					Name = "SlotPad",
					Size = Vector3.new(padW, 0.06, padD),
					Color = Color3.fromRGB(185, 145, 85),
					Material = Enum.Material.Grass,
					CFrame = trayBase.CFrame * CFrame.new(lx, baseHeight / 2 + 0.03, lz),
					Parent = trayFolder,
				})
				weldTo(trayBase, pad)
			end
		end
	end

	return trayFolder
end

function TrayManager.GetSlotCFrame(lorryModel, slotIndex, eggSize)
	local trayFolder = lorryModel and lorryModel:FindFirstChild("Tray")
	local trayBase = trayFolder and trayFolder:FindFirstChild("TrayBase")
	if not trayBase then return nil end

	local cols = trayBase:GetAttribute("Cols") or 5
	local rows = trayBase:GetAttribute("Rows") or 4
	local width = trayBase:GetAttribute("Width") or 5.4
	local depth = trayBase:GetAttribute("Depth") or 5.4

	local idx0 = math.max(0, (slotIndex or 1) - 1)
	local perLayer = cols * rows
	local layer = math.floor(idx0 / perLayer)
	local inLayer = idx0 % perLayer
	local col = inLayer % cols
	local row = math.floor(inLayer / cols)

	local innerW = width - 0.7
	local innerD = depth - 0.7
	local stepX = innerW / cols
	local stepZ = innerD / rows

	local lx = -innerW / 2 + stepX * (col + 0.5)
	local lz = -innerD / 2 + stepZ * (row + 0.5)
	local baseTopOffset = trayBase.Size.Y / 2 + (eggSize and eggSize.Y / 2 or 0.4) + 0.05
	local layerOffset = layer * 0.9

	return trayBase.CFrame * CFrame.new(lx, baseTopOffset + layerOffset, lz)
end

function TrayManager.PlaceEgg(lorryModel, egg, slotIndex)
	if not lorryModel or not egg or not egg.Parent then return false end
	local eggsFolder = lorryModel:FindFirstChild("TrayEggs")
	if not eggsFolder then
		eggsFolder = Instance.new("Folder")
		eggsFolder.Name = "TrayEggs"
		eggsFolder.Parent = lorryModel
	end

	egg:SetAttribute("InTray", true)
	egg:SetAttribute("SlotIndex", slotIndex)
	egg.CanCollide = false
	egg.CanTouch = false
	egg.CanQuery = false
	egg.Massless = true
	egg.Anchored = true
	egg.Parent = eggsFolder

	local targetCF = TrayManager.GetSlotCFrame(lorryModel, slotIndex, egg.Size)
	if not targetCF then return false end

	local tween = TweenService:Create(egg, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = targetCF,
	})
	tween.Completed:Connect(function()
		if not egg.Parent or not lorryModel.Parent then return end
		local freshCF = TrayManager.GetSlotCFrame(lorryModel, slotIndex, egg.Size)
		if freshCF then
			egg.CFrame = freshCF
		end
		if lorryModel:GetAttribute("IsAway") and lorryModel.PrimaryPart then
			egg.Anchored = false
			weldTo(lorryModel.PrimaryPart, egg)
		else
			egg.Anchored = true
		end
	end)
	tween:Play()
	return true
end

function TrayManager.PrepareForTravel(lorryModel)
	if not lorryModel or not lorryModel.PrimaryPart then return end
	local eggsFolder = lorryModel:FindFirstChild("TrayEggs")
	if not eggsFolder then return end
	local root = lorryModel.PrimaryPart
	for _, egg in ipairs(eggsFolder:GetChildren()) do
		if egg:IsA("BasePart") then
			for _, child in ipairs(egg:GetChildren()) do
				if child:IsA("WeldConstraint") then child:Destroy() end
			end
			local slotIdx = egg:GetAttribute("SlotIndex")
			if slotIdx then
				local slotCF = TrayManager.GetSlotCFrame(lorryModel, slotIdx, egg.Size)
				if slotCF then egg.CFrame = slotCF end
			end
			egg.Anchored = false
			weldTo(root, egg)
		end
	end
end

function TrayManager.ClearTray(lorryModel)
	if not lorryModel then return end
	local eggsFolder = lorryModel:FindFirstChild("TrayEggs")
	if eggsFolder then
		eggsFolder:ClearAllChildren()
	end
end

return TrayManager