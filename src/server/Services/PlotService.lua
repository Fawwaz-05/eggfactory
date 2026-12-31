-- PlotService.lua
-- Idea #17: Multi-Plot Neighborhood (4 separate player farm plots connected by Town Boulevard).
-- Clones PlotTemplate (Farm + Conveyors) into 4 non-overlapping Z strips so every player
-- owns their own pens, belts, 5-bay lorry warehouse, train station, factory, helicopter & ATV!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local PlotData = require(ReplicatedStorage.Modules.PlotData)

local PlotService = {}

local built = false
local plotFolders = {}   -- [plotIndex] = Folder in Workspace.Plots
local plotOwners = {}    -- [plotIndex] = Player?
local playerPlots = {}   -- [player] = plotIndex
local signLabels = {}    -- [plotIndex] = TextLabel
local charConns = {}     -- [player] = RBXScriptConnection (cleaned on leave, SE-4!)

local function makePart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end

local function shiftDescendantsZ(root, dz)
	if math.abs(dz) < 0.001 then return end
	local offset = Vector3.new(0, 0, dz)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = d.CFrame + offset
		end
	end
end

local function buildPlotWelcomeArea(plotFolder, def)
	local zOff = def.ZOffset
	local area = Instance.new("Model")
	area.Name = "WelcomeArea"

	-- Paved welcome patio (safe spawn pad, far from tracks & road)
	local sp = PlotData.LocalSpawn + Vector3.new(0, 0, zOff)
	makePart({
		Name = "SpawnPatio",
		Size = Vector3.new(14, 0.35, 14),
		Color = Color3.fromRGB(215, 205, 185),
		Material = Enum.Material.Cobblestone,
		CFrame = CFrame.new(sp.X, 0.18, sp.Z),
	}, area)
	makePart({
		Name = "SpawnTrim",
		Size = Vector3.new(15, 0.2, 15),
		Color = def.Color,
		CFrame = CFrame.new(sp.X, 0.08, sp.Z),
	}, area)

	-- Road extension from plot CrossRoad (-110) out to Town Boulevard (-132)
	makePart({
		Name = "BoulevardConnector",
		Size = Vector3.new(36, 0.5, 14),
		Color = Color3.fromRGB(63, 66, 72),
		Material = Enum.Material.Asphalt,
		CFrame = CFrame.new(-118, 0.2, 58 + zOff),
	}, area)

	-- Farm Owner Mailbox & Signpost at the entrance off Town Boulevard
	local sx, sz = -108, 48 + zOff
	makePart({
		Name = "SignPost",
		Size = Vector3.new(0.7, 6.5, 0.7),
		Color = Color3.fromRGB(115, 72, 34),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(sx, 3.25, sz),
	}, area)
	local board = makePart({
		Name = "OwnerSign",
		Size = Vector3.new(9, 2.8, 0.4),
		Color = Color3.fromRGB(255, 248, 231),
		CFrame = CFrame.new(sx, 5.8, sz),
	}, area)
	local bb = Instance.new("BillboardGui")
	bb.Name = "OwnerBillboard"
	bb.Size = UDim2.new(0, 230, 0, 54)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 240
	bb.Parent = board
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
	bg.BackgroundTransparency = 0.2
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg
	local stroke = Instance.new("UIStroke")
	stroke.Color = def.Color
	stroke.Thickness = 2
	stroke.Parent = bg
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -10, 1, -6)
	lbl.Position = UDim2.new(0, 5, 0, 3)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromRGB(255, 248, 231)
	lbl.TextWrapped = true
	lbl.Text = def.Name .. "\n[ AVAILABLE PLOT ]"
	lbl.Parent = bg
	signLabels[def.Index] = lbl

	area.Parent = plotFolder
end

local function buildTownBoulevard(container)
	local blvd = Instance.new("Model")
	blvd.Name = "TownBoulevard"
	local bx = PlotData.TownBoulevardX
	local zMin, zMax = -310, 650
	local len = zMax - zMin
	local cz = (zMin + zMax) / 2

	makePart({
		Name = "MainAvenue",
		Size = Vector3.new(22, 0.5, len),
		Color = Color3.fromRGB(58, 61, 68),
		Material = Enum.Material.Asphalt,
		CFrame = CFrame.new(bx, 0.2, cz),
	}, blvd)
	for _, side in ipairs({ -11.5, 11.5 }) do
		makePart({
			Name = "Sidewalk",
			Size = Vector3.new(2.2, 0.62, len),
			Color = Color3.fromRGB(190, 186, 176),
			Material = Enum.Material.Concrete,
			CFrame = CFrame.new(bx + side, 0.26, cz),
		}, blvd)
	end
	for z = zMin + 12, zMax - 12, 20 do
		makePart({
			Name = "CenterDash",
			Size = Vector3.new(0.45, 0.05, 8),
			Color = Color3.fromRGB(235, 195, 55),
			CanCollide = false,
			CFrame = CFrame.new(bx, 0.48, z),
		}, blvd)
	end
	for z = zMin + 20, zMax - 20, 70 do
		makePart({
			Name = "StreetLampPost",
			Size = Vector3.new(0.4, 8, 0.4),
			Color = Color3.fromRGB(65, 68, 74),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(bx - 12.2, 4.2, z),
		}, blvd)
		makePart({
			Name = "StreetLampBulb",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.0, 1.0, 1.0),
			Color = Color3.fromRGB(255, 235, 165),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CFrame = CFrame.new(bx - 12.2, 8.5, z),
		}, blvd)
	end

	blvd.Parent = container
