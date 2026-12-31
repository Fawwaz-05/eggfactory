-- WorldEventService.lua
-- V8 MASTER: Dynamic World, Events, Contracts, Pests & Farm Vehicles!
--  #10 Wholesale Contract Board (3 live slots paying 3x Cash + Golden Yolks)
--  #11 Dynamic Market Surge Ticker (rotating 3-min market multipliers + 3D LED tower)
--  #12 Weather & Day/Night Farm Cycles (Sunny / Rain / Heatwave / Starry Night + 5x Moonlit Eggs)
--  #13 Sneaky Fox Pest Mini-Event + Loyal 3D Farm Guard Dog auto-defender
--  #18 Driveable Farm Quad ATV (smooth arcade VehicleSeat) + Giant Golden Prize Eggs!

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local FactoryData = require(ReplicatedStorage.Modules.FactoryData)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local PlotData = require(ReplicatedStorage.Modules.PlotData)
local PlotService = require(ServerScriptService.Services.PlotService)

local WorldEventService = {}

local started = false
local currentMarket = FactoryData.MarketEvents[1]
local marketEndsAt = os.clock() + FactoryData.MarketDuration
local currentWeather = FactoryData.WeatherTypes[1]
local weatherEndsAt = os.clock() + FactoryData.WeatherDuration

-- V9 Fun Kid-Friendly Mini-Events!
local FUN_EVENTS = {
	{ Id = "RainbowRain",  Title = "Rainbow Egg Rain!",   Desc = "Catch colorful sky eggs for bonus cash!", Duration = 35, Color = Color3.fromRGB(255, 110, 190) },
	{ Id = "LuckyBalloon", Title = "Lucky Egg Balloon!",  Desc = "POP the giant balloon for Cash + 1 Yolk!", Duration = 30, Color = Color3.fromRGB(255, 195, 55)  },
	{ Id = "PartyTime",    Title = "Party Speed Fever!",  Desc = "2x Lay Speed + 1.5x Coin Party!",         Duration = 40, Color = Color3.fromRGB(120, 220, 255) },
	{ Id = "StarShower",   Title = "Golden Star Shower!", Desc = "Catch star eggs for Cash + Hatch Eggs!",  Duration = 35, Color = Color3.fromRGB(190, 140, 255) },
}
local RAINBOW_COLORS = {
	Color3.fromRGB(255, 95, 120),
	Color3.fromRGB(255, 175, 55),
	Color3.fromRGB(255, 235, 75),
	Color3.fromRGB(85, 225, 125),
	Color3.fromRGB(75, 195, 255),
	Color3.fromRGB(185, 115, 255),
}
local activeFunEvent = nil
local funEventEndsAt = 0
local nextFunEventAt = os.clock() + 22
local funEventIdx = 0

local playerRuntime = {} -- [player] = { atvModel, atvSeat, foxModel, foxActive, dogModel, prizeEgg, balloonModel, balloonActive, skyEggs, nextFoxAt, nextPrizeAt }

local function dataFor(player)
	local AnimalService = require(ServerScriptService.Services.AnimalService)
	return AnimalService.playerData[player]
end

local function notify(player, kind, msg)
	local ok, EconomyService = pcall(function()
		return require(ServerScriptService.Services.EconomyService)
	end)
	if ok and EconomyService then
		EconomyService.Notify(player, kind, msg)
	end
end

local function addMoney(player, amount)
	local ok, EconomyService = pcall(function()
		return require(ServerScriptService.Services.EconomyService)
	end)
	if ok and EconomyService then
		EconomyService.AddMoney(player, amount)
	end
end

local function trackBonusProgress(player, xp, goldenCount, gems)
	pcall(function()
		local ProgressionService = require(ServerScriptService.Services.ProgressionService)
		if (xp or 0) > 0 then ProgressionService.AddXP(player, xp, false) end
		if (goldenCount or 0) > 0 then ProgressionService.RecordGoldenEgg(player, goldenCount) end
		if (gems or 0) > 0 then ProgressionService.AddGems(player, gems, true) end
	end)
end

local function currentEggBaseValue(player)
	local data = dataFor(player)
	if not data then return 10 end
	local highest = math.max(1, AnimalData.GetHighestOwnedLevel(data.owned, data.starred))
	return AnimalData.GetEggValue(highest, GameConfig.GetRebirthMultiplier(data.rebirthCount))
end

local function makePart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do p[k] = v end
	if parent then p.Parent = parent end
	return p
end

-- ===== #11 Dynamic Market Surge & #12 Weather / Day-Night =====

function WorldEventService.GetMarketMultiplier(animalType, transportKind)
	local ev = currentMarket
	if not ev then return 1 end
	if ev.Transport then
		return (ev.Transport == transportKind) and ev.Mult or 1
	end
	if ev.Types and next(ev.Types) ~= nil then
		return (animalType and ev.Types[animalType]) and ev.Mult or 1
	end
	return ev.Mult or 1
end

