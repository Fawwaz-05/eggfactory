-- AnimalBuilder.lua
-- V7 MESH: animals clone from AI-generated mesh templates in ServerStorage.AnimalTemplates.
-- Templates are normalized: feet at local Y=0, centered at XZ origin, facing -Z.
-- Each clone is uniformly scaled, then rigged with Motor6D joints
-- (BodyJoint/HeadJoint/WingLJoint/WingRJoint/LegLJoint/LegRJoint) so AnimalService's
-- walking, pecking, wing-flapping and egg-laying animations keep working unchanged.
-- Legacy part-based builders remain as a fallback when a template is missing.
-- Models are built facing -Z in local space; AnimalService faces them +Z (opposite the conveyor).

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalData = require(ReplicatedStorage.Modules.AnimalData)

local AnimalBuilder = {}

-- V7: clamp uniform scale so late-game giants stay a reasonable size inside their pens
local MAX_SCALE = {
	Chicken = 1.6, Duck = 1.6, Crocodile = 2.6, Dinosaur = 3.5,
	Dragon = 3.5, Turtle = 3.0, Eagle = 3.5, Python = 3.5,
}

local CHICKEN_SOUNDS = {
	"rbxassetid://77584650945481",
	"rbxassetid://88279026957024",
	"rbxassetid://101833869886488",
}

local tierIndex = {}
local counts = {}
for _, entry in ipairs(AnimalData.Levels) do
	counts[entry.Type] = (counts[entry.Type] or 0) + 1
	tierIndex[entry.Level] = counts[entry.Type]
end

-- ======================= shared helpers =======================

local function weldParts(p0, p1)
	local w = Instance.new("WeldConstraint")
	w.Part0 = p0
	w.Part1 = p1
	w.Parent = p1
	return w
end

local function linkJoint(name, p0, p1, pivotWorldCF)
	local m6 = Instance.new("Motor6D")
	m6.Name = name
	m6.Part0 = p0
	m6.Part1 = p1
	m6.C0 = p0.CFrame:ToObjectSpace(pivotWorldCF)
	m6.C1 = p1.CFrame:ToObjectSpace(pivotWorldCF)
	m6.Parent = p1
	return m6
end

-- ======================= V7 mesh template route =======================

-- Classify a generated mesh model's parts by name keywords into the legacy rig roles.
local function classifyParts(model)
	local body, head, wingL, wingR
	local limbParts = {}
	local extra = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local n = d.Name:lower()
			if n:find("body", 1, true) then
				body = d
			elseif n:find("head", 1, true) then
				head = d
			elseif n:find("wing", 1, true) then
				if n:find("left", 1, true) then
					wingL = d
				elseif n:find("right", 1, true) then
					wingR = d
				else
					table.insert(extra, d)
				end
			elseif n:find("leg", 1, true) or n:find("talon", 1, true) or n:find("flipper", 1, true) then
				table.insert(limbParts, d)
			else
				table.insert(extra, d)
			end
		end
	end
	-- one walk joint per side: prefer front legs, then plain legs;
	-- back legs, flippers and talons weld to the body instead
	local legL, legR
	for _, d in ipairs(limbParts) do
		local n = d.Name:lower()
		local isFoot = n:find("flipper", 1, true) ~= nil or n:find("talon", 1, true) ~= nil
		local isBack = n:find("back", 1, true) ~= nil
		if not isFoot then
			local isFront = n:find("front", 1, true) ~= nil
			local isLeft = n:find("left", 1, true) ~= nil
			local isRight = n:find("right", 1, true) ~= nil
			if isLeft and (isFront or (legL == nil and not isBack)) then legL = d end
			if isRight and (isFront or (legR == nil and not isBack)) then legR = d end
		end
	end
	for _, d in ipairs(limbParts) do
		if d ~= legL and d ~= legR then
			table.insert(extra, d)
		end
	end
	return { body = body, head = head, wingL = wingL, wingR = wingR, legL = legL, legR = legR, extra = extra }
end

