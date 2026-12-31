-- UIIcons.lua
-- V10 SIMULATOR EDITION: Crisp procedural vector-style Roblox GUI icons matching Image 1 & Image 2!
-- Zero dependency on external unverified decals — every icon renders instantly at any resolution!

local UITheme = require(script.Parent.UITheme)

local UIIcons = {}

local function part(parent, props, cornerRadius)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Active = false
	for k, v in pairs(props) do f[k] = v end
	if cornerRadius then
		local c = Instance.new("UICorner")
		if type(cornerRadius) == "number" and cornerRadius <= 1 then
			c.CornerRadius = UDim.new(cornerRadius, 0)
		else
			c.CornerRadius = UDim.new(0, cornerRadius)
		end
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function txt(parent, str, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = UITheme.FontDisplay
	l.Text = str
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Active = false
	for k, v in pairs(props or {}) do l[k] = v end
	l.Parent = parent
	return l
end

function UIIcons.Create(parent, iconName, sizeUDim2, posUDim2, anchorPoint)
	local root = Instance.new("Frame")
	root.Name = "Icon_" .. tostring(iconName)
	root.BackgroundTransparency = 1
	root.Size = sizeUDim2 or UDim2.new(0, 36, 0, 36)
	if posUDim2 then root.Position = posUDim2 end
	if anchorPoint then root.AnchorPoint = anchorPoint end
	root.Active = false
	root.Parent = parent

	if iconName == "coin" then
		local outer = part(root, { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 198, 42) }, 1)
		UITheme.AddGradient(outer, Color3.fromRGB(255, 236, 110), Color3.fromRGB(228, 138, 14), 90)
		UITheme.AddStroke(outer, Color3.fromRGB(152, 88, 12), 2)
		local inner = part(outer, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0.76, 0, 0.76, 0), BackgroundColor3 = Color3.fromRGB(246, 174, 28) }, 1)
		UITheme.AddStroke(inner, Color3.fromRGB(255, 235, 130), 1.5)
		local s = txt(inner, "$", { Size = UDim2.new(0.9, 0, 0.9, 0), Position = UDim2.new(0.05, 0, 0.04, 0), TextColor3 = Color3.fromRGB(255, 248, 200) })
		UITheme.AddTextStroke(s, Color3.fromRGB(156, 86, 10), 1.5)

	elseif iconName == "gem" then
		local d = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.52, 0), Size = UDim2.new(0.72, 0, 0.72, 0), Rotation = 45, BackgroundColor3 = Color3.fromRGB(204, 84, 255) }, 6)
		UITheme.AddGradient(d, Color3.fromRGB(248, 158, 255), Color3.fromRGB(132, 34, 204), 45)
		UITheme.AddStroke(d, Color3.fromRGB(78, 18, 124), 2)
		part(d, { Position = UDim2.new(0.14, 0, 0.14, 0), Size = UDim2.new(0.36, 0, 0.36, 0), BackgroundColor3 = Color3.fromRGB(255, 224, 255), BackgroundTransparency = 0.25 }, 3)

	elseif iconName == "golden_egg" or iconName == "egg" then
		local isGold = (iconName == "golden_egg")
		local egg = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.52, 0), Size = UDim2.new(0.74, 0, 0.92, 0), BackgroundColor3 = isGold and Color3.fromRGB(255, 204, 48) or Color3.fromRGB(252, 246, 234) }, 1)
		UITheme.AddGradient(egg, isGold and Color3.fromRGB(255, 242, 138) or Color3.fromRGB(255, 255, 255), isGold and Color3.fromRGB(222, 136, 14) or Color3.fromRGB(224, 208, 184), 90)
		UITheme.AddStroke(egg, isGold and Color3.fromRGB(142, 82, 10) or Color3.fromRGB(138, 114, 86), 2)
		part(egg, { Position = UDim2.new(0.22, 0, 0.16, 0), Size = UDim2.new(0.22, 0, 0.30, 0), Rotation = -18, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.28 }, 1)

	elseif iconName == "cart" then
		-- Golden Shopping Cart
		part(root, { Position = UDim2.new(0.08, 0, 0.18, 0), Size = UDim2.new(0.18, 0, 0.09, 0), BackgroundColor3 = Color3.fromRGB(255, 208, 64) }, 3)
		part(root, { Position = UDim2.new(0.20, 0, 0.18, 0), Size = UDim2.new(0.09, 0, 0.46, 0), Rotation = -10, BackgroundColor3 = Color3.fromRGB(255, 208, 64) }, 3)
		local basket = part(root, { Position = UDim2.new(0.24, 0, 0.26, 0), Size = UDim2.new(0.64, 0, 0.38, 0), BackgroundColor3 = Color3.fromRGB(255, 198, 48) }, 6)
		UITheme.AddStroke(basket, Color3.fromRGB(136, 78, 12), 2)
		part(basket, { Position = UDim2.new(0.12, 0, 0.24, 0), Size = UDim2.new(0.76, 0, 0.14, 0), BackgroundColor3 = Color3.fromRGB(196, 124, 18) }, 2)
		part(basket, { Position = UDim2.new(0.12, 0, 0.56, 0), Size = UDim2.new(0.76, 0, 0.14, 0), BackgroundColor3 = Color3.fromRGB(196, 124, 18) }, 2)
		for _, wx in ipairs({ 0.30, 0.68 }) do
			local w = part(root, { Position = UDim2.new(wx, 0, 0.70, 0), Size = UDim2.new(0.18, 0, 0.18, 0), BackgroundColor3 = Color3.fromRGB(255, 212, 68) }, 1)
			UITheme.AddStroke(w, Color3.fromRGB(88, 56, 16), 2)
		end

	elseif iconName == "paw" then
		local pad = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.64, 0), Size = UDim2.new(0.48, 0, 0.38, 0), BackgroundColor3 = Color3.fromRGB(255, 196, 52) }, 1)
		UITheme.AddStroke(pad, Color3.fromRGB(136, 76, 14), 2)
		local toes = {
			{ 0.22, 0.34, -20 },
			{ 0.40, 0.22, -6 },
			{ 0.60, 0.22, 6 },
			{ 0.78, 0.34, 20 },
		}
		for _, t in ipairs(toes) do
			local bean = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(t[1], 0, t[2], 0), Size = UDim2.new(0.19, 0, 0.24, 0), Rotation = t[3], BackgroundColor3 = Color3.fromRGB(255, 206, 62) }, 1)
			UITheme.AddStroke(bean, Color3.fromRGB(136, 76, 14), 1.8)
		end

	elseif iconName == "chick" then
		-- Cute Plump Yellow Chick
		part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.14, 0), Size = UDim2.new(0.22, 0, 0.16, 0), BackgroundColor3 = Color3.fromRGB(244, 142, 34) }, 1)
		local body = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.54, 0), Size = UDim2.new(0.76, 0, 0.72, 0), BackgroundColor3 = Color3.fromRGB(255, 216, 58) }, 1)
		UITheme.AddGradient(body, Color3.fromRGB(255, 238, 112), Color3.fromRGB(242, 174, 28), 90)
		UITheme.AddStroke(body, Color3.fromRGB(138, 82, 14), 2)
		part(body, { Position = UDim2.new(0.28, 0, 0.32, 0), Size = UDim2.new(0.11, 0, 0.13, 0), BackgroundColor3 = Color3.fromRGB(36, 28, 24) }, 1)
		part(body, { Position = UDim2.new(0.61, 0, 0.32, 0), Size = UDim2.new(0.11, 0, 0.13, 0), BackgroundColor3 = Color3.fromRGB(36, 28, 24) }, 1)
		local beak = part(body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.50, 0), Size = UDim2.new(0.22, 0, 0.18, 0), Rotation = 45, BackgroundColor3 = Color3.fromRGB(255, 128, 28) }, 3)
		UITheme.AddStroke(beak, Color3.fromRGB(142, 58, 10), 1.4)

	elseif iconName == "wrench" then
		local shaft = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.42, 0, 0.56, 0), Size = UDim2.new(0.22, 0, 0.68, 0), Rotation = 42, BackgroundColor3 = Color3.fromRGB(255, 198, 52) }, 5)
		UITheme.AddStroke(shaft, Color3.fromRGB(132, 76, 12), 2)
		local head = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.62, 0, 0.34, 0), Size = UDim2.new(0.38, 0, 0.38, 0), BackgroundColor3 = Color3.fromRGB(255, 212, 68) }, 1)
		UITheme.AddStroke(head, Color3.fromRGB(132, 76, 12), 2)
		part(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.62, 0, 0.38, 0), Size = UDim2.new(0.44, 0, 0.44, 0), Rotation = 42, BackgroundColor3 = Color3.fromRGB(62, 148, 232) }, 2)
		local arr = txt(root, "▲", { Position = UDim2.new(0.56, 0, 0.52, 0), Size = UDim2.new(0.42, 0, 0.42, 0), TextColor3 = Color3.fromRGB(108, 242, 96) })
		UITheme.AddTextStroke(arr, Color3.fromRGB(22, 88, 26), 1.8)

	elseif iconName == "backpack" then
		part(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.08, 0), Size = UDim2.new(0.32, 0, 0.18, 0), BackgroundColor3 = Color3.fromRGB(132, 78, 38) }, 1)
		local bag = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.56, 0), Size = UDim2.new(0.74, 0, 0.72, 0), BackgroundColor3 = Color3.fromRGB(184, 112, 54) }, 10)
		UITheme.AddStroke(bag, Color3.fromRGB(88, 48, 20), 2)
		local pocket = part(bag, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.90, 0), Size = UDim2.new(0.72, 0, 0.42, 0), BackgroundColor3 = Color3.fromRGB(154, 88, 38) }, 6)
		UITheme.AddStroke(pocket, Color3.fromRGB(88, 48, 20), 1.5)
		part(bag, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.46, 0), Size = UDim2.new(0.22, 0, 0.18, 0), BackgroundColor3 = Color3.fromRGB(255, 208, 64) }, 3)

	elseif iconName == "factory" then
		part(root, { Position = UDim2.new(0.66, 0, 0.14, 0), Size = UDim2.new(0.18, 0, 0.46, 0), BackgroundColor3 = Color3.fromRGB(196, 212, 228) }, 3)
		part(root, { Position = UDim2.new(0.66, 0, 0.20, 0), Size = UDim2.new(0.18, 0, 0.08, 0), BackgroundColor3 = Color3.fromRGB(232, 82, 68) }, 0)
		local hall = part(root, { Position = UDim2.new(0.12, 0, 0.44, 0), Size = UDim2.new(0.76, 0, 0.44, 0), BackgroundColor3 = Color3.fromRGB(174, 198, 224) }, 5)
		UITheme.AddStroke(hall, Color3.fromRGB(48, 68, 94), 2)
		for i = 0, 2 do
			part(hall, { Position = UDim2.new(0.12 + i * 0.28, 0, 0.32, 0), Size = UDim2.new(0.18, 0, 0.34, 0), BackgroundColor3 = Color3.fromRGB(255, 222, 98) }, 2)
		end

	elseif iconName == "trade" then
		local topArr = txt(root, "➡", { Position = UDim2.new(0.08, 0, 0.06, 0), Size = UDim2.new(0.84, 0, 0.50, 0), TextColor3 = Color3.fromRGB(255, 174, 46) })
		UITheme.AddTextStroke(topArr, Color3.fromRGB(124, 62, 10), 2)
		local botArr = txt(root, "⬅", { Position = UDim2.new(0.08, 0, 0.44, 0), Size = UDim2.new(0.84, 0, 0.50, 0), TextColor3 = Color3.fromRGB(92, 198, 255) })
		UITheme.AddTextStroke(botArr, Color3.fromRGB(22, 66, 118), 2)

	elseif iconName == "vip" then
		local ticket = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0.90, 0, 0.62, 0), Rotation = -12, BackgroundColor3 = Color3.fromRGB(255, 202, 48) }, 7)
		UITheme.AddGradient(ticket, Color3.fromRGB(255, 238, 122), Color3.fromRGB(228, 144, 18), 90)
		UITheme.AddStroke(ticket, Color3.fromRGB(132, 76, 10), 2)
		local lbl = txt(ticket, "VIP", { Size = UDim2.new(0.9, 0, 0.85, 0), Position = UDim2.new(0.05, 0, 0.08, 0), TextColor3 = Color3.fromRGB(138, 72, 10) })
		UITheme.AddTextStroke(lbl, Color3.fromRGB(255, 246, 190), 1)

	elseif iconName == "gear" then
		for _, rot in ipairs({ 0, 45, 90, 135 }) do
			part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0.26, 0, 0.88, 0), Rotation = rot, BackgroundColor3 = Color3.fromRGB(196, 210, 226) }, 4)
		end
		local ring = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0.68, 0, 0.68, 0), BackgroundColor3 = Color3.fromRGB(216, 226, 238) }, 1)
		UITheme.AddStroke(ring, Color3.fromRGB(68, 84, 106), 2)
		local hole = part(ring, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0.42, 0, 0.42, 0), BackgroundColor3 = Color3.fromRGB(68, 84, 106) }, 1)
		UITheme.AddStroke(hole, Color3.fromRGB(245, 250, 255), 1.5)

	elseif iconName == "gift" then
		local box = part(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.90, 0), Size = UDim2.new(0.74, 0, 0.56, 0), BackgroundColor3 = Color3.fromRGB(238, 68, 72) }, 6)
		UITheme.AddStroke(box, Color3.fromRGB(128, 24, 28), 2)
		part(box, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.22, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 208, 56) }, 0)
		local lid = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.34, 0), Size = UDim2.new(0.82, 0, 0.20, 0), BackgroundColor3 = Color3.fromRGB(252, 84, 88) }, 5)
		UITheme.AddStroke(lid, Color3.fromRGB(128, 24, 28), 2)
		part(lid, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.20, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 214, 66) }, 0)
		part(root, { Position = UDim2.new(0.28, 0, 0.12, 0), Size = UDim2.new(0.22, 0, 0.18, 0), Rotation = -20, BackgroundColor3 = Color3.fromRGB(255, 208, 56) }, 1)
		part(root, { Position = UDim2.new(0.50, 0, 0.12, 0), Size = UDim2.new(0.22, 0, 0.18, 0), Rotation = 20, BackgroundColor3 = Color3.fromRGB(255, 208, 56) }, 1)

	elseif iconName == "bird" then
		local body = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.46, 0, 0.56, 0), Size = UDim2.new(0.68, 0, 0.54, 0), BackgroundColor3 = Color3.fromRGB(88, 198, 255) }, 1)
		UITheme.AddStroke(body, Color3.fromRGB(24, 78, 134), 2)
		part(body, { Position = UDim2.new(0.62, 0, 0.28, 0), Size = UDim2.new(0.12, 0, 0.16, 0), BackgroundColor3 = Color3.fromRGB(24, 42, 66) }, 1)
		part(root, { Position = UDim2.new(0.74, 0, 0.48, 0), Size = UDim2.new(0.18, 0, 0.14, 0), BackgroundColor3 = Color3.fromRGB(255, 184, 46) }, 3)
		local star = txt(root, "★", { Position = UDim2.new(0.58, 0, 0.04, 0), Size = UDim2.new(0.38, 0, 0.38, 0), TextColor3 = Color3.fromRGB(255, 214, 58) })
		UITheme.AddTextStroke(star, Color3.fromRGB(132, 76, 10), 1.5)

	elseif iconName == "wheel" then
		local rim = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.52, 0), Size = UDim2.new(0.88, 0, 0.88, 0), BackgroundColor3 = Color3.fromRGB(255, 204, 52) }, 1)
		UITheme.AddStroke(rim, Color3.fromRGB(132, 76, 12), 2.2)
		local inner = part(rim, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0.84, 0, 0.84, 0), BackgroundColor3 = Color3.fromRGB(78, 184, 255), ClipsDescendants = true }, 1)
		local cols = {
			Color3.fromRGB(255, 96, 132),
			Color3.fromRGB(255, 206, 56),
			Color3.fromRGB(88, 218, 108),
			Color3.fromRGB(186, 104, 255),
		}
		for i, col in ipairs(cols) do
			part(inner, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				Size = UDim2.new(0.34, 0, 1.1, 0),
				Rotation = (i - 1) * 45,
				BackgroundColor3 = col,
			}, 0)
		end
		local hub = part(rim, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0.28, 0, 0.28, 0), BackgroundColor3 = Color3.fromRGB(255, 224, 92) }, 1)
		UITheme.AddStroke(hub, Color3.fromRGB(132, 76, 12), 1.6)
		local ptr = part(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.02, 0), Size = UDim2.new(0.22, 0, 0.22, 0), Rotation = 45, BackgroundColor3 = Color3.fromRGB(242, 62, 62) }, 3)
		UITheme.AddStroke(ptr, Color3.fromRGB(116, 18, 18), 1.5)

	elseif iconName == "chest" then
		local base = part(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.90, 0), Size = UDim2.new(0.84, 0, 0.48, 0), BackgroundColor3 = Color3.fromRGB(178, 108, 42) }, 6)
		UITheme.AddStroke(base, Color3.fromRGB(92, 48, 14), 2)
		part(base, { Position = UDim2.new(0.14, 0, 0, 0), Size = UDim2.new(0.12, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 204, 54) }, 0)
		part(base, { Position = UDim2.new(0.74, 0, 0, 0), Size = UDim2.new(0.12, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 204, 54) }, 0)
		local lid = part(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.46, 0), Size = UDim2.new(0.86, 0, 0.32, 0), BackgroundColor3 = Color3.fromRGB(204, 128, 52) }, 10)
		UITheme.AddStroke(lid, Color3.fromRGB(92, 48, 14), 2)
		local lock = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.48, 0), Size = UDim2.new(0.22, 0, 0.24, 0), BackgroundColor3 = Color3.fromRGB(255, 214, 66) }, 4)
		UITheme.AddStroke(lock, Color3.fromRGB(124, 68, 12), 1.5)

	elseif iconName == "clipboard" then
		local board = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.54, 0), Size = UDim2.new(0.74, 0, 0.80, 0), Rotation = -6, BackgroundColor3 = Color3.fromRGB(212, 152, 82) }, 6)
		UITheme.AddStroke(board, Color3.fromRGB(108, 66, 26), 2)
		local paper = part(board, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.54, 0), Size = UDim2.new(0.80, 0, 0.76, 0), BackgroundColor3 = Color3.fromRGB(255, 252, 240) }, 3)
		for i = 0, 2 do
			part(paper, { Position = UDim2.new(0.14, 0, 0.22 + i * 0.26, 0), Size = UDim2.new(0.72, 0, 0.10, 0), BackgroundColor3 = Color3.fromRGB(122, 156, 194) }, 2)
		end
		local clip = part(board, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.08, 0), Size = UDim2.new(0.42, 0, 0.18, 0), BackgroundColor3 = Color3.fromRGB(198, 210, 224) }, 3)
		UITheme.AddStroke(clip, Color3.fromRGB(78, 92, 112), 1.4)

	elseif iconName == "bolt" then
		local b = txt(root, "⚡", { Size = UDim2.new(1, 0, 1, 0), TextColor3 = Color3.fromRGB(255, 218, 56) })
		UITheme.AddTextStroke(b, Color3.fromRGB(142, 78, 10), 2)

	elseif iconName == "staff" then
		-- 3 cute blue/gold worker silhouettes ("MANAGE EMPLOYEES")
		for idx, cfg in ipairs({ { 0.24, 0.56, 0.30 }, { 0.76, 0.56, 0.30 }, { 0.50, 0.52, 0.36 } }) do
			local col = (idx == 3) and Color3.fromRGB(108, 206, 255) or Color3.fromRGB(76, 168, 232)
			local head = part(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(cfg[1], 0, cfg[2] - 0.22, 0), Size = UDim2.new(cfg[3] * 0.75, 0, cfg[3] * 0.75, 0), BackgroundColor3 = Color3.fromRGB(255, 214, 156) }, 1)
			UITheme.AddStroke(head, Color3.fromRGB(32, 64, 108), 1.5)
			local shoulders = part(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(cfg[1], 0, cfg[2] - 0.04, 0), Size = UDim2.new(cfg[3] * 1.15, 0, cfg[3] * 0.85, 0), BackgroundColor3 = col }, 8)
			UITheme.AddStroke(shoulders, Color3.fromRGB(32, 64, 108), 1.5)
		end
	end

	return root