function WorldEventService.GetPartyMoneyMultiplier()
	if activeFunEvent and activeFunEvent.Id == "PartyTime" and os.clock() < funEventEndsAt then
		return 1.5
	end
	return 1
end

function WorldEventService.GetWeatherLayMultiplier(animalType)
	local mult = 1
	local w = currentWeather
	if w then
		if w.BoostTypes and next(w.BoostTypes) ~= nil then
			mult = (animalType and w.BoostTypes[animalType]) and w.LayMult or 1
		else
			mult = w.LayMult or 1
		end
	end
	if activeFunEvent and activeFunEvent.Id == "PartyTime" and os.clock() < funEventEndsAt then
		mult *= 2.0
	end
	return mult
end

function WorldEventService.RollMoonlitEgg(_player)
	local w = currentWeather
	if not w or (w.MoonlitChance or 0) <= 0 then return false end
	return math.random() < w.MoonlitChance
end

local function applyWeatherLighting(w)
	local targetClock = w.Clock or 12
	local bright = 2.2
	local ambient = Color3.fromRGB(138, 145, 155)
	if w.Id == "Rainstorm" then
		bright = 1.45
		ambient = Color3.fromRGB(105, 120, 140)
	elseif w.Id == "Heatwave" then
		bright = 2.75
		ambient = Color3.fromRGB(175, 145, 115)
	elseif w.Id == "StarryNight" then
		bright = 0.85
		ambient = Color3.fromRGB(75, 85, 130)
	end
	TweenService:Create(Lighting, TweenInfo.new(3.0, Enum.EasingStyle.Sine), {
		ClockTime = targetClock,
		Brightness = bright,
		OutdoorAmbient = ambient,
	}):Play()
end

local function updateTownTicker()
	local ok, SideAreaService = pcall(function()
		return require(ServerScriptService.Services.SideAreaService)
	end)
	if ok and SideAreaService and SideAreaService.SetMarketTickerText then
		SideAreaService.SetMarketTickerText(
			"📈 " .. currentMarket.Emoji .. " " .. currentMarket.Title .. "\n" .. currentMarket.Desc
			.. "\n" .. currentWeather.Emoji .. " " .. currentWeather.Name
		)
	end
end

-- ===== #10 Wholesale Contract Board =====