local function buildFromTemplate(level, info, s, template)
	local m = template:Clone()
	m.Name = (info.Name:gsub("%s+", "")) .. "_L" .. level

	-- uniform scale around the template pivot
	local P = m:GetPivot()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local rel = P:ToObjectSpace(d.CFrame)
			d.CFrame = P * (CFrame.new(rel.Position * s) * rel.Rotation)
			d.Size = d.Size * s
		end
	end

	-- re-ground: feet at local Y = 0, centered at XZ origin
	local bbCF, bbSize = m:GetBoundingBox()
	local delta = Vector3.new(-bbCF.Position.X, -(bbCF.Position.Y - bbSize.Y * 0.5), -bbCF.Position.Z)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = d.CFrame + delta
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end

	-- Root sits at ground level (Y=0.1) so PivotTo places feet flush on pen floor
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.5, 0.2, 0.5)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CFrame = CFrame.new(0, 0.1, 0)
	root.Parent = m
	m.PrimaryPart = root

	local parts = classifyParts(m)
	local body = parts.body
	if not body then
		m:Destroy()
		return nil
	end

	linkJoint("BodyJoint", root, body, body.CFrame)
	for _, p in ipairs(parts.extra) do
		weldParts(body, p)
	end
	if parts.head then
		local neck = body.Position:Lerp(parts.head.Position, 0.45)
		linkJoint("HeadJoint", body, parts.head, CFrame.new(neck))
	end
	if parts.wingL then
		linkJoint("WingLJoint", body, parts.wingL, CFrame.new(body.Position:Lerp(parts.wingL.Position, 0.3)))
	end
	if parts.wingR then
		linkJoint("WingRJoint", body, parts.wingR, CFrame.new(body.Position:Lerp(parts.wingR.Position, 0.3)))
	end
	if parts.legL then
		linkJoint("LegLJoint", root, parts.legL, CFrame.new(parts.legL.Position + Vector3.new(0, parts.legL.Size.Y * 0.45, 0)))
	end
	if parts.legR then
		linkJoint("LegRJoint", root, parts.legR, CFrame.new(parts.legR.Position + Vector3.new(0, parts.legR.Size.Y * 0.45, 0)))
	end

	if info.Type == "Chicken" then
		local sound = Instance.new("Sound")
		sound.Name = "CluckSound"
		sound.SoundId = CHICKEN_SOUNDS[math.random(#CHICKEN_SOUNDS)]
		sound.Volume = 0.38
		sound.RollOffMinDistance = 8
		sound.RollOffMaxDistance = 55
		sound.Parent = body
	end

	return m
end

-- ======================= legacy part-based fallback =======================

local TYPE_BASE = {
	Chicken   = { Body = Color3.fromRGB(248, 246, 238), Legs = Color3.fromRGB(240, 165, 40) },
	Duck      = { Body = Color3.fromRGB(250, 250, 250), Legs = Color3.fromRGB(235, 150, 40) },
	Crocodile = { Body = Color3.fromRGB(70, 110, 60),   Legs = Color3.fromRGB(60, 95, 55) },
	Dinosaur  = { Body = Color3.fromRGB(140, 120, 90),  Legs = Color3.fromRGB(120, 100, 75) },
	Dragon    = { Body = Color3.fromRGB(120, 30, 35),   Legs = Color3.fromRGB(90, 25, 30) },
	Turtle    = { Body = Color3.fromRGB(90, 160, 120),  Legs = Color3.fromRGB(120, 180, 140) },
	Eagle     = { Body = Color3.fromRGB(110, 85, 60),   Legs = Color3.fromRGB(220, 160, 60) },
	Python    = { Body = Color3.fromRGB(160, 190, 90),  Legs = Color3.fromRGB(140, 170, 80) },
}

local function makePart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do p[k] = v end
	return p
end

local function add(model, props, offset, angles)
	local p = makePart(props)
	local cf = CFrame.new(offset)
	if angles then cf = cf * angles end
	p.CFrame = cf
	p.Parent = model
	return p
end

local function addWedge(model, props, offset, angles)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do w[k] = v end
	local cf = CFrame.new(offset)
	if angles then cf = cf * angles end
	w.CFrame = cf
	w.Parent = model
	return w
end

local BUILDERS = {}

BUILDERS.Chicken = function(m, s, accent)
	local base = TYPE_BASE.Chicken
	local body = add(m, { Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(1.55, 1.35, 2.05) * s, Color = base.Body }, Vector3.new(0, 1.05 * s, 0.05 * s))
	local chest = add(m, { Name = "Chest", Shape = Enum.PartType.Ball, Size = Vector3.new(1.25, 1.1, 1.15) * s, Color = base.Body }, Vector3.new(0, 1.2 * s, -0.55 * s))
	local neck = add(m, { Name = "Neck", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.55, 0.72, 0.72) * s, Color = base.Body }, Vector3.new(0, 1.65 * s, -0.78 * s), CFrame.Angles(0, 0, math.rad(90)))

	local head = add(m, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.88, 0.88, 0.92) * s, Color = base.Body }, Vector3.new(0, 2.02 * s, -0.88 * s))
	local beakTop = addWedge(m, { Name = "BeakTop", Size = Vector3.new(0.28, 0.22, 0.48) * s, Color = base.Legs }, Vector3.new(0, 2.02 * s, -1.45 * s))
	local beakBot = add(m, { Name = "BeakBottom", Size = Vector3.new(0.24, 0.08, 0.36) * s, Color = Color3.fromRGB(220, 140, 30) }, Vector3.new(0, 1.88 * s, -1.38 * s))

	local combColor = Color3.fromRGB(220, 45, 45)
	local c1 = add(m, { Name = "Comb1", Shape = Enum.PartType.Ball, Size = Vector3.new(0.18, 0.32, 0.26) * s, Color = combColor }, Vector3.new(0, 2.52 * s, -0.72 * s))
	local c2 = add(m, { Name = "Comb2", Shape = Enum.PartType.Ball, Size = Vector3.new(0.18, 0.38, 0.26) * s, Color = combColor }, Vector3.new(0, 2.56 * s, -0.9 * s))
	local c3 = add(m, { Name = "Comb3", Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.28, 0.22) * s, Color = combColor }, Vector3.new(0, 2.48 * s, -1.06 * s))
	local wattle = add(m, { Name = "Wattle", Shape = Enum.PartType.Ball, Size = Vector3.new(0.2, 0.24, 0.18) * s, Color = combColor }, Vector3.new(0, 1.74 * s, -1.24 * s))

	local headAttachments = { beakTop, beakBot, c1, c2, c3, wattle }
	for _, xSign in ipairs({ -1, 1 }) do
		local eye = add(m, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.16, 0.14) * s, Color = Color3.fromRGB(20, 20, 22) }, Vector3.new(xSign * 0.35 * s, 2.1 * s, -1.2 * s))
		local shine = add(m, { Name = "EyeShine", Shape = Enum.PartType.Ball, Size = Vector3.new(0.06, 0.06, 0.06) * s, Color = Color3.fromRGB(255, 255, 255) }, Vector3.new(xSign * 0.37 * s, 2.13 * s, -1.25 * s))
		table.insert(headAttachments, eye)
		table.insert(headAttachments, shine)
	end

	local wingL = add(m, { Name = "WingL", Shape = Enum.PartType.Ball, Size = Vector3.new(0.28, 0.78, 1.15) * s, Color = accent }, Vector3.new(-0.78 * s, 1.1 * s, 0.1 * s), CFrame.Angles(math.rad(-10), 0, math.rad(-14)))
	local wingR = add(m, { Name = "WingR", Shape = Enum.PartType.Ball, Size = Vector3.new(0.28, 0.78, 1.15) * s, Color = accent }, Vector3.new( 0.78 * s, 1.1 * s, 0.1 * s), CFrame.Angles(math.rad(-10), 0, math.rad(14)))

	local tc = addWedge(m, { Name = "TailCenter", Size = Vector3.new(0.32, 0.9, 0.7) * s, Color = accent }, Vector3.new(0, 1.55 * s, 1.1 * s), CFrame.Angles(math.rad(-20), math.pi, 0))
	local tl = addWedge(m, { Name = "TailLeft", Size = Vector3.new(0.24, 0.78, 0.55) * s, Color = accent }, Vector3.new(-0.26 * s, 1.48 * s, 1.05 * s), CFrame.Angles(math.rad(-18), math.pi + 0.22, 0))
	local tr = addWedge(m, { Name = "TailRight", Size = Vector3.new(0.24, 0.78, 0.55) * s, Color = accent }, Vector3.new(0.26 * s, 1.48 * s, 1.05 * s), CFrame.Angles(math.rad(-18), math.pi - 0.22, 0))

	local legL = add(m, { Name = "LegL", Size = Vector3.new(0.14, 0.55, 0.14) * s, Color = base.Legs }, Vector3.new(-0.36 * s, 0.32 * s, 0.05 * s))
	local footL = add(m, { Name = "FootL", Size = Vector3.new(0.34, 0.1, 0.44) * s, Color = base.Legs }, Vector3.new(-0.36 * s, 0.05 * s, -0.06 * s))
	local legR = add(m, { Name = "LegR", Size = Vector3.new(0.14, 0.55, 0.14) * s, Color = base.Legs }, Vector3.new( 0.36 * s, 0.32 * s, 0.05 * s))
	local footR = add(m, { Name = "FootR", Size = Vector3.new(0.34, 0.1, 0.44) * s, Color = base.Legs }, Vector3.new( 0.36 * s, 0.05 * s, -0.06 * s))

	local sound = Instance.new("Sound")
	sound.Name = "CluckSound"
	sound.SoundId = CHICKEN_SOUNDS[math.random(#CHICKEN_SOUNDS)]
	sound.Volume = 0.38
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = 55
	sound.Parent = body

	return {
		body = body,
		bodyAttachments = { chest, neck, tc, tl, tr },
		head = head,
		headAttachments = headAttachments,
		headPivot = CFrame.new(0, 1.75 * s, -0.82 * s),
		wingL = wingL,
		wingLPivot = CFrame.new(-0.72 * s, 1.32 * s, 0.05 * s),
		wingR = wingR,
		wingRPivot = CFrame.new( 0.72 * s, 1.32 * s, 0.05 * s),
		legL = legL,
		legLAttachments = { footL },
		legLPivot = CFrame.new(-0.36 * s, 0.58 * s, 0.05 * s),
		legR = legR,
		legRAttachments = { footR },
		legRPivot = CFrame.new( 0.36 * s, 0.58 * s, 0.05 * s),
	}
end

BUILDERS.Duck = function(m, s, accent)
	local base = TYPE_BASE.Duck
	local body = add(m, { Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(1.9, 1.5, 2.5) * s, Color = base.Body }, Vector3.new(0, 1.05 * s, 0))
	local head = add(m, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.95, 0.95, 0.95) * s, Color = Color3.fromRGB(55, 130, 70) }, Vector3.new(0, 1.98 * s, -1.0 * s))
	local bill = add(m, { Size = Vector3.new(0.55, 0.16, 0.65) * s, Color = base.Legs }, Vector3.new(0, 1.86 * s, -1.62 * s))
	local headAtt = { bill }
	local wingL = add(m, { Name = "WingL", Shape = Enum.PartType.Ball, Size = Vector3.new(0.28, 0.75, 1.2) * s, Color = accent }, Vector3.new(-0.92 * s, 1.15 * s, 0.1 * s))
	local wingR = add(m, { Name = "WingR", Shape = Enum.PartType.Ball, Size = Vector3.new(0.28, 0.75, 1.2) * s, Color = accent }, Vector3.new( 0.92 * s, 1.15 * s, 0.1 * s))
	local legL = add(m, { Name = "LegL", Size = Vector3.new(0.18, 0.6, 0.18) * s, Color = base.Legs }, Vector3.new(-0.48 * s, 0.35 * s, 0.15 * s))
	local footL = add(m, { Name = "FootL", Size = Vector3.new(0.45, 0.1, 0.5) * s, Color = base.Legs }, Vector3.new(-0.48 * s, 0.05 * s, 0.02 * s))
	local legR = add(m, { Name = "LegR", Size = Vector3.new(0.18, 0.6, 0.18) * s, Color = base.Legs }, Vector3.new( 0.48 * s, 0.35 * s, 0.15 * s))
	local footR = add(m, { Name = "FootR", Size = Vector3.new(0.45, 0.1, 0.5) * s, Color = base.Legs }, Vector3.new( 0.48 * s, 0.05 * s, 0.02 * s))
	for _, xSign in ipairs({ -1, 1 }) do
		table.insert(headAtt, add(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.15, 0.15, 0.15) * s, Color = Color3.fromRGB(25, 25, 25) }, Vector3.new(xSign * 0.33 * s, 2.08 * s, -1.35 * s)))
	end
	local tail = addWedge(m, { Size = Vector3.new(0.8, 0.6, 0.5) * s, Color = accent }, Vector3.new(0, 1.32 * s, 1.35 * s), CFrame.Angles(0, math.pi, 0))
	return {
		body = body,
		bodyAttachments = { tail },
		head = head,
		headAttachments = headAtt,
		headPivot = CFrame.new(0, 1.65 * s, -0.95 * s),
		wingL = wingL, wingLPivot = CFrame.new(-0.85 * s, 1.3 * s, 0.1 * s),
		wingR = wingR, wingRPivot = CFrame.new( 0.85 * s, 1.3 * s, 0.1 * s),
		legL = legL, legLAttachments = { footL }, legLPivot = CFrame.new(-0.48 * s, 0.62 * s, 0.15 * s),
		legR = legR, legRAttachments = { footR }, legRPivot = CFrame.new( 0.48 * s, 0.62 * s, 0.15 * s),
	}
