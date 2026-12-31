-- UITheme.lua
-- V10 SIMULATOR EDITION: Visual palette, typography, gradients, and sound helpers
-- faithfully modeled on Reference Image 1 (Main Menu) and Reference Image 2 (In-Game HUD).

local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")

local UITheme = {}

UITheme.FontDisplay = Enum.Font.FredokaOne
UITheme.FontBody = Enum.Font.GothamBold
UITheme.FontMedium = Enum.Font.GothamMedium

UITheme.Colors = {
	-- Glossy Simulator Sky-Cobalt Blues
	BlueTop       = Color3.fromRGB(112, 196, 255),
	BlueMid       = Color3.fromRGB(66, 154, 236),
	BlueBot       = Color3.fromRGB(40, 116, 202),
	BlueDark      = Color3.fromRGB(22, 58, 104),
	BlueTrayTop   = Color3.fromRGB(92, 174, 246),
	BlueTrayBot   = Color3.fromRGB(52, 130, 214),

	-- Slate HUD Cards (Factory Management & Progress Tracks)
	SlateBg       = Color3.fromRGB(30, 48, 72),
	SlateDark     = Color3.fromRGB(20, 34, 52),
	TrackBg       = Color3.fromRGB(34, 54, 80),

	-- Clean Light Card Interiors (Quests, Egg Counter, Modals)
	PanelBg       = Color3.fromRGB(238, 247, 255),
	CardWhite     = Color3.fromRGB(255, 255, 255),
	CardSoft      = Color3.fromRGB(226, 240, 254),
	CardBorder    = Color3.fromRGB(168, 204, 238),

	-- Emerald Green Primary CTAs (PLAY!, Claim, SELL EGGS, UPGRADE, +)
	GreenTop      = Color3.fromRGB(116, 238, 86),
	GreenMid      = Color3.fromRGB(64, 196, 58),
	GreenBot      = Color3.fromRGB(34, 148, 38),
	GreenStroke   = Color3.fromRGB(18, 86, 24),

	-- Golden Amber Bezels, Coins & Progress Fills
	GoldTop       = Color3.fromRGB(255, 230, 96),
	GoldMid       = Color3.fromRGB(255, 196, 46),
	GoldBot       = Color3.fromRGB(228, 142, 18),
	GoldStroke    = Color3.fromRGB(142, 84, 12),

	-- Orange / Warm Event & Accent Badges
	OrangeTop     = Color3.fromRGB(255, 186, 74),
	OrangeBot     = Color3.fromRGB(234, 118, 26),
	OrangeStroke  = Color3.fromRGB(136, 58, 12),

	-- Purple Gems & Rebirth Accents
	PurpleTop     = Color3.fromRGB(226, 126, 255),
	PurpleMid     = Color3.fromRGB(178, 76, 242),
	PurpleBot     = Color3.fromRGB(124, 42, 196),
	PurpleStroke  = Color3.fromRGB(72, 22, 118),

	-- Red Close / Alert Buttons
	RedTop        = Color3.fromRGB(255, 112, 112),
	RedMid        = Color3.fromRGB(234, 64, 64),
	RedBot        = Color3.fromRGB(188, 34, 34),
	RedStroke     = Color3.fromRGB(112, 18, 18),

	-- Neutral & Typography
	White         = Color3.fromRGB(255, 255, 255),
	Ink           = Color3.fromRGB(26, 48, 78),
	Muted         = Color3.fromRGB(92, 116, 146),
	DisabledBg    = Color3.fromRGB(172, 184, 198),
	DisabledText  = Color3.fromRGB(98, 110, 124),
}

function UITheme.AddCorner(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 14)
	c.Parent = inst
	return c
end

function UITheme.AddStroke(inst, color, thickness, transparency, mode)
	local s = Instance.new("UIStroke")
	s.Color = color or UITheme.Colors.BlueDark
	s.Thickness = thickness or 2.5
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function UITheme.AddGradient(inst, topColor, botColor, rotation)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, botColor),
	})
	g.Rotation = rotation or 90
	g.Parent = inst
	return g
end

function UITheme.AddTextStroke(lbl, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or UITheme.Colors.BlueDark
	s.Thickness = thickness or 2
	s.Transparency = transparency or 0.1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = lbl
	return s
end

function UITheme.AddGlossSheen(parent, radius)
	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.Position = UDim2.new(0, 4, 0, 3)
	sheen.Size = UDim2.new(1, -8, 0.38, 0)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.76
	sheen.BorderSizePixel = 0
	sheen.ZIndex = (parent.ZIndex or 1) + 1
	sheen.Active = false
	UITheme.AddCorner(sheen, math.max(6, (radius or 14) - 4))
	sheen.Parent = parent
	return sheen
end

-- Crisp UI sound feedback (uses built-in engine audio / safe pcall, respects SFXMuted)
local sfxCache = {}
local SOUND_DEFS = {
	click   = { Id = "rbxassetid://6895079853", Vol = 0.28, Speed = 1.08 },
	hover   = { Id = "rbxassetid://6895079853", Vol = 0.10, Speed = 1.35 },
	reward  = { Id = "rbxassetid://4612375233", Vol = 0.38, Speed = 1.05 },
	error   = { Id = "rbxassetid://550209561",  Vol = 0.25, Speed = 0.95 },
	whoosh  = { Id = "rbxassetid://6895079853", Vol = 0.20, Speed = 0.85 },
}

function UITheme.PlaySFX(kind)
	local plr = Players.LocalPlayer
	if plr and plr:GetAttribute("SFXMuted") == true then return end
	local def = SOUND_DEFS[kind] or SOUND_DEFS.click
	local s = sfxCache[kind]
	if not s or not s.Parent then
		s = Instance.new("Sound")
		s.Name = "UISFX_" .. tostring(kind)
		s.SoundId = def.Id
		s.Volume = def.Vol
		s.PlaybackSpeed = def.Speed
		s.Parent = SoundService
		sfxCache[kind] = s
	end
	pcall(function()
		s.TimePosition = 0
		s:Play()
	end)
end

-- Format integer with commas like Image 1 & 2 ("42,500", "1,840/2,500") when < 1,000,000
function UITheme.FormatComma(n, fallbackFmt)
	n = tonumber(n) or 0
	if math.abs(n) >= 1000000 and fallbackFmt then
		return fallbackFmt(n)
	end
	local i = tostring(math.floor(n + 0.5))
	local k
	while true do
		i, k = i:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return i
end

return UITheme