end

-- Build the stacked 3D Crowned Egg Title Emblem ("EGG FACTORY TYCOON") from Image 1 & 2!
function UIIcons.CreateLogoEmblem(parent, isCompact)
	local wrap = Instance.new("Frame")
	wrap.Name = "LogoEmblem"
	wrap.BackgroundTransparency = 1
	wrap.Size = isCompact and UDim2.new(0, 196, 0, 72) or UDim2.new(0, 390, 0, 178)
	wrap.Active = false
	wrap.Parent = parent

	-- Layered white/cream wing feathers flanking the emblem
	for _, side in ipairs({ -1, 1 }) do
		for idx, cfg in ipairs({
			{ x = 0.28, y = 0.36, w = 0.14, h = 0.08, rot = 34 },
			{ x = 0.31, y = 0.44, w = 0.16, h = 0.08, rot = 20 },
			{ x = 0.29, y = 0.52, w = 0.13, h = 0.07, rot = 8 },
		}) do
			local plume = part(wrap, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5 + side * cfg.x, 0, cfg.y, 0),
				Size = UDim2.new(cfg.w, 0, cfg.h, 0),
				Rotation = side * cfg.rot,
				BackgroundColor3 = (idx == 2) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(234, 244, 255),
				ZIndex = 1,
			}, 1)
			UITheme.AddStroke(plume, UITheme.Colors.BlueDark, isCompact and 1.4 or 2.2)
		end
	end

	-- White/Cream Egg peeking behind "EGG"
	local topEgg = part(wrap, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.23, 0),
		Size = UDim2.new(0.20, 0, 0.36, 0),
		BackgroundColor3 = Color3.fromRGB(255, 250, 238),
		ZIndex = 2,
	}, 1)
	UITheme.AddGradient(topEgg, Color3.fromRGB(255, 255, 255), Color3.fromRGB(232, 222, 204), 90)
	UITheme.AddStroke(topEgg, UITheme.Colors.BlueDark, isCompact and 2 or 3)

	-- Royal 3-Point Golden Crown atop the Egg!
	local crownWrap = part(wrap, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.52, 0, 0.07, 0),
		Size = UDim2.new(0.14, 0, 0.13, 0),
		Rotation = 12,
		BackgroundTransparency = 1,
		ZIndex = 4,
	})
	for _, px in ipairs({ 0.20, 0.50, 0.80 }) do
		local spike = part(crownWrap, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(px, 0, 0.36, 0),
			Size = UDim2.new(0.32, 0, 0.56, 0),
			Rotation = 45,
			BackgroundColor3 = Color3.fromRGB(255, 204, 46),
		}, 2)
		UITheme.AddStroke(spike, Color3.fromRGB(136, 76, 10), isCompact and 1.2 or 1.8)
	end
	local band = part(crownWrap, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(0.92, 0, 0.44, 0),
		BackgroundColor3 = Color3.fromRGB(255, 214, 62),
	}, 3)
	UITheme.AddStroke(band, Color3.fromRGB(136, 76, 10), isCompact and 1.4 or 2.0)

	-- Stacked 3-line display typography: EGG / FACTORY / TYCOON
	local eggLbl = txt(wrap, "EGG", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.15, 0),
		Size = UDim2.new(0.70, 0, 0.33, 0),
		ZIndex = 5,
		TextColor3 = Color3.fromRGB(255, 224, 68),
	})
	UITheme.AddGradient(eggLbl, Color3.fromRGB(255, 246, 132), Color3.fromRGB(246, 162, 24), 90)
	UITheme.AddTextStroke(eggLbl, UITheme.Colors.BlueDark, isCompact and 2.4 or 4.2, 0)

	local facLbl = txt(wrap, "FACTORY", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.43, 0),
		Size = UDim2.new(0.96, 0, 0.32, 0),
		ZIndex = 6,
		TextColor3 = Color3.fromRGB(255, 196, 52),
	})
	UITheme.AddGradient(facLbl, Color3.fromRGB(255, 232, 102), Color3.fromRGB(238, 132, 22), 90)
	UITheme.AddTextStroke(facLbl, UITheme.Colors.BlueDark, isCompact and 2.4 or 4.2, 0)

	local tycLbl = txt(wrap, "TYCOON", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.71, 0),
		Size = UDim2.new(0.74, 0, 0.25, 0),
		ZIndex = 7,
		TextColor3 = Color3.fromRGB(106, 204, 255),
	})
	UITheme.AddGradient(tycLbl, Color3.fromRGB(154, 228, 255), Color3.fromRGB(52, 138, 224), 90)
	UITheme.AddTextStroke(tycLbl, UITheme.Colors.BlueDark, isCompact and 2.0 or 3.5, 0)

	return wrap
end

return UIIcons