end

BUILDERS.Crocodile = function(m, s, accent)
	local base = TYPE_BASE.Crocodile
	local body = add(m, { Name = "Body", Size = Vector3.new(1.8, 1.0, 3.2) * s, Color = base.Body }, Vector3.new(0, 0.85 * s, 0.5 * s))
	local att = {
		add(m, { Size = Vector3.new(1.2, 0.55, 1.7) * s, Color = base.Body }, Vector3.new(0, 0.8 * s, -1.9 * s)),
		add(m, { Size = Vector3.new(0.2, 0.2, 0.25) * s, Color = base.Legs }, Vector3.new(-0.35 * s, 1.12 * s, -2.6 * s)),
		add(m, { Size = Vector3.new(0.2, 0.2, 0.25) * s, Color = base.Legs }, Vector3.new(0.35 * s, 1.12 * s, -2.6 * s)),
		add(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.28, 0.28, 0.28) * s, Color = Color3.fromRGB(240, 240, 210) }, Vector3.new(-0.45 * s, 1.25 * s, -1.3 * s)),
		add(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.28, 0.28, 0.28) * s, Color = Color3.fromRGB(240, 240, 210) }, Vector3.new(0.45 * s, 1.25 * s, -1.3 * s)),
		add(m, { Size = Vector3.new(1.4, 0.7, 1.6) * s, Color = base.Body }, Vector3.new(0, 0.8 * s, 2.7 * s)),
		add(m, { Size = Vector3.new(0.9, 0.45, 1.4) * s, Color = base.Body }, Vector3.new(0, 0.75 * s, 4.1 * s)),
	}
	for _, pos in ipairs({ Vector3.new(-0.95 * s, 0.28 * s, -0.9 * s), Vector3.new(0.95 * s, 0.28 * s, -0.9 * s), Vector3.new(-0.95 * s, 0.28 * s, 1.6 * s), Vector3.new(0.95 * s, 0.28 * s, 1.6 * s) }) do
		table.insert(att, add(m, { Size = Vector3.new(0.45, 0.55, 0.55) * s, Color = base.Legs }, pos))
	end
	for _, z in ipairs({ 0.1 * s, 0.9 * s, 1.7 * s }) do
		table.insert(att, add(m, { Size = Vector3.new(0.25, 0.35, 0.5) * s, Color = accent }, Vector3.new(0, 1.4 * s, z)))
	end
	return { body = body, bodyAttachments = att }