end

function PlotService.Init()
	if built then return end
	built = true

	local template = ServerStorage:FindFirstChild("PlotTemplate")
	local root = Workspace:FindFirstChild("Plots")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Plots"
		root.Parent = Workspace
	end

	-- Remove root-level Farm/Conveyors so Plot_1 owns the canonical copy without duplication
	local legacyFarm = Workspace:FindFirstChild("Farm")
	local legacyConv = Workspace:FindFirstChild("Conveyors")

	for _, def in ipairs(PlotData.Plots) do
		local pf = Instance.new("Folder")
		pf.Name = "Plot_" .. tostring(def.Index)
		pf:SetAttribute("PlotIndex", def.Index)
		pf:SetAttribute("ZOffset", def.ZOffset)
		pf.Parent = root

		local farmCopy, convCopy
		if def.Index == 1 and legacyFarm and legacyConv then
			farmCopy = legacyFarm
			convCopy = legacyConv
			farmCopy.Parent = pf
			convCopy.Parent = pf
		elseif template then
			farmCopy = template.Farm:Clone()
			convCopy = template.Conveyors:Clone()
			shiftDescendantsZ(farmCopy, def.ZOffset)
			shiftDescendantsZ(convCopy, def.ZOffset)
			farmCopy.Parent = pf
			convCopy.Parent = pf
		end

		local dyn = Instance.new("Folder")
		dyn.Name = "Dynamic"
		dyn.Parent = pf

		buildPlotWelcomeArea(pf, def)
		plotFolders[def.Index] = pf
	end

	buildTownBoulevard(root)
end

local function teleportToPlotSpawn(player, idx)
	local def = PlotData.Plots[idx]
	if not def then return end
	local char = player and player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		local sp = PlotData.LocalSpawn + Vector3.new(0, 0, def.ZOffset)
		hrp.CFrame = CFrame.new(sp) * CFrame.Angles(0, math.rad(-90), 0)
	end
end

function PlotService.ClaimPlot(player)
	PlotService.Init()
	if playerPlots[player] then return playerPlots[player] end

	local chosen = 1
	for _, def in ipairs(PlotData.Plots) do
		if plotOwners[def.Index] == nil then
			chosen = def.Index
			break
		end
	end

	plotOwners[chosen] = player
	playerPlots[player] = chosen
	local def = PlotData.Plots[chosen]
	player:SetAttribute("PlotIndex", chosen)
	player:SetAttribute("PlotZ", def.ZOffset)

	if signLabels[chosen] then
		signLabels[chosen].Text = "🏡 " .. player.DisplayName .. "'s Farm\n" .. def.Name
	end

	if charConns[player] then charConns[player]:Disconnect() end
	charConns[player] = player.CharacterAdded:Connect(function()
		task.wait(0.15)
		if playerPlots[player] == chosen then
			teleportToPlotSpawn(player, chosen)
		end
	end)
	if player.Character then
		task.defer(teleportToPlotSpawn, player, chosen)
	end

	return chosen
end

function PlotService.ReleasePlot(player)
	if charConns[player] then
		charConns[player]:Disconnect()
		charConns[player] = nil
	end
	local idx = playerPlots[player]
	if not idx then return end
	playerPlots[player] = nil
	if plotOwners[idx] == player then
		plotOwners[idx] = nil
		local def = PlotData.Plots[idx]
		if signLabels[idx] and def then
			signLabels[idx].Text = def.Name .. "\n[ AVAILABLE PLOT ]"
		end
		local pf = plotFolders[idx]
		local dyn = pf and pf:FindFirstChild("Dynamic")
		if dyn then dyn:ClearAllChildren() end
	end
end

function PlotService.GetPlotIndex(player)
	return playerPlots[player] or 1
end

function PlotService.GetPlotZ(player)
	local idx = playerPlots[player] or 1
	local def = PlotData.Plots[idx]
	return (def and def.ZOffset) or 0
end

function PlotService.GetPlotOffset(player)
	return Vector3.new(0, 0, PlotService.GetPlotZ(player))
end

function PlotService.GetPlotFolder(player)
	PlotService.Init()
	return plotFolders[PlotService.GetPlotIndex(player)]
end

function PlotService.GetDynamicFolder(player)
	local pf = PlotService.GetPlotFolder(player)
	return pf and pf:FindFirstChild("Dynamic") or Workspace
end

function PlotService.GetFarmFolder(player)
	local pf = PlotService.GetPlotFolder(player)
	return pf and pf:FindFirstChild("Farm")
end

function PlotService.GetConveyorsFolder(player)
	local pf = PlotService.GetPlotFolder(player)
	return pf and pf:FindFirstChild("Conveyors")
end

function PlotService.GetAllPlots()
	PlotService.Init()
	return plotFolders
end

return PlotService