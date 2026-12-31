-- PlayfulDecorController.client.lua
-- V10: Brings the playful landscape to life (purely visual, client-side):
--   * Windmill pinwheel petals spin around the hub
--   * Hot-air balloons gently bob and sway
--   * Fluffy clouds drift slowly across the sky
--   * Pastel butterflies flutter above the lobby and farm flowers
-- Reads "HomeCFrame" attributes saved on the decor so streaming or late
-- replication can never misplace anything. Decor stays anchored + non-colliding.

local RunService = game:GetService("RunService")

local decor = workspace:WaitForChild("PlayfulDecor", 30)
if not decor then return end

local skyUpdaters = {} -- [model] = function(dt, t)
local flutterers = {}
local seenBugs = {}

-- 1. Windmill -----------------------------------------------------------------
local blades, bladesBase, bladesAngle

local function trySetupWindmill()
	if blades then return end
	local lobby = decor:FindFirstChild("LobbyDecor")
	local wm = lobby and lobby:FindFirstChild("ToyWindmill")
	local b = wm and wm:FindFirstChild("Blades")
	if not b then return end
	local home = b:GetAttribute("HomeCFrame")
	if typeof(home) ~= "CFrame" then
		local pivot = b:FindFirstChild("BladePivot")
		home = pivot and pivot.CFrame or b:GetPivot()
	end
	bladesBase = home
	bladesAngle = 0
	blades = b
end

-- 2. Sky ----------------------------------------------------------------------
local function trySetupSky()
	local sky = decor:FindFirstChild("SkyDecor")
	if not sky then return end
	for _, m in ipairs(sky:GetChildren()) do
		if m:IsA("Model") and skyUpdaters[m] == nil and (m.Name == "SkyBalloon" or m.Name == "SkyCloud") then
			local home = m:GetAttribute("HomeCFrame")
			if typeof(home) ~= "CFrame" then home = m:GetPivot() end
			local n = 0
			for _ in pairs(skyUpdaters) do n += 1 end
			n += 1
			if m.Name == "SkyBalloon" then
				local phase = n * 1.7
				local bob = 2.0 + (n % 3) * 0.5
				local drift = 2.5 + (n % 2) * 1.5
				local period = 7.5 + (n % 4) * 1.3
				skyUpdaters[m] = function(dt, t)
					local w = (2 * math.pi) / period
					m:PivotTo(home + Vector3.new(
						math.sin(t * w * 0.45 + phase * 1.4) * drift,
						math.sin(t * w + phase) * bob,
						math.cos(t * w * 0.37 + phase * 0.6) * drift * 0.8
					))
				end
			else
				local phase = n * 1.13
				local range = 34 + (n % 4) * 8
				local period = 70 + (n % 5) * 16
				skyUpdaters[m] = function(dt, t)
					local w = (2 * math.pi) / period
					m:PivotTo(home + Vector3.new(
						math.sin(t * w + phase) * range,
						math.sin(t * w * 2.2 + phase) * 0.9,
						math.cos(t * w * 0.6 + phase) * range * 0.35
					))
				end
			end
		end
	end
end

-- 3. Butterflies ----------------------------------------------------------------
local function trySetupButterflies()
	local bugs = decor:FindFirstChild("Butterflies")
	if not bugs then return end
	for _, model in ipairs(bugs:GetChildren()) do
		if model:IsA("Model") and not seenBugs[model] then
			local body = model:FindFirstChild("Body")
			local wUR = model:FindFirstChild("WingUpperR")
			local wUL = model:FindFirstChild("WingUpperL")
			local wLR = model:FindFirstChild("WingLowerR")
			local wLL = model:FindFirstChild("WingLowerL")
			if body and wUR and wUL and wLR and wLL then
				seenBugs[model] = true
				local home = body:GetAttribute("HomeCFrame")
				local origin = typeof(home) == "CFrame" and home.Position or body.CFrame.Position
				local i = #flutterers + 1
				table.insert(flutterers, {
					body = body, wUR = wUR, wUL = wUL, wLR = wLR, wLL = wLL,
					origin = origin,
					phase = i * 1.37,
					radiusX = 3.6 + (i % 4) * 0.8,
					radiusZ = 3.1 + (i % 3) * 0.9,
					speed = 0.52 + (i % 5) * 0.055,
					flapSpeed = 10.5 + (i % 4) * 0.9,
					height = 0.85 + (i % 3) * 0.3,
				})
			end
		end
	end
end

local function updateButterflies(t)
	for _, b in ipairs(flutterers) do
		local p = b.phase
		local s = b.speed
		local ox = math.sin(t * s + p) * b.radiusX + math.sin(t * s * 2.3 + p * 2) * 0.55
		local oz = math.cos(t * s * 0.83 + p * 1.6) * b.radiusZ
		local oy = math.sin(t * s * 2.1 + p) * b.height + math.sin(t * s * 5.3 + p) * 0.2
		local dx = math.cos(t * s + p) * b.radiusX * s
		local dz = -math.sin(t * s * 0.83 + p * 1.6) * b.radiusZ * s * 0.83
		local yaw = math.atan2(dx, dz)
		local roll = math.sin(t * s * 1.4 + p) * 0.2
		local pitch = math.sin(t * s * 2.4 + p) * 0.08 - 0.1
		local rootCF = CFrame.new(b.origin + Vector3.new(ox, oy, oz)) * CFrame.Angles(pitch, yaw, roll)

		local flap = 0.72 + 0.42 * math.sin(t * b.flapSpeed + p) -- always a visible V
		local lowFlap = flap * 0.8

		b.body.CFrame = rootCF
		b.wUR.CFrame = rootCF * CFrame.new(0.25, 0.08, -0.08) * CFrame.Angles(0, 0, flap) * CFrame.new(0.57, 0, 0)
		b.wUL.CFrame = rootCF * CFrame.new(-0.25, 0.08, -0.08) * CFrame.Angles(0, 0, -flap) * CFrame.new(-0.57, 0, 0)
		b.wLR.CFrame = rootCF * CFrame.new(0.20, 0.05, 0.52) * CFrame.Angles(0, 0, lowFlap) * CFrame.new(0.42, 0, 0)
		b.wLL.CFrame = rootCF * CFrame.new(-0.20, 0.05, 0.52) * CFrame.Angles(0, 0, -lowFlap) * CFrame.new(-0.42, 0, 0)
	end
end

trySetupWindmill()
trySetupSky()
trySetupButterflies()

local t = 0
local refreshTimer = 0

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	t += dt
	refreshTimer += dt

	-- re-scan once a second so late-streamed decor still wakes up
	if refreshTimer >= 1 then
		refreshTimer = 0
		trySetupWindmill()
		trySetupSky()
		trySetupButterflies()
	end

	if blades then
		bladesAngle = (bladesAngle + dt * 1.05) % (2 * math.pi) -- about 6s per turn
		blades:PivotTo(bladesBase * CFrame.Angles(bladesAngle, 0, 0))
	end

	for m, fn in pairs(skyUpdaters) do
		if m.Parent then
			fn(dt, t)
		else
			skyUpdaters[m] = nil
		end
	end

	if #flutterers > 0 then
		updateButterflies(t)
	end
end)