end

BUILDERS.Dinosaur = function(m, s, accent)
	local base = TYPE_BASE.Dinosaur
	local body = add(m, { Name = "Body", Size = Vector3.new(1.6, 1.4, 2.8) * s, Color = base.Body }, Vector3.new(0, 1.6 * s, 0.4 * s))
	local att = {
		add(m, { Size = Vector3.new(0.7, 1.3, 0.7) * s, Color = base.Body }, Vector3.new(0, 2.5 * s, -0.8 * s)),
		add(m, { Size = Vector3.new(0.85, 0.7, 1.5) * s, Color = base.Body }, Vector3.new(0, 3.1 * s, -1.5 * s)),
		add(m, { Size = Vector3.new(0.7, 0.3, 1.1) * s, Color = base.Legs }, Vector3.new(0, 2.75 * s, -1.6 * s)),
		add(m, { Size = Vector3.new(1.2, 0.9, 1.4) * s, Color = base.Body }, Vector3.new(0, 1.7 * s, 2.1 * s)),
		add(m, { Size = Vector3.new(0.8, 0.6, 1.3) * s, Color = base.Body }, Vector3.new(0, 1.5 * s, 3.3 * s)),
		add(m, { Size = Vector3.new(0.5, 0.4, 1.2) * s, Color = base.Body }, Vector3.new(0, 1.4 * s, 4.4 * s)),
		add(m, { Size = Vector3.new(0.75, 1.3, 1.0) * s, Color = base.Legs }, Vector3.new(-1.05 * s, 0.65 * s, 0.5 * s)),
		add(m, { Size = Vector3.new(0.75, 1.3, 1.0) * s, Color = base.Legs }, Vector3.new(1.05 * s, 0.65 * s, 0.5 * s)),
		add(m, { Size = Vector3.new(0.3, 0.7, 0.4) * s, Color = base.Legs }, Vector3.new(-0.9 * s, 1.7 * s, -0.3 * s)),
		add(m, { Size = Vector3.new(0.3, 0.7, 0.4) * s, Color = base.Legs }, Vector3.new(0.9 * s, 1.7 * s, -0.3 * s)),
		add(m, { Size = Vector3.new(0.2, 0.5, 1.8) * s, Color = accent }, Vector3.new(-0.75 * s, 1.9 * s, 0.4 * s)),
		add(m, { Size = Vector3.new(0.2, 0.5, 1.8) * s, Color = accent }, Vector3.new(0.75 * s, 1.9 * s, 0.4 * s)),
		add(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.16, 0.16) * s, Color = Color3.fromRGB(25, 25, 25) }, Vector3.new(-0.35 * s, 3.2 * s, -1.9 * s)),
		add(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.16, 0.16) * s, Color = Color3.fromRGB(25, 25, 25) }, Vector3.new(0.35 * s, 3.2 * s, -1.9 * s)),
	}
	return { body = body, bodyAttachments = att }