local function makeContractEntry(templateIdx)
	local list = FactoryData.Contracts
	local def = list[((templateIdx - 1) % #list) + 1]
	return {
		id = def.Id,
		progress = 0,
	}
end

local function ensureContracts(player)
	local data = dataFor(player)
	if not data then return nil end
	if type(data.contracts) ~= "table" or #data.contracts < 3 then
		data.contracts = {
			makeContractEntry(1),
			makeContractEntry(3),
			makeContractEntry(5),
		}
	end
	return data.contracts
end

function WorldEventService.TrackContract(player, stat, delta)
	local slots = ensureContracts(player)
	if not slots then return end
	delta = math.max(1, tonumber(delta) or 1)
	for _, entry in ipairs(slots) do
		for _, def in ipairs(FactoryData.Contracts) do
			if def.Id == entry.id and def.Stat == stat then
				entry.progress = math.min(def.Target, (tonumber(entry.progress) or 0) + delta)
			end
		end
	end
end

function WorldEventService.HandleContractAction(player, action, slotIndex)
	local data = dataFor(player)
	local slots = ensureContracts(player)
	if not data or not slots then return false, "No data" end
	local idx = math.clamp(math.floor(tonumber(slotIndex) or 1), 1, 3)
	local entry = slots[idx]
	if not entry then return false, "Invalid slot" end

	local def = nil
	for _, d in ipairs(FactoryData.Contracts) do
		if d.Id == entry.id then def = d break end
	end
	if not def then
		slots[idx] = makeContractEntry(math.random(#FactoryData.Contracts))
		return false, "Refreshed contract"
	end

	if action == "claim" then
		if (tonumber(entry.progress) or 0) < def.Target then
			return false, "Contract not complete yet"
		end
		local cash = math.floor(currentEggBaseValue(player) * def.CashMult + 7500)
		local yolks = def.Yolks or 1
		addMoney(player, cash)
		data.goldenYolks = (tonumber(data.goldenYolks) or 0) + yolks
		trackBonusProgress(player, 65, yolks, 20)
		slots[idx] = makeContractEntry(math.random(#FactoryData.Contracts))
		notify(player, "quest", def.Emoji .. " Contract fulfilled! +$" .. FormatNumber.fmt(cash) .. " & +" .. yolks .. " Golden Yolk!")
		return true, cash
	elseif action == "reroll" then
		slots[idx] = makeContractEntry(math.random(#FactoryData.Contracts))
		return true
	end
	return false, "Invalid contract action"
end

-- ===== #13 Fox Pest Mini-Event & Loyal 3D Guard Dog =====

local function buildFoxModel(pos)
	local m = Instance.new("Model")
	m.Name = "SneakyFox"
	local root = makePart({ Name = "Root", Size = Vector3.new(2.2, 1.4, 3.0), Transparency = 1, CFrame = CFrame.new(pos) }, m)
	m.PrimaryPart = root
	local ORANGE = Color3.fromRGB(225, 105, 35)
	makePart({ Name = "Body", Size = Vector3.new(1.2, 1.0, 2.2), Color = ORANGE, CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0)) }, m)
	makePart({ Name = "Head", Size = Vector3.new(1.0, 0.9, 1.1), Color = ORANGE, CFrame = CFrame.new(pos + Vector3.new(0, 1.35, -1.3)) }, m)
	makePart({ Name = "Snout", Size = Vector3.new(0.55, 0.45, 0.7), Color = Color3.fromRGB(245, 240, 232), CFrame = CFrame.new(pos + Vector3.new(0, 1.2, -1.95)) }, m)
	for _, s in ipairs({ -0.32, 0.32 }) do
		makePart({ Name = "Ear", Size = Vector3.new(0.28, 0.45, 0.2), Color = Color3.fromRGB(45, 35, 30), CFrame = CFrame.new(pos + Vector3.new(s, 1.95, -1.2)) }, m)
	end
	makePart({ Name = "Tail", Size = Vector3.new(0.65, 0.65, 1.5), Color = ORANGE, CFrame = CFrame.new(pos + Vector3.new(0, 0.95, 1.6)) }, m)
	makePart({ Name = "TailTip", Size = Vector3.new(0.6, 0.6, 0.55), Color = Color3.fromRGB(250, 248, 244), CFrame = CFrame.new(pos + Vector3.new(0, 0.95, 2.45)) }, m)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 170, 0, 36)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.AlwaysOnTop = true
	bb.Parent = root
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundColor3 = Color3.fromRGB(220, 55, 45)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.Text = "🦊 EGG THIEF! CHASE!"
	lbl.Parent = bb
	Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 8)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Sneaky Fox"
	prompt.ActionText = "Chase Off (+Reward!)"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	return m, prompt
end

local function buildGuardDogModel(pos)
	local m = Instance.new("Model")
	m.Name = "FarmGuardDog"
	local root = makePart({ Name = "Root", Size = Vector3.new(0.6, 0.2, 0.6), Transparency = 1, CFrame = CFrame.new(pos) }, m)
	m.PrimaryPart = root
	local TAN = Color3.fromRGB(195, 145, 85)
	local DARK = Color3.fromRGB(70, 50, 35)
	makePart({ Name = "Body", Size = Vector3.new(1.3, 1.15, 2.4), Color = TAN, CFrame = CFrame.new(pos + Vector3.new(0, 1.05, 0)) }, m)
	makePart({ Name = "Saddle", Size = Vector3.new(1.34, 0.6, 1.2), Color = DARK, CFrame = CFrame.new(pos + Vector3.new(0, 1.25, 0.1)) }, m)
	makePart({ Name = "Head", Size = Vector3.new(1.1, 1.05, 1.15), Color = TAN, CFrame = CFrame.new(pos + Vector3.new(0, 1.65, -1.35)) }, m)
	makePart({ Name = "Collar", Size = Vector3.new(1.16, 0.25, 1.18), Color = Color3.fromRGB(220, 45, 45), CFrame = CFrame.new(pos + Vector3.new(0, 1.25, -1.05)) }, m)
	for _, xs in ipairs({ -0.45, 0.45 }) do
		for _, zs in ipairs({ -0.8, 0.8 }) do
			makePart({ Name = "Leg", Size = Vector3.new(0.28, 0.75, 0.28), Color = TAN, CFrame = CFrame.new(pos + Vector3.new(xs, 0.38, zs)) }, m)
		end
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 145, 0, 28)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 120
	bb.Parent = root
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.fromRGB(255, 235, 150)
	lbl.TextStrokeTransparency = 0.2
	lbl.Text = "🐕 Loyal Guard Dog"
	lbl.Parent = bb
	return m
end

function WorldEventService.EnsureGuardDog(player)
	local rt = playerRuntime[player]
	local data = dataFor(player)
	if not rt or not data or not data.guardDog then return end
	if rt.dogModel and rt.dogModel.Parent then return end
	local zOff = PlotService.GetPlotZ(player)
	local startPos = Vector3.new(18, 0.1, 24 + zOff)
	rt.dogModel = buildGuardDogModel(startPos)
	rt.dogModel.Parent = PlotService.GetDynamicFolder(player)
	rt.dogTarget = Vector3.new(45, 0.1, 30 + zOff)
end

function WorldEventService.ChaseFox(player, byDog)
	local rt = playerRuntime[player]
	if not rt or not rt.foxActive then return false, "No fox right now" end
	rt.foxActive = false
	if rt.foxModel and rt.foxModel.Parent then
		rt.foxModel:Destroy()
	end
	rt.foxModel = nil
	local reward = math.floor(currentEggBaseValue(player) * 320 + 2500)
	addMoney(player, reward)
	trackBonusProgress(player, 35, 0, 8)
	local msg = byDog
		and ("🐕 Guard Dog chased off the Sneaky Fox! +$" .. FormatNumber.fmt(reward))
		or ("🦊 You chased off the Sneaky Fox! +$" .. FormatNumber.fmt(reward))
	notify(player, "daily", msg)
	return true, reward
end

local function spawnFoxVisit(player)
	local rt = playerRuntime[player]
	local data = dataFor(player)
	if not rt or not data or rt.foxActive then return end
	local zOff = PlotService.GetPlotZ(player)
	local pos = Vector3.new(22, 0.1, 22 + zOff)
	local fox, prompt = buildFoxModel(pos)
	fox.Parent = PlotService.GetDynamicFolder(player)
	rt.foxModel = fox
	rt.foxActive = true
	rt.foxExpiresAt = os.clock() + 22
	prompt.Triggered:Connect(function(plr)
		if plr == player then
			WorldEventService.ChaseFox(player, false)
		end
	end)
	notify(player, "error", "🦊 A Sneaky Fox is near your belt! Click 'CHASE FOX' or touch it!")

	if data.guardDog then
		WorldEventService.EnsureGuardDog(player)
		task.delay(2.5, function()
			if playerRuntime[player] == rt and rt.foxActive then
				WorldEventService.ChaseFox(player, true)
			end
		end)
	end
end

-- ===== #18 Driveable Farm Quad ATV + Giant Golden Prize Egg =====

local function buildATVPad(player)
	local dyn = PlotService.GetDynamicFolder(player)
	local zOff = PlotService.GetPlotZ(player)
	local padPos = PlotData.LocalATVPad + Vector3.new(0, 0, zOff)

	local m = Instance.new("Model")
	m.Name = "ATVGaragePad"
	local base = makePart({
		Name = "Pad",
		Size = Vector3.new(11, 0.35, 9),
		Color = Color3.fromRGB(62, 66, 74),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		CFrame = CFrame.new(padPos.X, 0.18, padPos.Z),
	}, m)
	makePart({
		Name = "Stripe",
		Size = Vector3.new(10.2, 0.06, 8.2),
		Color = Color3.fromRGB(240, 185, 45),
		CFrame = CFrame.new(padPos.X, 0.37, padPos.Z),
	}, m)
	local post = makePart({
		Name = "SummonPost",
		Size = Vector3.new(1.0, 3.6, 1.0),
		Color = Color3.fromRGB(235, 145, 35),
		Material = Enum.Material.Metal,
		CanCollide = true,
		CFrame = CFrame.new(padPos.X - 4.4, 1.9, padPos.Z - 3.4),
	}, m)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Farm Quad ATV"
	prompt.ActionText = "Spawn & Drive ATV"
	prompt.HoldDuration = 0.1
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = post
	prompt.Triggered:Connect(function(plr)
		if plr == player then
			WorldEventService.SpawnATV(player, false)
		end
	end)
	m.Parent = dyn
end

function WorldEventService.SpawnATV(player, nearPlayer)
	local rt = playerRuntime[player]
	if not rt then return false, "Not ready" end
	if rt.atvModel and rt.atvModel.Parent then
		rt.atvModel:Destroy()
	end

	local zOff = PlotService.GetPlotZ(player)
	local spawnPos = PlotData.LocalATVPad + Vector3.new(0, 1.0, zOff)
	if nearPlayer and player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
		local hrp = player.Character.HumanoidRootPart
		spawnPos = Vector3.new(hrp.Position.X + 5, 1.35, hrp.Position.Z)
	end

	local m = Instance.new("Model")
	m.Name = "FarmATV_" .. player.Name

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.2, 0.7, 2.4)
	seat.Color = Color3.fromRGB(40, 42, 48)
	seat.Material = Enum.Material.SmoothPlastic
	seat.MaxSpeed = 60
	seat.Torque = 2000
	seat.TurnSpeed = 2.2
	seat.HeadsUpDisplay = false
	seat.Anchored = true
	seat.CanCollide = true
	seat.CFrame = CFrame.new(spawnPos.X, 1.55, spawnPos.Z) * CFrame.Angles(0, math.rad(-90), 0)
	seat.Parent = m
	m.PrimaryPart = seat

	local function wp(props)
		local p = makePart(props, m)
		p.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = seat
		w.Part1 = p
		w.Parent = p
		return p
	end

	local RED_BODY = Color3.fromRGB(215, 58, 46)
	wp({ Name = "Chassis", Size = Vector3.new(3.4, 0.85, 5.4), Color = RED_BODY, Material = Enum.Material.Metal, CFrame = seat.CFrame * CFrame.new(0, -0.35, 0) })
	wp({ Name = "FrontHood", Size = Vector3.new(3.0, 0.9, 1.8), Color = RED_BODY, Material = Enum.Material.Metal, CFrame = seat.CFrame * CFrame.new(0, 0.2, -1.9) })
	wp({ Name = "RearRack", Size = Vector3.new(3.2, 0.35, 1.6), Color = Color3.fromRGB(58, 62, 70), Material = Enum.Material.Metal, CFrame = seat.CFrame * CFrame.new(0, 0.3, 2.0) })
	wp({ Name = "Handlebar", Size = Vector3.new(2.8, 0.22, 0.22), Color = Color3.fromRGB(35, 38, 42), CFrame = seat.CFrame * CFrame.new(0, 1.05, -1.25) })
	for _, xs in ipairs({ -1.0, 1.0 }) do
		wp({ Name = "Headlight", Size = Vector3.new(0.55, 0.35, 0.16), Color = Color3.fromRGB(255, 245, 185), Material = Enum.Material.Neon, CFrame = seat.CFrame * CFrame.new(xs, 0.25, -2.82) })
	end
	for _, xs in ipairs({ -1.85, 1.85 }) do
		for _, zs in ipairs({ -1.8, 1.8 }) do
			wp({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.85, 1.85, 1.85),
				Color = Color3.fromRGB(26, 28, 32),
				CFrame = seat.CFrame * CFrame.new(xs, -0.62, zs),
			})
		end
	end

	m.Parent = PlotService.GetDynamicFolder(player)
	rt.atvModel = m
	rt.atvSeat = seat
	rt.atvYaw = math.rad(-90)
	rt.atvSpeed = 0

	-- Auto-seat player if summoned via HUD button!
	if nearPlayer and player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function() seat:Sit(hum) end)
		end
	end
	return true
