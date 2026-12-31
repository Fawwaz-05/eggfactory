-- RoamingAnimalService.lua
-- V8 FIX: every roaming animal's Body now sits properly elevated on its legs
-- (feet at Y=0 on top of the grass, zero buried bodies, zero floating Cow patches!),
-- positioned in scenic pastures clear of plot roads & tracks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local RoamingData = require(ReplicatedStorage.Modules.RoamingData)

local RoamingAnimalService = {}

local animals = {}
local started = false

local SCENIC_SPAWNS = {
	{ Type = "Chicken", Anchor = Vector3.new(-80, 0, -75),  Radius = 22, Count = 3 },
	{ Type = "Duck",    Anchor = Vector3.new(90, 0, -85),   Radius = 22, Count = 2 },
	{ Type = "Rabbit",  Anchor = Vector3.new(210, 0, -90),  Radius = 24, Count = 3 },
	{ Type = "Sheep",   Anchor = Vector3.new(-185, 0, -35), Radius = 24, Count = 3 },
	{ Type = "Cow",     Anchor = Vector3.new(330, 0, -95),  Radius = 25, Count = 3 },
}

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
	p.Parent = parent
	return p
end

local function makeGroundedRoot(m)
	local root = makePart({
		Name = "Root",
		Size = Vector3.new(0.4, 0.1, 0.4),
		Transparency = 1,
		CFrame = CFrame.new(0, 0.05, 0),
	}, m)
	m.PrimaryPart = root
	return root
end

local VISUALS = {}

VISUALS.Chicken = function()
	local m = Instance.new("Model")
	local root = makeGroundedRoot(m)
	makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 0.9, 1.3), Color = Color3.fromRGB(248, 246, 238), CFrame = CFrame.new(0, 0.75, 0) }, m)
	makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.55, 0.55, 0.55), Color = Color3.fromRGB(248, 246, 238), CFrame = CFrame.new(0, 1.25, -0.62) }, m)
	makePart({ Name = "Comb", Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.25, 0.28), Color = Color3.fromRGB(220, 45, 45), CFrame = CFrame.new(0, 1.56, -0.62) }, m)
	makePart({ Name = "Beak", Size = Vector3.new(0.18, 0.14, 0.32), Color = Color3.fromRGB(235, 150, 40), CFrame = CFrame.new(0, 1.22, -0.95) }, m)
	makePart({ Name = "Tail", Size = Vector3.new(0.22, 0.45, 0.45), Color = Color3.fromRGB(230, 225, 215), CFrame = CFrame.new(0, 0.98, 0.68) * CFrame.Angles(math.rad(25), 0, 0) }, m)
	for _, e in ipairs({ -0.24, 0.24 }) do
		makePart({ Name = "Leg", Size = Vector3.new(0.1, 0.4, 0.1), Color = Color3.fromRGB(235, 150, 40), CFrame = CFrame.new(e, 0.2, 0) }, m)
	end
	return m, root
end

VISUALS.Duck = function()
	local m = Instance.new("Model")
	local root = makeGroundedRoot(m)
	makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 0.85, 1.5), Color = Color3.fromRGB(250, 250, 250), CFrame = CFrame.new(0, 0.72, 0) }, m)
	makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6), Color = Color3.fromRGB(55, 130, 70), CFrame = CFrame.new(0, 1.22, -0.78) }, m)
	makePart({ Name = "Bill", Size = Vector3.new(0.35, 0.12, 0.4), Color = Color3.fromRGB(235, 150, 40), CFrame = CFrame.new(0, 1.15, -1.18) }, m)
	for _, e in ipairs({ -0.28, 0.28 }) do
		makePart({ Name = "Leg", Size = Vector3.new(0.12, 0.36, 0.12), Color = Color3.fromRGB(235, 150, 40), CFrame = CFrame.new(e, 0.18, 0) }, m)
	end
	return m, root
end

VISUALS.Rabbit = function()
	local m = Instance.new("Model")
	local root = makeGroundedRoot(m)
	makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(0.8, 0.7, 1.0), Color = Color3.fromRGB(215, 210, 200), CFrame = CFrame.new(0, 0.42, 0) }, m)
	makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), Color = Color3.fromRGB(215, 210, 200), CFrame = CFrame.new(0, 0.75, -0.55) }, m)
	for _, e in ipairs({ -0.14, 0.14 }) do
		makePart({ Name = "Ear", Size = Vector3.new(0.14, 0.52, 0.08), Color = Color3.fromRGB(230, 205, 205), CFrame = CFrame.new(e, 1.16, -0.55) * CFrame.Angles(0, 0, math.rad(-8 * (e < 0 and 1 or -1))) }, m)
	end
	makePart({ Name = "Tail", Shape = Enum.PartType.Ball, Size = Vector3.new(0.26, 0.26, 0.26), Color = Color3.fromRGB(248, 246, 242), CFrame = CFrame.new(0, 0.48, 0.55) }, m)
	return m, root
end