end

BUILDERS.Dragon = function(m, s, accent)
	local base = TYPE_BASE.Dragon
	local body = add(m, { Name = "Body", Size = Vector3.new(2.0, 1.8, 3.4) * s, Color = base.Body }, Vector3.new(0, 2.2 * s, 0.3 * s))
	local att = {
		add(m, { Size = Vector3.new(1.6, 0.35, 2.8) * s, Color = accent, Material = Enum.Material.Neon }, Vector3.new(0, 1.4 * s, 0.3 * s)),
		add(m, { Size = Vector3.new(0.8, 1.4, 0.8) * s, Color = base.Body }, Vector3.new(0, 3.2 * s, -1.1 * s)),
		add(m, { Size = Vector3.new(1.0, 0.9, 1.6) * s, Color = base.Body }, Vector3.new(0, 3.9 * s, -1.8 * s)),
		add(m, { Size = Vector3.new(0.2, 0.6, 0.2) * s, Color = Color3.fromRGB(230, 225, 210) }, Vector3.new(-0.3 * s, 4.4 * s, -1.9 * s)),
		add(m, { Size = Vector3.new(0.2, 0.6, 0.2) * s, Color = Color3.fromRGB(230, 225, 210) }, Vector3.new(0.3 * s, 4.4 * s, -1.9 * s)),
		add(m, { Size = Vector3.new(2.6, 0.15, 1.8) * s, Color = base.Body }, Vector3.new(-1.9 * s, 3.0 * s, 0.2 * s), CFrame.Angles(0, 0, 0.45)),
		add(m, { Size = Vector3.new(2.6, 0.15, 1.8) * s, Color = base.Body }, Vector3.new(1.9 * s, 3.0 * s, 0.2 * s), CFrame.Angles(0, 0, -0.45)),
		add(m, { Size = Vector3.new(1.5, 1.2, 1.6) * s, Color = base.Body }, Vector3.new(0, 2.3 * s, 2.6 * s)),
		add(m, { Size = Vector3.new(1.0, 0.8, 1.4) * s, Color = base.Body }, Vector3.new(0, 2.2 * s, 3.9 * s)),
		add(m, { Size = Vector3.new(0.55, 0.5, 1.0) * s, Color = accent, Material = Enum.Material.Neon }, Vector3.new(0, 2.1 * s, 5.1 * s)),
		add(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.18, 0.18, 0.18) * s, Color = accent, Material = Enum.Material.Neon }, Vector3.new(-0.4 * s, 4.0 * s, -2.2 * s)),
		add(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.18, 0.18, 0.18) * s, Color = accent, Material = Enum.Material.Neon }, Vector3.new(0.4 * s, 4.0 * s, -2.2 * s)),
	}
	for _, z in ipairs({ -0.3 * s, 0.7 * s, 1.7 * s }) do
		table.insert(att, add(m, { Size = Vector3.new(0.25, 0.5, 0.25) * s, Color = accent }, Vector3.new(0, 3.25 * s, z)))
	end
	for _, pos in ipairs({ Vector3.new(-0.95 * s, 0.9 * s, -0.4 * s), Vector3.new(0.95 * s, 0.9 * s, -0.4 * s), Vector3.new(-0.95 * s, 0.9 * s, 1.6 * s), Vector3.new(0.95 * s, 0.9 * s, 1.6 * s) }) do
		table.insert(att, add(m, { Size = Vector3.new(0.5, 1.0, 0.7) * s, Color = base.Legs }, pos))
	end
	return { body = body, bodyAttachments = att }