end

local function spawnGoldenPrizeEgg(player)
	local rt = playerRuntime[player]
	if not rt or (rt.prizeEgg and rt.prizeEgg.Parent) then return end
	local zOff = PlotService.GetPlotZ(player)
	local rx = 90 + math.random(0, 550)
	local pos = Vector3.new(rx, 2.3, 49.5 + zOff)

	local egg = makePart({
		Name = "GiantPrizeEgg",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4.2, 5.0, 4.2),
		Color = Color3.fromRGB(255, 212, 55),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(pos),
	}, PlotService.GetDynamicFolder(player))

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 200, 0, 40)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 300
	bb.Parent = egg
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundColor3 = Color3.fromRGB(245, 165, 25)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.Text = "🏆 GIANT PRIZE EGG! COLLECT!"
	lbl.Parent = bb
	Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 8)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Giant Golden Prize Egg"
	prompt.ActionText = "Collect Jackpot!"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.Parent = egg

	local claimed = false
	local function collect()
		if claimed then return end
		claimed = true
		if egg.Parent then egg:Destroy() end
		rt.prizeEgg = nil
		local jackpot = math.floor(currentEggBaseValue(player) * 850 + 10000)
		addMoney(player, jackpot)
		trackBonusProgress(player, 60, 2, 15)
		notify(player, "payout", "🏆 PRIZE EGG JACKPOT +$" .. FormatNumber.fmt(jackpot) .. "!")
	end
	prompt.Triggered:Connect(function(plr)
		if plr == player then collect() end
	end)
	rt.prizeEgg = egg
	rt.prizeCollect = collect
	notify(player, "daily", "🏆 A Giant Golden Prize Egg appeared on your farm road! Hop on your ATV to grab it!")
