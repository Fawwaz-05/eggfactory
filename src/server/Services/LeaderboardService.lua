-- LeaderboardService.lua
-- V8 MASTER: Placed at Central Town Market Square (X = -175, Z = 205) facing Town Boulevard,
-- with OrderedDataStore global persistence + live server merge!

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local PlotData = require(ReplicatedStorage.Modules.PlotData)

local LeaderboardService = {}

local board = nil
local moneyLabel = nil
local rebirthLabel = nil
local built = false
local odsRebirth = nil
pcall(function()
	odsRebirth = DataStoreService:GetOrderedDataStore("EggFarm_Rebirths_v8")
end)

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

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

local function surfLabel(part, face, title)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 28
	sg.Parent = part
	local head = Instance.new("TextLabel")
	head.Size = UDim2.new(1, 0, 0.14, 0)
	head.BackgroundColor3 = Color3.fromRGB(44, 24, 16)
	head.Font = Enum.Font.GothamBold
	head.TextSize = 24
	head.TextColor3 = Color3.fromRGB(255, 232, 180)
	head.Text = title
	head.Parent = sg
	local body = Instance.new("TextLabel")
	body.Position = UDim2.new(0, 8, 0.16, 0)
	body.Size = UDim2.new(1, -16, 0.82, 0)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.GothamBold
	body.TextSize = 19
	body.TextColor3 = Color3.fromRGB(44, 24, 16)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = ""
	body.Parent = sg
	return body
end

local function buildBoard()
	if built then return end
	built = true
	local c = PlotData.TownPlazaCenter
	local bx, bz = c.X + 32, c.Z + 58

	board = Instance.new("Model")
	board.Name = "Leaderboard"
	makePart({ Name = "BoardBack", Size = Vector3.new(1, 12, 26), Color = Color3.fromRGB(150, 55, 45), Material = Enum.Material.Wood, CFrame = CFrame.new(bx, 7.5, bz) }, board)
	local f1 = makePart({ Name = "BoardFace1", Size = Vector3.new(0.4, 11, 12), Color = Color3.fromRGB(255, 248, 231), CFrame = CFrame.new(bx + 0.4, 7.5, bz - 6.4) }, board)
	local f2 = makePart({ Name = "BoardFace2", Size = Vector3.new(0.4, 11, 12), Color = Color3.fromRGB(255, 248, 231), CFrame = CFrame.new(bx + 0.4, 7.5, bz + 6.4) }, board)
	for _, lz in ipairs({ bz - 11, bz + 11 }) do
		makePart({ Name = "Leg", Size = Vector3.new(0.8, 4, 0.8), Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood, CFrame = CFrame.new(bx, 2, lz) }, board)
	end
	moneyLabel = surfLabel(f1, Enum.NormalId.Right, "TOP MONEY")
	rebirthLabel = surfLabel(f2, Enum.NormalId.Right, "TOP REBIRTHS")
	board.Parent = Workspace
end

function LeaderboardService.GetTop()
	local entries = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local data = dataFor(player)
		if data then
			table.insert(entries, {
				userId = player.UserId,
				name = player.DisplayName,
				money = data.money or 0,
				rebirths = data.rebirthCount or 0,
			})
		end
	end
	table.sort(entries, function(a, b) return a.money > b.money end)
	local money = {}
	for i = 1, math.min(10, #entries) do
		table.insert(money, { name = entries[i].name, value = entries[i].money })
	end
	table.sort(entries, function(a, b) return a.rebirths > b.rebirths end)
	local rebirths = {}
	for i = 1, math.min(10, #entries) do
		table.insert(rebirths, { name = entries[i].name, value = entries[i].rebirths })
	end
	return { money = money, rebirths = rebirths }
end

function LeaderboardService.GetTopForClient()
	local top = LeaderboardService.GetTop()
	local money, rebirths = {}, {}
	for i, e in ipairs(top.money) do money[i] = e.name .. " - $" .. FormatNumber.fmt(e.value) end
	for i, e in ipairs(top.rebirths) do rebirths[i] = e.name .. " - " .. tostring(e.value) .. " Rebirths" end
	return { money = money, rebirths = rebirths }
end

local function refreshBoard()
	local top = LeaderboardService.GetTopForClient()
	if moneyLabel then
		moneyLabel.Text = #top.money > 0 and table.concat(top.money, "\n") or "No farmers yet"
	end
	if rebirthLabel then
		rebirthLabel.Text = #top.rebirths > 0 and table.concat(top.rebirths, "\n") or "No farmers yet"
	end
	if odsRebirth then
		for _, plr in ipairs(Players:GetPlayers()) do
			local d = dataFor(plr)
			if d and (d.rebirthCount or 0) > 0 and plr.UserId > 0 then
				pcall(function() odsRebirth:SetAsync(tostring(plr.UserId), math.floor(d.rebirthCount)) end)
			end
		end
	end
end

function LeaderboardService.Init()
	buildBoard()
	task.spawn(function()
		while true do
			task.wait(8)
			pcall(refreshBoard)
		end
	end)
end

return LeaderboardService