end

BUILDERS.Turtle = function(m, s, accent)
	local base = TYPE_BASE.Turtle
	local body = add(m, { Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 1.3, 3.0) * s, Color = base.Body }, Vector3.new(0, 0.75 * s, 0))
	local att = {
		add(m, { Name = "Shell", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 1.9, 3.8) * s, Color = Color3.fromRGB(70, 125, 95) }, Vector3.new(0, 1.35 * s, 0.1 * s)),
		add(m, { Name = "ShellRim", Size = Vector3.new(3.7, 0.5, 4.1) * s, Color = Color3.fromRGB(55, 100, 78) }, Vector3.new(0, 0.95 * s, 0.1 * s)),
		add(m, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 0.95, 1.2) * s, Color = base.Body }, Vector3.new(0, 1.0 * s, -2.0 * s)),
		add(m, { Name = "Snout", Size = Vector3.new(0.7, 0.5, 0.6) * s, Color = base.Legs }, Vector3.new(0, 0.9 * s, -2.7 * s)),
	}
	for _, e in ipairs({ -1, 1 }) do
		table.insert(att, add(m, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.16, 0.16) * s, Color = Color3.fromRGB(20, 20, 20) }, Vector3.new(e * 0.35 * s, 1.2 * s, -2.35 * s)))
		table.insert(att, add(m, { Name = "FlipperF", Size = Vector3.new(0.5, 0.35, 1.3) * s, Color = base.Legs }, Vector3.new(e * 1.7 * s, 0.55 * s, -1.1 * s) ))
		table.insert(att, add(m, { Name = "FlipperB", Size = Vector3.new(0.5, 0.35, 1.0) * s, Color = base.Legs }, Vector3.new(e * 1.6 * s, 0.55 * s, 1.2 * s)))
		table.insert(att, add(m, { Name = "ShellSpot", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.3, 0.5) * s, Color = accent }, Vector3.new(e * 1.1 * s, 2.1 * s, 0.4 * s)))
	end
	table.insert(att, add(m, { Name = "Tail", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 0.9, 0.5) * s, Color = base.Body }, Vector3.new(0, 0.7 * s, 2.2 * s)))
	return { body = body, bodyAttachments = att }
end