VISUALS.Sheep = function()
	local m = Instance.new("Model")
	local root = makeGroundedRoot(m)
	makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.25, 2.05), Color = Color3.fromRGB(242, 240, 234), CFrame = CFrame.new(0, 1.18, 0) }, m)
	makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.62, 0.62, 0.72), Color = Color3.fromRGB(60, 55, 50), CFrame = CFrame.new(0, 1.38, -1.15) }, m)
	for _, e in ipairs({ -0.48, 0.48 }) do
		for _, z in ipairs({ -0.58, 0.58 }) do
			makePart({ Name = "Leg", Size = Vector3.new(0.18, 0.72, 0.18), Color = Color3.fromRGB(60, 55, 50), CFrame = CFrame.new(e, 0.36, z) }, m)
		end
	end
	return m, root
end

VISUALS.Cow = function()
	local m = Instance.new("Model")
	local root = makeGroundedRoot(m)
	makePart({ Name = "Body", Size = Vector3.new(1.5, 1.3, 2.4), Color = Color3.fromRGB(245, 243, 238), CFrame = CFrame.new(0, 1.45, 0) }, m)
	makePart({ Name = "Patch", Size = Vector3.new(1.54, 0.65, 0.95), Color = Color3.fromRGB(50, 45, 42), CFrame = CFrame.new(0, 1.62, 0.18) }, m)
	makePart({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.82, 0.78, 0.85), Color = Color3.fromRGB(245, 243, 238), CFrame = CFrame.new(0, 1.75, -1.42) }, m)
	makePart({ Name = "Muzzle", Shape = Enum.PartType.Ball, Size = Vector3.new(0.52, 0.36, 0.42), Color = Color3.fromRGB(235, 180, 170), CFrame = CFrame.new(0, 1.56, -1.82) }, m)
	for _, e in ipairs({ -0.22, 0.22 }) do
		makePart({ Name = "Horn", Size = Vector3.new(0.14, 0.32, 0.14), Color = Color3.fromRGB(220, 213, 200), CFrame = CFrame.new(e, 2.18, -1.42) }, m)
	end
	for _, e in ipairs({ -0.52, 0.52 }) do
		for _, z in ipairs({ -0.82, 0.82 }) do
			makePart({ Name = "Leg", Size = Vector3.new(0.22, 0.85, 0.22), Color = Color3.fromRGB(60, 55, 50), CFrame = CFrame.new(e, 0.425, z) }, m)
		end
	end
	return m, root
end

local function pickWaypoint(a)
	local ang = math.random() * math.pi * 2
	local r = math.random() * a.Radius
	return Vector3.new(a.Anchor.X + math.cos(ang) * r, 0.05, a.Anchor.Z + math.sin(ang) * r)
end

local function setVisible(a, visible)
	if a.visible == visible then return end
	a.visible = visible
	for _, p in ipairs(a.model:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			if visible then
				p.Transparency = a.origT[p] or 0
			else
				if a.origT[p] == nil then a.origT[p] = p.Transparency end
				p.Transparency = 1
			end
		end
	end
end

function RoamingAnimalService.Init()
	if started then return end
	started = true

	local container = Workspace:FindFirstChild("RoamingAnimals")
	if not container then
		container = Instance.new("Folder")
		container.Name = "RoamingAnimals"
		container.Parent = Workspace
	end

	for _, spawn in ipairs(SCENIC_SPAWNS) do
		local builder = VISUALS[spawn.Type] or VISUALS.Chicken
		for _ = 1, spawn.Count do
			local model = builder()
			model.Name = "Roaming_" .. spawn.Type
			local start = pickWaypoint(spawn)
			model:PivotTo(CFrame.new(start))
			model.Parent = container
			table.insert(animals, {
				model = model,
				anchor = { Anchor = spawn.Anchor, Radius = spawn.Radius },
				target = pickWaypoint(spawn),
				speed = math.random(RoamingData.WalkSpeed[1], RoamingData.WalkSpeed[2]),
				visible = true,
				origT = {},
			})
		end
	end

	RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		for _, a in ipairs(animals) do
			if a.model.Parent then
				local pos = a.model:GetPivot().Position
				local to = Vector3.new(a.target.X - pos.X, 0, a.target.Z - pos.Z)
				local dist = to.Magnitude
				if dist < 0.5 then
					a.target = pickWaypoint(a.anchor)
				else
					local step = math.min(a.speed * dt, dist)
					local dir = to.Unit
					local newPos = Vector3.new(pos.X + dir.X * step, 0.05, pos.Z + dir.Z * step)
					local yaw = math.atan2(-dir.X, -dir.Z)
					a.model:PivotTo(CFrame.new(newPos) * CFrame.Angles(0, yaw, 0))
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			local list = Players:GetPlayers()
			for _, a in ipairs(animals) do
				if a.model.Parent then
					local pos = a.model:GetPivot().Position
					local near = false
					for _, plr in ipairs(list) do
						local ch = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
						if ch and (ch.Position - pos).Magnitude <= 140 then
							near = true
							break
						end
					end
					setVisible(a, near)
				end
			end
		end
	end)
end

return RoamingAnimalService