end

-- ===== V9 Kid-Friendly Fun Events (Rainbow Rain / Lucky Balloon / Party / Star Shower) =====

local function clearPlayerSkyEggs(rt)
	if not rt or not rt.skyEggs then return end
	for _, e in ipairs(rt.skyEggs) do
		if e and e.part and e.part.Parent then e.part:Destroy() end
	end
	rt.skyEggs = {}
end

function WorldEventService.PopBalloon(player)
	local rt = playerRuntime[player]
	local data = dataFor(player)
	if not rt or not rt.balloonActive or not data then return false, "No balloon right now!" end
	rt.balloonActive = false
	if rt.balloonModel and rt.balloonModel.Parent then
		rt.balloonModel:Destroy()
	end
	rt.balloonModel = nil
	local reward = math.floor(currentEggBaseValue(player) * 420 + 4000)
	addMoney(player, reward)
	data.goldenYolks = math.floor(tonumber(data.goldenYolks) or 0) + 1
	trackBonusProgress(player, 55, 1, 15)
	notify(player, "payout", "POP!! +$" .. FormatNumber.fmt(reward) .. " & +1 Golden Yolk!")
	return true, reward
end

local function spawnBalloonForPlayer(player)
	local rt = playerRuntime[player]
	if not rt or rt.balloonActive then return end
	local zOff = PlotService.GetPlotZ(player)
	local pos = Vector3.new(28 + math.random(0, 60), 11, 30 + zOff)

	local m = Instance.new("Model")
	m.Name = "LuckyBalloon"
	local body = makePart({
		Name = "Balloon",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(9, 10.5, 9),
		Color = Color3.fromRGB(255, 115, 185),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(pos),
	}, m)
	m.PrimaryPart = body
	makePart({
		Name = "Band",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 9.2, 9.2),
		Color = Color3.fromRGB(255, 215, 65),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
	}, m)
	makePart({
		Name = "String",
		Size = Vector3.new(0.2, 8, 0.2),
		Color = Color3.fromRGB(245, 245, 250),
		CFrame = CFrame.new(pos + Vector3.new(0, -8.5, 0)),
	}, m)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 175, 0, 38)
	bb.StudsOffset = Vector3.new(0, 6.8, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 240
	bb.Parent = body
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundColor3 = Color3.fromRGB(255, 95, 165)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 16
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.Text = "POP ME! (+1 Yolk)"
	lbl.Parent = bb
	Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 10)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Lucky Egg Balloon"
	prompt.ActionText = "POP! (+Cash & Yolk)"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 26
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	prompt.Triggered:Connect(function(plr)
		if plr == player then WorldEventService.PopBalloon(player) end
	end)

	m.Parent = PlotService.GetDynamicFolder(player)
	rt.balloonModel = m
	rt.balloonActive = true
	rt.balloonBasePos = pos