BUILDERS.Eagle = function(m, s, accent)
	local base = TYPE_BASE.Eagle
	local body = add(m, { Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(2.0, 1.8, 3.2) * s, Color = base.Body }, Vector3.new(0, 2.2 * s, 0))
	local att = {
		add(m, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2) * s, Color = Color3.fromRGB(245, 242, 235) }, Vector3.new(0, 3.1 * s, -1.6 * s)),
		add(m, { Name = "Beak", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 0.9, 0.45) * s, Color = Color3.fromRGB(235, 150, 40) }, Vector3.new(0, 3.0 * s, -2.4 * s), CFrame.Angles(math.rad(-90), 0, 0)),
		add(m, { Name = "Chest", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.4, 1.2) * s, Color = Color3.fromRGB(245, 242, 235) }, Vector3.new(0, 2.0 * s, -0.9 * s)),
		add(m, { Name = "Tail", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.0, 1.6, 0.35) * s, Color = base.Body }, Vector3.new(0, 2.3 * s, 2.0 * s), CFrame.Angles(math.rad(90), 0, 0)),
	}
	for _, e in ipairs({ -1, 1 }) do
		table.insert(att, add(m, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.14, 0.14, 0.14) * s, Color = Color3.fromRGB(255, 200, 60) }, Vector3.new(e * 0.42 * s, 3.25 * s, -2.0 * s)))
		table.insert(att, add(m, { Name = "Wing", Size = Vector3.new(1.6, 0.3, 2.4) * s, Color = Color3.fromRGB(95, 72, 50) }, Vector3.new(e * 1.7 * s, 2.4 * s, 0.2 * s)))
		table.insert(att, add(m, { Name = "WingTip", Size = Vector3.new(0.9, 0.25, 1.2) * s, Color = accent }, Vector3.new(e * 2.7 * s, 2.5 * s, 0.6 * s)))
		table.insert(att, add(m, { Name = "Talon", Size = Vector3.new(0.35, 0.9, 0.35) * s, Color = Color3.fromRGB(220, 160, 60) }, Vector3.new(e * 0.6 * s, 1.0 * s, 0.3 * s)))
	end
	return { body = body, bodyAttachments = att }
end

BUILDERS.Python = function(m, s, accent)
	local base = TYPE_BASE.Python
	local body = add(m, { Name = "Body", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 3.6, 3.6) * s, Color = base.Body }, Vector3.new(0, 0.55 * s, 0), CFrame.Angles(math.rad(90), 0, 0))
	local att = {
		add(m, { Name = "Coil2", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 2.7, 2.7) * s, Color = base.Body }, Vector3.new(0, 1.45 * s, 0), CFrame.Angles(math.rad(90), 0, 0)),
		add(m, { Name = "Coil3", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 1.9, 1.9) * s, Color = base.Body }, Vector3.new(0, 2.3 * s, 0), CFrame.Angles(math.rad(90), 0, 0)),
		add(m, { Name = "Neck", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 2.6, 0.8) * s, Color = base.Body }, Vector3.new(0.4 * s, 3.4 * s, -0.5 * s)),
		add(m, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 0.85, 1.5) * s, Color = base.Legs }, Vector3.new(0.6 * s, 4.7 * s, -0.9 * s)),
		add(m, { Name = "Snout", Size = Vector3.new(0.8, 0.55, 0.7) * s, Color = base.Legs }, Vector3.new(0.6 * s, 4.6 * s, -1.75 * s)),
	}
	for _, e in ipairs({ -1, 1 }) do
		table.insert(att, add(m, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.13, 0.13, 0.13) * s, Color = Color3.fromRGB(255, 90, 40) }, Vector3.new(0.6 * s + e * 0.42 * s, 4.85 * s, -1.3 * s)))
	end
	for a = 0, 5 do
		local ang = a * math.rad(60)
		table.insert(att, add(m, { Name = "Pattern", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.18, 0.7) * s, Color = accent }, Vector3.new(math.cos(ang) * 1.75 * s, 0.6 * s, math.sin(ang) * 1.75 * s)))
		table.insert(att, add(m, { Name = "Pattern2", Shape = Enum.PartType.Ball, Size = Vector3.new(0.4, 0.16, 0.55) * s, Color = accent }, Vector3.new(math.cos(ang) * 1.3 * s, 1.5 * s, math.sin(ang) * 1.3 * s)))
	end
	return { body = body, bodyAttachments = att }
end

local function buildLegacy(level, info, s)
	local m = Instance.new("Model")
	m.Name = (info.Name:gsub("%s+", "")) .. "_L" .. level

	local root = add(m, {
		Name = "Root",
		Size = Vector3.new(0.5, 0.2, 0.5),
		Transparency = 1,
	}, Vector3.new(0, 0.1, 0))
	m.PrimaryPart = root

	local builder = BUILDERS[info.Type] or BUILDERS.Chicken
	local rig = builder(m, s, info.EggColor)

	for _, inst in ipairs(m:GetDescendants()) do
		if inst:IsA("BasePart") and inst ~= root then
			inst.Anchored = false
		end
	end

	local body = rig.body
	linkJoint("BodyJoint", root, body, body.CFrame)
	for _, p in ipairs(rig.bodyAttachments or {}) do
		weldParts(body, p)
	end

	if rig.head then
		linkJoint("HeadJoint", body, rig.head, rig.headPivot)
		for _, p in ipairs(rig.headAttachments or {}) do
			weldParts(rig.head, p)
		end
	end
	if rig.wingL then
		linkJoint("WingLJoint", body, rig.wingL, rig.wingLPivot)
	end
	if rig.wingR then
		linkJoint("WingRJoint", body, rig.wingR, rig.wingRPivot)
	end
	if rig.legL then
		linkJoint("LegLJoint", root, rig.legL, rig.legLPivot)
		for _, p in ipairs(rig.legLAttachments or {}) do
			weldParts(rig.legL, p)
		end
	end
	if rig.legR then
		linkJoint("LegRJoint", root, rig.legR, rig.legRPivot)
		for _, p in ipairs(rig.legRAttachments or {}) do
			weldParts(rig.legR, p)
		end
	end

	return m
end

-- ======================= V8 entry point (with Star Evolution & Rare Mutations) =======================

local function decorateSpecial(model, s, starTier, mutationId)
	local mut = mutationId and AnimalData.MutationById[mutationId]
	local stars = tonumber(starTier) or 0
	if not mut and stars <= 0 then return end

	if mut then
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Name ~= "Root" then
				if mut.Id == "Golden" then
					p.Color = Color3.fromRGB(255, 205, 45)
					p.Material = Enum.Material.Metal
					if p:IsA("MeshPart") then p.TextureID = "" end
				elseif mut.Id == "Crystal" then
					p.Color = Color3.fromRGB(155, 230, 255)
					p.Material = Enum.Material.Glass
					p.Transparency = math.max(p.Transparency, 0.18)
					if p:IsA("MeshPart") then p.TextureID = "" end
				elseif mut.Id == "Shiny" then
					p.Color = p.Color:Lerp(Color3.fromRGB(120, 245, 255), 0.35)
				elseif mut.Id == "Giant" then
					p.Color = p.Color:Lerp(Color3.fromRGB(255, 110, 220), 0.25)
				end
			end
		end
		if model.PrimaryPart then
			local halo = Instance.new("Part")
			halo.Name = "MutationHalo"
			halo.Shape = Enum.PartType.Cylinder
			local r = math.clamp(2.2 * s, 2.0, 9.0)
			halo.Size = Vector3.new(0.12, r, r)
			halo.Color = mut.Color
			halo.Material = Enum.Material.Neon
			halo.Transparency = 0.25
			halo.Anchored = false
			halo.CanCollide = false
			halo.CanQuery = false
			halo.CanTouch = false
			halo.CFrame = model.PrimaryPart.CFrame * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90))
			halo.Parent = model
			local w = Instance.new("WeldConstraint")
			w.Part0 = model.PrimaryPart
			w.Part1 = halo
			w.Parent = halo
		end
	end

	-- Floating Star / Mutation tag above special animals
	local bbCF, bbSz = model:GetBoundingBox()
	local body = model:FindFirstChild("Root") or model.PrimaryPart
	if body then
		local bb = Instance.new("BillboardGui")
		bb.Name = "SpecialBadge"
		bb.Size = UDim2.new(0, 130, 0, 26)
		bb.StudsOffset = Vector3.new(0, bbSz.Y + 1.2, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 120
		bb.Parent = body

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 14
		lbl.TextStrokeTransparency = 0.2
		local parts = {}
		if stars > 0 then
			table.insert(parts, string.rep("★", stars))
		end
		if mut then
			table.insert(parts, mut.Emoji .. " " .. mut.Name:upper() .. " " .. mut.Mult .. "x")
		end
		lbl.TextColor3 = mut and mut.Color or Color3.fromRGB(255, 215, 50)
		lbl.Text = table.concat(parts, " ")
		lbl.Parent = bb
	end
end

function AnimalBuilder.Build(level, starTier, mutationId)
	local info = AnimalData.Get(level)
	if not info then return nil end
	local typeInfo = AnimalData.Types[info.Type]
	local rawScale = (typeInfo and typeInfo.SizeScale or 1) * (1 + (tierIndex[level] - 1) * 0.06)
	local cap = MAX_SCALE[info.Type]
	local s = (cap and rawScale > cap) and cap or rawScale

	local stars = math.clamp(tonumber(starTier) or 0, 0, 3)
	if stars > 0 then
		s *= (1 + stars * 0.07)
	end
	local mut = mutationId and AnimalData.MutationById[mutationId]
	if mut and mut.Scale then
		s *= mut.Scale
	end

	local folder = ServerStorage:FindFirstChild("AnimalTemplates")
	local template = folder and folder:FindFirstChild(info.Type .. "_Template")
	if template then
		local ok, result = pcall(buildFromTemplate, level, info, s, template)
		if ok and result then
			result:SetAttribute("Level", level)
			result:SetAttribute("AnimalType", info.Type)
			result:SetAttribute("SizeScale", s)
			result:SetAttribute("StarTier", stars)
			if mut then result:SetAttribute("Mutation", mut.Id) end
			decorateSpecial(result, s, stars, mutationId)
			return result
		end
	end

	local m = buildLegacy(level, info, s)
	if m then
		m:SetAttribute("Level", level)
		m:SetAttribute("AnimalType", info.Type)
		m:SetAttribute("SizeScale", s)
		m:SetAttribute("StarTier", stars)
		if mut then m:SetAttribute("Mutation", mut.Id) end
		decorateSpecial(m, s, stars, mutationId)
	end
	return m
end

return AnimalBuilder