end

local function spawnSkyEggsForPlayer(player, isStar)
	local rt = playerRuntime[player]
	if not rt then return end
	clearPlayerSkyEggs(rt)
	rt.skyEggs = {}
	local zOff = PlotService.GetPlotZ(player)
	local dyn = PlotService.GetDynamicFolder(player)
	local count = isStar and 6 or 9

	for i = 1, count do
		local x = -15 + math.random(0, 190)
		local z = 24 + math.random(0, 36) + zOff
		local col = isStar and Color3.fromRGB(210, 155, 255) or RAINBOW_COLORS[((i - 1) % #RAINBOW_COLORS) + 1]
		local part = makePart({
			Name = isStar and "StarSkyEgg" or "RainbowSkyEgg",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3.0, 3.6, 3.0),
			Color = col,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(x, 22 + math.random(0, 12), z),
		}, dyn)
		TweenService:Create(part, TweenInfo.new(1.4 + math.random() * 0.8, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
			Position = Vector3.new(x, 2.0, z),
		}):Play()

		local collected = false
		local function grab()
			if collected then return end
			collected = true
			if part.Parent then part:Destroy() end
			local bonus = math.floor(currentEggBaseValue(player) * (isStar and 140 or 95) + 1200)
			addMoney(player, bonus)
			trackBonusProgress(player, 20, 1, isStar and 5 or 3)
			if isStar then
				local d = dataFor(player)
				if d then d.hatchProgress = (tonumber(d.hatchProgress) or 0) + 2 end
				notify(player, "rebirth", "Star Egg! +$" .. FormatNumber.fmt(bonus) .. " & +2 Hatch!")
			else
				notify(player, "daily", "Rainbow Egg! +$" .. FormatNumber.fmt(bonus))
			end
		end

		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = isStar and "Star Egg" or "Rainbow Egg"
		prompt.ActionText = "Catch!"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		prompt.Triggered:Connect(function(plr)
			if plr == player then grab() end
		end)

		table.insert(rt.skyEggs, { part = part, grab = grab })
	end
end

function WorldEventService.CatchSkyEgg(player)
	local rt = playerRuntime[player]
	if not rt or not rt.skyEggs then return false, "No sky eggs left!" end
	for i = #rt.skyEggs, 1, -1 do
		local entry = rt.skyEggs[i]
		if entry and entry.part and entry.part.Parent then
			table.remove(rt.skyEggs, i)
			entry.grab()
			return true
		end
	end
	return false, "All caught!"
end

local function startFunEvent(evDef)
	activeFunEvent = evDef
	funEventEndsAt = os.clock() + evDef.Duration
	for plr, rt in pairs(playerRuntime) do
		if evDef.Id == "RainbowRain" then
			spawnSkyEggsForPlayer(plr, false)
		elseif evDef.Id == "StarShower" then
			spawnSkyEggsForPlayer(plr, true)
		elseif evDef.Id == "LuckyBalloon" then
			spawnBalloonForPlayer(plr)
		end
		notify(plr, "daily", "EVENT! " .. evDef.Title .. " - " .. evDef.Desc)
	end
end

function WorldEventService.HandleVehicleAction(player, action)
	if action == "spawnATV" then
		return WorldEventService.SpawnATV(player, true)
	elseif action == "chaseFox" then
		return WorldEventService.ChaseFox(player, false)
	elseif action == "popBalloon" then
		return WorldEventService.PopBalloon(player)
	elseif action == "catchSkyEgg" then
		return WorldEventService.CatchSkyEgg(player)
	end
	return false, "Invalid action"
end

function WorldEventService.GetSnapshot(player)
	local slots = ensureContracts(player) or {}
	local baseVal = currentEggBaseValue(player)
	local contractOut = {}
	for i, entry in ipairs(slots) do
		local def = FactoryData.Contracts[1]
		for _, d in ipairs(FactoryData.Contracts) do
			if d.Id == entry.id then def = d break end
		end
		table.insert(contractOut, {
			slot = i,
			id = def.Id,
			client = def.Client,
			emoji = def.Emoji,
			desc = def.Desc,
			progress = math.min(def.Target, tonumber(entry.progress) or 0),
			target = def.Target,
			cash = math.floor(baseVal * def.CashMult + 7500),
			yolks = def.Yolks or 1,
		})
	end
	local rt = playerRuntime[player]
	local skyRemaining = 0
	if rt and rt.skyEggs then
		for _, e in ipairs(rt.skyEggs) do
			if e and e.part and e.part.Parent then skyRemaining += 1 end
		end
	end
	local funInfo = nil
	if activeFunEvent and os.clock() < funEventEndsAt then
		funInfo = {
			id = activeFunEvent.Id,
			title = activeFunEvent.Title,
			desc = activeFunEvent.Desc,
			timeLeft = math.max(0, math.floor(funEventEndsAt - os.clock())),
			skyEggsLeft = skyRemaining,
		}
	end
	return {
		market = {
			id = currentMarket.Id,
			title = currentMarket.Title,
			emoji = currentMarket.Emoji,
			desc = currentMarket.Desc,
			mult = currentMarket.Mult,
			timeLeft = math.max(0, math.floor(marketEndsAt - os.clock())),
		},
		weather = {
			id = currentWeather.Id,
			name = currentWeather.Name,
			emoji = currentWeather.Emoji,
			desc = currentWeather.Desc,
			timeLeft = math.max(0, math.floor(weatherEndsAt - os.clock())),
		},
		funEvent = funInfo,
		nextFunEventIn = math.max(0, math.floor(nextFunEventAt - os.clock())),
		balloonActive = (rt and rt.balloonActive == true) or false,
		skyEggsLeft = skyRemaining,
		contracts = contractOut,
		foxActive = (rt and rt.foxActive == true) or false,
		prizeEggActive = (rt and rt.prizeEgg ~= nil and rt.prizeEgg.Parent ~= nil) or false,
	}
end

-- ===== Lifecycle & Shared Heartbeat =====

function WorldEventService.InitPlayer(player)
	WorldEventService.UnloadPlayer(player)
	local now = os.clock()
	playerRuntime[player] = {
		nextFoxAt = now + math.random(FactoryData.FoxInterval[1], FactoryData.FoxInterval[2]),
		nextPrizeAt = now + 55,
	}
	ensureContracts(player)
	buildATVPad(player)
	WorldEventService.SpawnATV(player, false)
	WorldEventService.EnsureGuardDog(player)
end

function WorldEventService.UnloadPlayer(player)
	local rt = playerRuntime[player]
	if rt then
		if rt.atvModel and rt.atvModel.Parent then rt.atvModel:Destroy() end
		if rt.foxModel and rt.foxModel.Parent then rt.foxModel:Destroy() end
		if rt.dogModel and rt.dogModel.Parent then rt.dogModel:Destroy() end
		if rt.prizeEgg and rt.prizeEgg.Parent then rt.prizeEgg:Destroy() end
		if rt.balloonModel and rt.balloonModel.Parent then rt.balloonModel:Destroy() end
		clearPlayerSkyEggs(rt)
	end
	playerRuntime[player] = nil
end

function WorldEventService.Init()
	if started then return end
	started = true
	applyWeatherLighting(currentWeather)
	updateTownTicker()

	-- Smooth arcade ATV driving + Guard Dog patrol + Prize Egg auto-pickup when driving near!
	RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.08)
		for player, rt in pairs(playerRuntime) do
			-- 1. Arcade VehicleSeat ATV physics (zero flipping, buttery smooth at 58 studs/s!)
			local seat = rt.atvSeat
			if seat and seat.Parent then
				local throttle = seat.ThrottleFloat or 0
				local steer = seat.SteerFloat or 0
				local targetSpeed = throttle * 58
				local accel = (math.abs(targetSpeed) > math.abs(rt.atvSpeed or 0)) and 6.5 or 9.5
				rt.atvSpeed = (rt.atvSpeed or 0) + (targetSpeed - (rt.atvSpeed or 0)) * math.min(1, dt * accel)
				if math.abs(rt.atvSpeed) > 0.35 then
					local turnDir = (rt.atvSpeed >= 0) and 1 or -1
					rt.atvYaw = (rt.atvYaw or 0) - steer * turnDir * 2.3 * dt
					local cf = CFrame.new(seat.Position) * CFrame.Angles(0, rt.atvYaw, 0)
					local nextPos = seat.Position + cf.LookVector * (rt.atvSpeed * dt)
					nextPos = Vector3.new(
						math.clamp(nextPos.X, -250, 995),
						1.55,
						math.clamp(nextPos.Z, -350, 665)
					)
					seat.CFrame = CFrame.new(nextPos) * CFrame.Angles(0, rt.atvYaw, 0)
				end
				-- Auto-collect Giant Golden Prize Egg when driving ATV within 10 studs!
				if rt.prizeEgg and rt.prizeEgg.Parent and rt.prizeCollect then
					if (seat.Position - rt.prizeEgg.Position).Magnitude <= 10.5 then
						rt.prizeCollect()
					end
				end
				-- Auto-catch Rainbow / Star Sky Eggs when driving ATV near!
				if rt.skyEggs then
					for i = #rt.skyEggs, 1, -1 do
						local e = rt.skyEggs[i]
						if e and e.part and e.part.Parent and (seat.Position - e.part.Position).Magnitude <= 10 then
							table.remove(rt.skyEggs, i)
							e.grab()
						end
					end
				end
			end

			-- Gently bob Lucky Balloon above plot
			if rt.balloonActive and rt.balloonModel and rt.balloonModel.Parent and rt.balloonBasePos then
				local bob = math.sin(os.clock() * 2.2) * 1.4
				local drift = math.cos(os.clock() * 0.7) * 8.0
				local bPos = rt.balloonBasePos + Vector3.new(drift, bob, 0)
				rt.balloonModel:PivotTo(CFrame.new(bPos))
			end

			-- 2. Guard Dog patrol on plot
			if rt.dogModel and rt.dogModel.Parent then
				local pos = rt.dogModel:GetPivot().Position
				local target = (rt.foxActive and rt.foxModel and rt.foxModel.Parent and rt.foxModel:GetPivot().Position) or rt.dogTarget
				if target then
					local to = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
					if to.Magnitude < 0.8 then
						local zOff = PlotService.GetPlotZ(player)
						rt.dogTarget = Vector3.new(10 + math.random(0, 140), 0.1, 18 + math.random(0, 22) + zOff)
					else
						local spd = rt.foxActive and 18 or 7
						local dir = to.Unit
						local np = Vector3.new(pos.X + dir.X * math.min(to.Magnitude, spd * dt), 0.1, pos.Z + dir.Z * math.min(to.Magnitude, spd * dt))
						rt.dogModel:PivotTo(CFrame.new(np) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0))
					end
				end
			end
		end
	end)

	-- Periodic Market Surge, Weather, Fox & Prize Egg scheduler
	task.spawn(function()
		local mIdx = 1
		local wIdx = 1
		while true do
			task.wait(2)
			local now = os.clock()
			-- V9 Fun Events scheduler (Rainbow Rain, Lucky Balloon, Party Speed, Star Shower)
			if activeFunEvent and now >= funEventEndsAt then
				activeFunEvent = nil
				nextFunEventAt = now + 55
				for _, rt in pairs(playerRuntime) do
					if rt.balloonActive and rt.balloonModel and rt.balloonModel.Parent then
						rt.balloonModel:Destroy()
					end
					rt.balloonActive = false
					rt.balloonModel = nil
					clearPlayerSkyEggs(rt)
				end
			elseif (not activeFunEvent) and now >= nextFunEventAt then
				funEventIdx = (funEventIdx % #FUN_EVENTS) + 1
				startFunEvent(FUN_EVENTS[funEventIdx])
			end

			if now >= marketEndsAt then
				mIdx = (mIdx % #FactoryData.MarketEvents) + 1
				currentMarket = FactoryData.MarketEvents[mIdx]
				marketEndsAt = now + FactoryData.MarketDuration
				updateTownTicker()
				for _, plr in ipairs(Players:GetPlayers()) do
					notify(plr, "daily", "📈 MARKET SURGE: " .. currentMarket.Emoji .. " " .. currentMarket.Title .. " (" .. currentMarket.Desc .. ")")
				end
			end
			if now >= weatherEndsAt then
				wIdx = (wIdx % #FactoryData.WeatherTypes) + 1
				currentWeather = FactoryData.WeatherTypes[wIdx]
				weatherEndsAt = now + FactoryData.WeatherDuration
				applyWeatherLighting(currentWeather)
				updateTownTicker()
				for _, plr in ipairs(Players:GetPlayers()) do
					notify(plr, "daily", currentWeather.Emoji .. " Weather changed: " .. currentWeather.Name .. " (" .. currentWeather.Desc .. ")")
				end
			end

			for player, rt in pairs(playerRuntime) do
				if rt.foxActive and now >= (rt.foxExpiresAt or 0) then
					rt.foxActive = false
					if rt.foxModel and rt.foxModel.Parent then rt.foxModel:Destroy() end
					rt.foxModel = nil
					local okC, ConveyorService = pcall(function()
						return require(ServerScriptService.Services.ConveyorService)
					end)
					local stolen = (okC and ConveyorService and ConveyorService.StealQueuedEggs(player, 2)) or 0
					if stolen > 0 then
						notify(player, "error", "🦊 The Sneaky Fox stole " .. stolen .. " queued egg(s)! Adopt a Guard Dog in Factory!")
					end
				elseif not rt.foxActive and now >= (rt.nextFoxAt or 0) then
					rt.nextFoxAt = now + math.random(FactoryData.FoxInterval[1], FactoryData.FoxInterval[2])
					spawnFoxVisit(player)
				end

				if (not rt.prizeEgg or not rt.prizeEgg.Parent) and now >= (rt.nextPrizeAt or 0) then
					rt.nextPrizeAt = now + 115
					spawnGoldenPrizeEgg(player)
				end
			end
		end
	end)
end

return WorldEventService