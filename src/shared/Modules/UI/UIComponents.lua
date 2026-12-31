-- UIComponents.lua
-- V10 SIMULATOR EDITION: Reusable animated HUD & Menu components built with TweenService
-- matching Reference Image 1 (Main Menu) and Reference Image 2 (In-Game Gameplay GUI).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UITheme = require(script.Parent.UITheme)
local UIIcons = require(script.Parent.UIIcons)

local UIComponents = {}
local C = UITheme.Colors

-- ===== Bouncy Hover & Click Juice =====

function UIComponents.AttachButtonJuice(btn, hoverScale, pressScale)
	local sc = btn:FindFirstChildOfClass("UIScale")
	if not sc then
		sc = Instance.new("UIScale")
		sc.Scale = 1
		sc.Parent = btn
	end
	local hScale = hoverScale or 1.06
	local pScale = pressScale or 0.93

	btn.MouseEnter:Connect(function()
		UITheme.PlaySFX("hover")
		TweenService:Create(sc, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = hScale }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = pScale }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = hScale }):Play()
	end)
	return sc
end

-- ===== Smooth Rolling Number Animator =====

local activeNumberTweens = {} -- [TextLabel] = { current = number, target = number }

function UIComponents.AnimateNumberLabel(label, newVal, formatterFn)
	newVal = tonumber(newVal) or 0
	local st = activeNumberTweens[label]
	if not st then
		st = { value = newVal, token = 0 }
		activeNumberTweens[label] = st
		label.Text = formatterFn(newVal)
		return
	end
	if math.abs(newVal - st.value) < 0.5 then
		st.value = newVal
		label.Text = formatterFn(newVal)
		return
	end

	-- Pop scale subtly when currency increases!
	local grew = newVal > st.value
	local startVal = st.value
	st.token += 1
	local myToken = st.token

	if grew then
		local sc = label:FindFirstChildOfClass("UIScale")
		if not sc then
			sc = Instance.new("UIScale")
			sc.Parent = label
		end
		sc.Scale = 1.16
		TweenService:Create(sc, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end

	task.spawn(function()
		local steps = 10
		for i = 1, steps do
			if activeNumberTweens[label] ~= st or st.token ~= myToken or not label.Parent then
				return
			end
			local a = 1 - ((1 - i / steps) ^ 2)
			local cur = startVal + (newVal - startVal) * a
			st.value = cur
			label.Text = formatterFn(cur)
			task.wait(0.022)
		end
		st.value = newVal
		if label.Parent then
			label.Text = formatterFn(newVal)
		end
	end)
end

-- ===== Glossy Sky-Blue Navigation Square Button (Image 1 & 2 Sidebar / Quick Bar) =====

function UIComponents.CreateGlossySquareButton(parent, cfg, onClick)
	local btn = Instance.new("TextButton")
	btn.Name = "Btn_" .. tostring(cfg.Id or cfg.Label)
	btn.Size = cfg.Size or UDim2.new(0, 86, 0, 90)
	if cfg.Position then btn.Position = cfg.Position end
	if cfg.AnchorPoint then btn.AnchorPoint = cfg.AnchorPoint end
	if cfg.LayoutOrder then btn.LayoutOrder = cfg.LayoutOrder end
	btn.BackgroundColor3 = cfg.BgColor or C.BlueMid
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = parent

	local radius = cfg.CornerRadius or 16
	UITheme.AddCorner(btn, radius)
	UITheme.AddGradient(btn, cfg.TopColor or C.BlueTop, cfg.BotColor or C.BlueBot, 90)
	UITheme.AddStroke(btn, cfg.StrokeColor or C.BlueDark, 2.8)
	UITheme.AddGlossSheen(btn, radius)

	-- Inner light rim frame
	local rim = Instance.new("Frame")
	rim.Size = UDim2.new(1, -6, 1, -6)
	rim.Position = UDim2.new(0, 3, 0, 3)
	rim.BackgroundTransparency = 1
	rim.Active = false
	UITheme.AddCorner(rim, math.max(8, radius - 3))
	UITheme.AddStroke(rim, Color3.fromRGB(185, 232, 255), 1.4, 0.35)
	rim.Parent = btn

	local iconSize = cfg.IconSize or UDim2.new(0, 44, 0, 44)
	UIIcons.Create(btn, cfg.Icon or "cart", iconSize, cfg.IconPos or UDim2.new(0.5, 0, 0, 10), Vector2.new(0.5, 0))

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Title"
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, -6)
	lbl.Size = UDim2.new(1, -8, 0, cfg.LabelHeight or 24)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.FontDisplay
	lbl.Text = tostring(cfg.Label or "")
	lbl.TextSize = cfg.TextSize or 13
	lbl.TextWrapped = true
	lbl.TextColor3 = C.White
	lbl.Active = false
	UITheme.AddTextStroke(lbl, C.BlueDark, 1.8)
	lbl.Parent = btn

	-- Optional corner pill badge ("2/6", "NEW", "FREE!")
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 5, 0, -5)
	badge.Size = UDim2.new(0, 42, 0, 20)
	badge.BackgroundColor3 = cfg.BadgeColor or C.GreenMid
	badge.BorderSizePixel = 0
	badge.Visible = (cfg.BadgeText ~= nil and cfg.BadgeText ~= "")
	badge.ZIndex = 6
	badge.Active = false
	UITheme.AddCorner(badge, 10)
	UITheme.AddStroke(badge, C.BlueDark, 1.8)
	badge.Parent = btn

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Name = "BadgeText"
	badgeLbl.Size = UDim2.new(1, -6, 1, 0)
	badgeLbl.Position = UDim2.new(0, 3, 0, 0)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = UITheme.FontDisplay
	badgeLbl.Text = tostring(cfg.BadgeText or "")
	badgeLbl.TextSize = 11
	badgeLbl.TextColor3 = C.White
	badgeLbl.ZIndex = 7
	badgeLbl.Active = false
	UITheme.AddTextStroke(badgeLbl, C.BlueDark, 1.3)
	badgeLbl.Parent = badge

	UIComponents.AttachButtonJuice(btn)
	if onClick then
		btn.Activated:Connect(function()
			UITheme.PlaySFX("click")
			onClick()
		end)
	end

	return btn, badge, badgeLbl, lbl
end

-- ===== Top-Left Player Profile & XP Progression Card (Image 1 & 2) =====

function UIComponents.CreateProfileCard(parent, onProfileClick)
	local card = Instance.new("TextButton")
	card.Name = "ProfileCard"
	card.Position = UDim2.new(0, 14, 0, 10)
	card.Size = UDim2.new(0, 274, 0, 58)
	card.BackgroundColor3 = C.BlueMid
	card.BorderSizePixel = 0
	card.AutoButtonColor = false
	card.Text = ""
	card.Parent = parent

	UITheme.AddCorner(card, 29)
	UITheme.AddGradient(card, C.BlueTop, C.BlueBot, 90)
	UITheme.AddStroke(card, C.BlueDark, 3)
	UITheme.AddGlossSheen(card, 26)

	-- Circular Avatar Frame on left
	local avRing = Instance.new("Frame")
	avRing.Position = UDim2.new(0, 4, 0.5, -25)
	avRing.Size = UDim2.new(0, 50, 0, 50)
	avRing.BackgroundColor3 = C.SlateBg
	avRing.BorderSizePixel = 0
	avRing.Active = false
	UITheme.AddCorner(avRing, 25)
	UITheme.AddStroke(avRing, C.BlueDark, 2.5)
	avRing.Parent = card

	local avImg = Instance.new("ImageLabel")
	avImg.Size = UDim2.new(1, -4, 1, -4)
	avImg.Position = UDim2.new(0, 2, 0, 2)
	avImg.BackgroundTransparency = 1
	avImg.ScaleType = Enum.ScaleType.Crop
	avImg.Active = false
	UITheme.AddCorner(avImg, 23)
	avImg.Parent = avRing

	local plr = Players.LocalPlayer
	task.spawn(function()
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok and content and avImg.Parent then
			avImg.Image = content
		end
	end)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.new(0, 62, 0, 6)
	nameLbl.Size = UDim2.new(1, -104, 0, 22)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = UITheme.FontDisplay
	nameLbl.Text = plr.DisplayName
	nameLbl.TextSize = 17
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.TextColor3 = C.White
	nameLbl.Active = false
	UITheme.AddTextStroke(nameLbl, C.BlueDark, 2)
	nameLbl.Parent = card

	-- Optional VIP gold badge on top-right of Profile Card (like Image 2!)
	local vipBadge = Instance.new("Frame")
	vipBadge.Name = "VIPBadge"
	vipBadge.AnchorPoint = Vector2.new(1, 0)
	vipBadge.Position = UDim2.new(1, -8, 0, 5)
	vipBadge.Size = UDim2.new(0, 36, 0, 20)
	vipBadge.BackgroundColor3 = C.GoldMid
	vipBadge.BorderSizePixel = 0
	vipBadge.Visible = false
	vipBadge.Active = false
	UITheme.AddCorner(vipBadge, 8)
	UITheme.AddGradient(vipBadge, C.GoldTop, C.GoldBot, 90)
	UITheme.AddStroke(vipBadge, C.GoldStroke, 1.8)
	vipBadge.Parent = card

	local vipTxt = Instance.new("TextLabel")
	vipTxt.Size = UDim2.new(1, 0, 1, 0)
	vipTxt.BackgroundTransparency = 1
	vipTxt.Font = UITheme.FontDisplay
	vipTxt.Text = "VIP"
	vipTxt.TextSize = 11
	vipTxt.TextColor3 = C.White
	vipTxt.Active = false
	UITheme.AddTextStroke(vipTxt, C.GoldStroke, 1.4)
	vipTxt.Parent = vipBadge

	-- XP Progress Track
	local xpTrack = Instance.new("Frame")
	xpTrack.Position = UDim2.new(0, 62, 0, 31)
	xpTrack.Size = UDim2.new(1, -76, 0, 19)
	xpTrack.BackgroundColor3 = C.TrackBg
	xpTrack.BorderSizePixel = 0
	xpTrack.ClipsDescendants = true
	xpTrack.Active = false
	UITheme.AddCorner(xpTrack, 9)
	UITheme.AddStroke(xpTrack, C.SlateDark, 1.8)
	xpTrack.Parent = card

	local xpFill = Instance.new("Frame")
	xpFill.Size = UDim2.new(0.25, 0, 1, 0)
	xpFill.BackgroundColor3 = C.GoldMid
	xpFill.BorderSizePixel = 0
	xpFill.Active = false
	UITheme.AddCorner(xpFill, 9)
	UITheme.AddGradient(xpFill, C.GoldTop, C.GoldBot, 90)
	xpFill.Parent = xpTrack

	local xpLbl = Instance.new("TextLabel")
	xpLbl.Size = UDim2.new(1, -8, 1, 0)
	xpLbl.Position = UDim2.new(0, 4, 0, 0)
	xpLbl.BackgroundTransparency = 1
	xpLbl.Font = UITheme.FontBody
	xpLbl.Text = "LVL 1 (XP 0/100)"
	xpLbl.TextSize = 11
	xpLbl.TextColor3 = C.White
	xpLbl.ZIndex = 3
	xpLbl.Active = false
	UITheme.AddTextStroke(xpLbl, C.SlateDark, 1.5)
	xpLbl.Parent = xpTrack

	UIComponents.AttachButtonJuice(card, 1.03, 0.97)
	if onProfileClick then
		card.Activated:Connect(function()
			UITheme.PlaySFX("click")
			onProfileClick()
		end)
	end

	return {
		Root = card,
		VIPBadge = vipBadge,
		Update = function(level, xp, xpMax, isVIP)
			level = tonumber(level) or 1
			xp = tonumber(xp) or 0
			xpMax = math.max(1, tonumber(xpMax) or 100)
			local frac = math.clamp(xp / xpMax, 0.04, 1)
			TweenService:Create(xpFill, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.new(frac, 0, 1, 0),
			}):Play()
			xpLbl.Text = string.format("LVL %d (XP %s/%s)", level, UITheme.FormatComma(xp), UITheme.FormatComma(xpMax))
			vipBadge.Visible = (isVIP == true)
		end,
	}
end

-- ===== Top-Right 3-Currency Cluster ($ Coins +, Gems +, Golden Eggs +) =====

local function makeSingleCurrencyPill(parent, iconName, width, onPlus)
	local pill = Instance.new("Frame")
	pill.Name = "Pill_" .. iconName
	pill.Size = UDim2.new(0, width, 0, 44)
	pill.BackgroundColor3 = C.BlueMid
	pill.BorderSizePixel = 0
	UITheme.AddCorner(pill, 22)
	UITheme.AddGradient(pill, C.BlueTop, C.BlueBot, 90)
	UITheme.AddStroke(pill, C.BlueDark, 2.8)
	UITheme.AddGlossSheen(pill, 20)
	pill.Parent = parent

	UIIcons.Create(pill, iconName, UDim2.new(0, 36, 0, 36), UDim2.new(0, 4, 0.5, 0), Vector2.new(0, 0.5))

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "Value"
	valLbl.Position = UDim2.new(0, 42, 0, 0)
	valLbl.Size = UDim2.new(1, -78, 1, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = UITheme.FontDisplay
	valLbl.Text = "0"
	valLbl.TextSize = 18
	valLbl.TextXAlignment = Enum.TextXAlignment.Center
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.TextColor3 = C.White
	UITheme.AddTextStroke(valLbl, C.BlueDark, 2)
	valLbl.Parent = pill

	local plusBtn = Instance.new("TextButton")
	plusBtn.Name = "PlusBtn"
	plusBtn.AnchorPoint = Vector2.new(1, 0.5)
	plusBtn.Position = UDim2.new(1, -5, 0.5, 0)
	plusBtn.Size = UDim2.new(0, 28, 0, 28)
	plusBtn.BackgroundColor3 = C.GreenMid
	plusBtn.BorderSizePixel = 0
	plusBtn.AutoButtonColor = false
	plusBtn.Text = ""
	UITheme.AddCorner(plusBtn, 14)
	UITheme.AddGradient(plusBtn, C.GreenTop, C.GreenBot, 90)
	UITheme.AddStroke(plusBtn, C.GreenStroke, 2)
	plusBtn.Parent = pill

	local plusTxt = Instance.new("TextLabel")
	plusTxt.Size = UDim2.new(1, 0, 1, -2)
	plusTxt.BackgroundTransparency = 1
	plusTxt.Font = UITheme.FontDisplay
	plusTxt.Text = "+"
	plusTxt.TextSize = 20
	plusTxt.TextColor3 = C.White
	plusTxt.Active = false
	UITheme.AddTextStroke(plusTxt, C.GreenStroke, 1.8)
	plusTxt.Parent = plusBtn

	UIComponents.AttachButtonJuice(plusBtn, 1.12, 0.90)
	if onPlus then
		plusBtn.Activated:Connect(function()
			UITheme.PlaySFX("click")
			onPlus()
		end)
	end

	return valLbl
end

function UIComponents.CreateCurrencyCluster(parent, fmtFn, onCoinsPlus, onGemsPlus, onYolksPlus)
	local bar = Instance.new("Frame")
	bar.Name = "CurrencyCluster"
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -14, 0, 14)
	bar.Size = UDim2.new(0, 480, 0, 46)
	bar.BackgroundTransparency = 1
	bar.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	local coinsLbl = makeSingleCurrencyPill(bar, "coin", 174, onCoinsPlus)
	local gemsLbl = makeSingleCurrencyPill(bar, "gem", 148, onGemsPlus)
	local yolksLbl = makeSingleCurrencyPill(bar, "golden_egg", 132, onYolksPlus)

	return {
		Root = bar,
		Update = function(coins, gems, yolks)
			UIComponents.AnimateNumberLabel(coinsLbl, coins, function(v)
				return UITheme.FormatComma(v, fmtFn)
			end)
			UIComponents.AnimateNumberLabel(gemsLbl, gems, function(v)
				return UITheme.FormatComma(v, fmtFn)
			end)
			UIComponents.AnimateNumberLabel(yolksLbl, yolks, function(v)
				return UITheme.FormatComma(v, fmtFn)
			end)
		end,
	}
end

-- ===== Right-Side Collapsible Quests Tracker Card (Image 1 & 2) =====

function UIComponents.CreateQuestsWidget(parent, posUDim2, onClaimQuest, onOpenAll)
	local wrap = Instance.new("Frame")
	wrap.Name = "QuestsWidget"
	wrap.AnchorPoint = Vector2.new(1, 0)
	wrap.Position = posUDim2 or UDim2.new(1, -14, 0, 82)
	wrap.Size = UDim2.new(0, 276, 0, 184)
	wrap.BackgroundColor3 = C.PanelBg
	wrap.BorderSizePixel = 0
	UITheme.AddCorner(wrap, 16)
	UITheme.AddStroke(wrap, C.BlueDark, 2.8)
	wrap.Parent = parent

	-- Header Bar
	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, 0, 0, 38)
	head.BackgroundColor3 = C.BlueMid
	head.BorderSizePixel = 0
	UITheme.AddCorner(head, 15)
	UITheme.AddGradient(head, C.BlueTop, C.BlueBot, 90)
	head.Parent = wrap

	local headFlat = Instance.new("Frame")
	headFlat.Position = UDim2.new(0, 0, 1, -12)
	headFlat.Size = UDim2.new(1, 0, 0, 12)
	headFlat.BackgroundColor3 = C.BlueBot
	headFlat.BorderSizePixel = 0
	headFlat.Parent = head

	UIIcons.Create(head, "clipboard", UDim2.new(0, 36, 0, 36), UDim2.new(0, 8, 0, -4))

	local titleBtn = Instance.new("TextButton")
	titleBtn.Position = UDim2.new(0, 48, 0, 0)
	titleBtn.Size = UDim2.new(1, -86, 1, 0)
	titleBtn.BackgroundTransparency = 1
	titleBtn.Font = UITheme.FontDisplay
	titleBtn.Text = "QUESTS"
	titleBtn.TextSize = 19
	titleBtn.TextColor3 = C.White
	UITheme.AddTextStroke(titleBtn, C.BlueDark, 2)
	titleBtn.Parent = head
	if onOpenAll then
		titleBtn.Activated:Connect(function()
			UITheme.PlaySFX("click")
			onOpenAll()
		end)
	end

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -6, 0.5, 0)
	closeBtn.Size = UDim2.new(0, 26, 0, 26)
	closeBtn.BackgroundColor3 = C.RedMid
	closeBtn.BorderSizePixel = 0
	closeBtn.AutoButtonColor = false
	closeBtn.Font = UITheme.FontDisplay
	closeBtn.Text = "X"
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = C.White
	UITheme.AddCorner(closeBtn, 8)
	UITheme.AddGradient(closeBtn, C.RedTop, C.RedBot, 90)
	UITheme.AddStroke(closeBtn, C.RedStroke, 1.8)
	closeBtn.Parent = head
	UIComponents.AttachButtonJuice(closeBtn)

	local body = Instance.new("Frame")
	body.Position = UDim2.new(0, 8, 0, 44)
	body.Size = UDim2.new(1, -16, 1, -50)
	body.BackgroundTransparency = 1
	body.Parent = wrap

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body

	local rows = {}
	for i = 1, 2 do
		local r = Instance.new("Frame")
		r.LayoutOrder = i
		r.Size = UDim2.new(1, 0, 0, 62)
		r.BackgroundColor3 = C.CardWhite
		r.BorderSizePixel = 0
		UITheme.AddCorner(r, 11)
		UITheme.AddStroke(r, C.CardBorder, 1.6)
		r.Parent = body

		local qTitle = Instance.new("TextLabel")
		qTitle.Position = UDim2.new(0, 8, 0, 5)
		qTitle.Size = UDim2.new(1, -74, 0, 20)
		qTitle.BackgroundTransparency = 1
		qTitle.Font = UITheme.FontBody
		qTitle.Text = "Quest"
		qTitle.TextSize = 12
		qTitle.TextXAlignment = Enum.TextXAlignment.Left
		qTitle.TextTruncate = Enum.TextTruncate.AtEnd
		qTitle.TextColor3 = C.Ink
		qTitle.Parent = r

		local qCount = Instance.new("TextLabel")
		qCount.AnchorPoint = Vector2.new(1, 0)
		qCount.Position = UDim2.new(1, -8, 0, 5)
		qCount.Size = UDim2.new(0, 64, 0, 20)
		qCount.BackgroundTransparency = 1
		qCount.Font = UITheme.FontBody
		qCount.Text = "(0/10)"
		qCount.TextSize = 12
		qCount.TextXAlignment = Enum.TextXAlignment.Right
		qCount.TextColor3 = C.Ink
		qCount.Parent = r

		local track = Instance.new("Frame")
		track.Position = UDim2.new(0, 8, 0, 32)
		track.Size = UDim2.new(1, -82, 0, 18)
		track.BackgroundColor3 = C.TrackBg
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		UITheme.AddCorner(track, 9)
		UITheme.AddStroke(track, C.SlateDark, 1.4)
		track.Parent = r

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0.2, 0, 1, 0)
		fill.BackgroundColor3 = C.GoldMid
		fill.BorderSizePixel = 0
		UITheme.AddCorner(fill, 9)
		UITheme.AddGradient(fill, C.GoldTop, C.GoldBot, 90)
		fill.Parent = track

		local claimBtn = Instance.new("TextButton")
		claimBtn.AnchorPoint = Vector2.new(1, 0.5)
		claimBtn.Position = UDim2.new(1, -6, 0, 41)
		claimBtn.Size = UDim2.new(0, 62, 0, 24)
		claimBtn.BackgroundColor3 = C.GreenMid
		claimBtn.BorderSizePixel = 0
		claimBtn.AutoButtonColor = false
		claimBtn.Font = UITheme.FontDisplay
		claimBtn.Text = "Claim"
		claimBtn.TextSize = 13
		claimBtn.TextColor3 = C.White
		UITheme.AddCorner(claimBtn, 8)
		UITheme.AddStroke(claimBtn, C.GreenStroke, 1.6)
		claimBtn.Parent = r
		UIComponents.AttachButtonJuice(claimBtn)

		local rowQuestId = nil
		claimBtn.Activated:Connect(function()
			UITheme.PlaySFX("click")
			if rowQuestId and onClaimQuest then
				onClaimQuest(rowQuestId, onOpenAll)
			end
		end)

		rows[i] = { Root = r, Title = qTitle, Count = qCount, Fill = fill, Btn = claimBtn, SetId = function(id) rowQuestId = id end }
	end

	local collapsed = false
	closeBtn.Activated:Connect(function()
		UITheme.PlaySFX("click")
		collapsed = not collapsed
		body.Visible = not collapsed
		headFlat.Visible = not collapsed
		closeBtn.Text = collapsed and "+" or "X"
		closeBtn.BackgroundColor3 = collapsed and C.GreenMid or C.RedMid
		TweenService:Create(wrap, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = collapsed and UDim2.new(0, 178, 0, 38) or UDim2.new(0, 276, 0, 184),
		}):Play()
	end)

	return {
		Root = wrap,
		Update = function(questList)
			if type(questList) ~= "table" then return end
			-- Pick top 2 active/claimable quests first so player always sees actionable goals!
			local ordered = {}
			for _, q in ipairs(questList) do
				if not q.claimed then table.insert(ordered, q) end
			end
			for _, q in ipairs(questList) do
				if q.claimed then table.insert(ordered, q) end
			end

			for i = 1, 2 do
				local row = rows[i]
				local q = ordered[i]
				if q then
					row.Root.Visible = true
					row.Title.Text = q.title
					row.Count.Text = string.format("(%d/%d)", q.progress or 0, q.target or 1)
					local frac = math.clamp((q.progress or 0) / math.max(1, q.target or 1), 0.04, 1)
					TweenService:Create(row.Fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
						Size = UDim2.new(frac, 0, 1, 0),
					}):Play()
					local ready = (not q.claimed) and ((q.progress or 0) >= (q.target or 1))
					if q.claimed then
						row.Btn.Text = "Done"
						row.Btn.BackgroundColor3 = C.DisabledBg
						row.Btn.TextColor3 = C.DisabledText
						row.SetId(nil)
					elseif ready then
						row.Btn.Text = "Claim"
						row.Btn.BackgroundColor3 = C.GreenMid
						row.Btn.TextColor3 = C.White
						row.SetId(q.id)
					else
						row.Btn.Text = "View"
						row.Btn.BackgroundColor3 = C.BlueMid
						row.Btn.TextColor3 = C.White
						row.SetId("__view__")
					end
				else
					row.Root.Visible = false
				end
			end
		end,
	}
end

-- ===== Right-Side Spin Wheel + Playtime Rewards Chest Rail (Image 1 & 2) =====

function UIComponents.CreateSpinAndChestRail(parent, posUDim2, onWheel, onChest)
	local rail = Instance.new("Frame")
	rail.Name = "RewardIconsRail"
	rail.AnchorPoint = Vector2.new(1, 0)
	rail.Position = posUDim2 or UDim2.new(1, -16, 0, 280)
	rail.Size = UDim2.new(0, 96, 0, 224)
	rail.BackgroundTransparency = 1
	rail.Parent = parent

	-- 1. SPIN WHEEL Button
	local wheelBtn = Instance.new("TextButton")
	wheelBtn.Name = "SpinWheelBtn"
	wheelBtn.Size = UDim2.new(1, 0, 0, 102)
	wheelBtn.BackgroundTransparency = 1
	wheelBtn.Text = ""
	wheelBtn.Parent = rail

	local wheelIcon = UIIcons.Create(wheelBtn, "wheel", UDim2.new(0, 74, 0, 74), UDim2.new(0.5, 0, 0, 4), Vector2.new(0.5, 0))

	local freeTag = Instance.new("Frame")
	freeTag.AnchorPoint = Vector2.new(1, 0)
	freeTag.Position = UDim2.new(1, 2, 0, 0)
	freeTag.Size = UDim2.new(0, 48, 0, 20)
	freeTag.Rotation = 10
	freeTag.BackgroundColor3 = C.GreenMid
	freeTag.BorderSizePixel = 0
	UITheme.AddCorner(freeTag, 7)
	UITheme.AddStroke(freeTag, C.GreenStroke, 1.8)
	freeTag.Parent = wheelBtn

	local freeLbl = Instance.new("TextLabel")
	freeLbl.Size = UDim2.new(1, 0, 1, 0)
	freeLbl.BackgroundTransparency = 1
	freeLbl.Font = UITheme.FontDisplay
	freeLbl.Text = "FREE!"
	freeLbl.TextSize = 12
	freeLbl.TextColor3 = C.White
	UITheme.AddTextStroke(freeLbl, C.GreenStroke, 1.5)
	freeLbl.Parent = freeTag

	local wTitle = Instance.new("TextLabel")
	wTitle.AnchorPoint = Vector2.new(0.5, 1)
	wTitle.Position = UDim2.new(0.5, 0, 1, -2)
	wTitle.Size = UDim2.new(1, 14, 0, 22)
	wTitle.BackgroundTransparency = 1
	wTitle.Font = UITheme.FontDisplay
	wTitle.Text = "SPIN WHEEL"
	wTitle.TextSize = 13
	wTitle.TextColor3 = C.White
	UITheme.AddTextStroke(wTitle, C.BlueDark, 2)
	wTitle.Parent = wheelBtn

	UIComponents.AttachButtonJuice(wheelBtn, 1.08, 0.92)
	wheelBtn.Activated:Connect(function()
		UITheme.PlaySFX("click")
		if onWheel then onWheel() end
	end)

	-- 2. TREASURE CHEST ("REWARDS 04:20") Button
	local chestBtn = Instance.new("TextButton")
	chestBtn.Name = "PlaytimeChestBtn"
	chestBtn.Position = UDim2.new(0, 0, 0, 114)
	chestBtn.Size = UDim2.new(1, 0, 0, 108)
	chestBtn.BackgroundTransparency = 1
	chestBtn.Text = ""
	chestBtn.Parent = rail

	UIIcons.Create(chestBtn, "chest", UDim2.new(0, 74, 0, 68), UDim2.new(0.5, 0, 0, 2), Vector2.new(0.5, 0))

	local cTitle = Instance.new("TextLabel")
	cTitle.AnchorPoint = Vector2.new(0.5, 1)
	cTitle.Position = UDim2.new(0.5, 0, 1, -18)
	cTitle.Size = UDim2.new(1, 20, 0, 18)
	cTitle.BackgroundTransparency = 1
	cTitle.Font = UITheme.FontDisplay
	cTitle.Text = "DAILY REWARDS"
	cTitle.TextSize = 12
	cTitle.TextColor3 = C.White
	UITheme.AddTextStroke(cTitle, C.BlueDark, 2)
	cTitle.Parent = chestBtn

	local cTimer = Instance.new("TextLabel")
	cTimer.AnchorPoint = Vector2.new(0.5, 1)
	cTimer.Position = UDim2.new(0.5, 0, 1, 0)
	cTimer.Size = UDim2.new(1, 14, 0, 18)
	cTimer.BackgroundTransparency = 1
	cTimer.Font = UITheme.FontDisplay
	cTimer.Text = "01:15"
	cTimer.TextSize = 14
	cTimer.TextColor3 = C.GoldTop
	UITheme.AddTextStroke(cTimer, C.GoldStroke, 2)
	cTimer.Parent = chestBtn

	UIComponents.AttachButtonJuice(chestBtn, 1.08, 0.92)
	chestBtn.Activated:Connect(function()
		UITheme.PlaySFX("click")
		if onChest then onChest() end
	end)

	-- Gentle continuous wheel rotation
	task.spawn(function()
		while wheelIcon.Parent do
			local inner = wheelIcon:FindFirstChildOfClass("Frame")
			if inner then
				inner.Rotation = (inner.Rotation + 1.2) % 360
			end
			task.wait(0.04)
		end
	end)

	return {
		Root = rail,
		SetChestLabel = function(labelStr)
			cTitle.Text = labelStr
		end,
		Update = function(freeSpinReady, spinTickets, chestRemSec)
			local hasFree = (freeSpinReady == true) or ((tonumber(spinTickets) or 0) > 0)
			freeTag.Visible = hasFree
			if (tonumber(spinTickets) or 0) > 0 and not freeSpinReady then
				freeLbl.Text = "x" .. tostring(spinTickets)
			else
				freeLbl.Text = "FREE!"
			end
			local sec = math.max(0, math.floor(tonumber(chestRemSec) or 0))
			if sec <= 0 then
				cTimer.Text = "CLAIM!"
				cTimer.TextColor3 = C.GreenTop
			else
				cTimer.Text = string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
				cTimer.TextColor3 = C.GoldTop
			end
		end,
	}
end

-- ===== Egg Counter / Collection Card (Image 1 & Image 2) =====

function UIComponents.CreateEggCollectionCard(parent, cfg, onSell)
	local withSell = (cfg.ShowSell == true)
	local card = Instance.new("Frame")
	card.Name = withSell and "EggCollectionHUD" or "EggCounterMenu"
	if cfg.AnchorPoint then card.AnchorPoint = cfg.AnchorPoint end
	card.Position = cfg.Position or UDim2.new(0, 742, 1, -12)
	card.Size = cfg.Size or (withSell and UDim2.new(0, 250, 0, 86) or UDim2.new(0, 214, 0, 70))
	card.BackgroundColor3 = C.PanelBg
	card.BorderSizePixel = 0
	UITheme.AddCorner(card, 16)
	UITheme.AddGradient(card, Color3.fromRGB(246, 251, 255), Color3.fromRGB(214, 234, 252), 90)
	UITheme.AddStroke(card, C.BlueDark, 2.8)
	card.Parent = parent

	UIIcons.Create(card, "egg", UDim2.new(0, 34, 0, 40), UDim2.new(0, 8, 0, 6))

	local headLbl = Instance.new("TextLabel")
	headLbl.Position = UDim2.new(0, 46, 0, 4)
	headLbl.Size = UDim2.new(1, -54, 0, 15)
	headLbl.BackgroundTransparency = 1
	headLbl.Font = UITheme.FontDisplay
	headLbl.Text = withSell and "EGG COLLECTION:" or "EGG COUNTER:"
	headLbl.TextSize = 12
	headLbl.TextXAlignment = Enum.TextXAlignment.Left
	headLbl.TextColor3 = C.BlueBot
	headLbl.Parent = card

	local countLbl = Instance.new("TextLabel")
	countLbl.Position = UDim2.new(0, 46, 0, 17)
	countLbl.Size = UDim2.new(1, -54, 0, 22)
	countLbl.BackgroundTransparency = 1
	countLbl.Font = UITheme.FontDisplay
	countLbl.Text = "0 / 220"
	countLbl.TextSize = 18
	countLbl.TextXAlignment = Enum.TextXAlignment.Left
	countLbl.TextColor3 = C.GoldMid
	UITheme.AddTextStroke(countLbl, C.BlueDark, 1.8)
	countLbl.Parent = card

	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 10, 0, 42)
	track.Size = UDim2.new(1, -20, 0, 13)
	track.BackgroundColor3 = C.TrackBg
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	UITheme.AddCorner(track, 6)
	UITheme.AddStroke(track, C.SlateDark, 1.4)
	track.Parent = card

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0.08, 0, 1, 0)
	fill.BackgroundColor3 = C.GoldMid
	fill.BorderSizePixel = 0
	UITheme.AddCorner(fill, 6)
	UITheme.AddGradient(fill, C.GoldTop, C.GoldBot, 90)
	fill.Parent = track

	if withSell then
		local sellBtn = Instance.new("TextButton")
		sellBtn.AnchorPoint = Vector2.new(0.5, 1)
		sellBtn.Position = UDim2.new(0.5, 0, 1, -5)
		sellBtn.Size = UDim2.new(0, 148, 0, 24)
		sellBtn.BackgroundColor3 = C.GreenMid
		sellBtn.BorderSizePixel = 0
		sellBtn.AutoButtonColor = false
		sellBtn.Font = UITheme.FontDisplay
		sellBtn.Text = "SELL EGGS"
		sellBtn.TextSize = 13
		sellBtn.TextColor3 = C.White
		UITheme.AddCorner(sellBtn, 10)
		UITheme.AddGradient(sellBtn, C.GreenTop, C.GreenBot, 90)
		UITheme.AddStroke(sellBtn, C.GreenStroke, 1.8)
		UITheme.AddTextStroke(sellBtn, C.GreenStroke, 1.4)
		sellBtn.Parent = card
		UIComponents.AttachButtonJuice(sellBtn)
		if onSell then
			sellBtn.Activated:Connect(function()
				UITheme.PlaySFX("reward")
				onSell()
			end)
		end
	end

	return {
		Root = card,
		Update = function(stored, cap, fmtFn)
			stored = math.max(0, tonumber(stored) or 0)
			cap = math.max(1, tonumber(cap) or 220)
			countLbl.Text = UITheme.FormatComma(stored, fmtFn) .. "/" .. UITheme.FormatComma(cap, fmtFn)
			local frac = math.clamp(stored / cap, 0.04, 1)
			TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
				Size = UDim2.new(frac, 0, 1, 0),
			}):Play()
		end,
	}
end

-- ===== Centerpiece Golden-Bezeled "PLAY! ▶" Button (Image 1) =====

function UIComponents.CreateHeroPlayButton(parent, onPlay)
	local bezel = Instance.new("Frame")
	bezel.Name = "PlayBezel"
	bezel.AnchorPoint = Vector2.new(0.5, 0.5)
	bezel.Position = UDim2.new(0.5, 0, 0.5, 0)
	bezel.Size = UDim2.new(0, 292, 0, 98)
	bezel.BackgroundColor3 = C.GoldMid
	bezel.BorderSizePixel = 0
	UITheme.AddCorner(bezel, 28)
	UITheme.AddGradient(bezel, C.GoldTop, C.GoldBot, 90)
	UITheme.AddStroke(bezel, C.GoldStroke, 3.5)
	bezel.Parent = parent

	local btn = Instance.new("TextButton")
	btn.Name = "PlayButton"
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.Position = UDim2.new(0.5, 0, 0.5, 0)
	btn.Size = UDim2.new(1, -14, 1, -14)
	btn.BackgroundColor3 = C.GreenMid
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	UITheme.AddCorner(btn, 22)
	UITheme.AddGradient(btn, C.GreenTop, C.GreenBot, 90)
	UITheme.AddStroke(btn, C.GreenStroke, 2.5)
	UITheme.AddGlossSheen(btn, 20)
	btn.Parent = bezel

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -36, 1, 0)
	lbl.Position = UDim2.new(0, 12, 0, -1)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.FontDisplay
	lbl.Text = "PLAY!  ▶"
	lbl.TextSize = 40
	lbl.TextColor3 = C.White
	lbl.Active = false
	UITheme.AddTextStroke(lbl, C.GreenStroke, 3.2)
	lbl.Parent = btn

	-- Sparkle confetti accents around button
	local confettiCols = { C.GoldTop, Color3.fromRGB(255, 118, 178), Color3.fromRGB(106, 214, 255), C.White }
	for i, pos in ipairs({
		{ 0.10, 0.24 }, { 0.88, 0.22 }, { 0.16, 0.78 }, { 0.84, 0.76 },
	}) do
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.new(pos[1], 0, pos[2], 0)
		dot.Size = UDim2.new(0, 7, 0, 7)
		dot.Rotation = 45
		dot.BackgroundColor3 = confettiCols[i]
		dot.BorderSizePixel = 0
		dot.Active = false
		UITheme.AddCorner(dot, 2)
		dot.Parent = btn
	end

	local sc = Instance.new("UIScale")
	sc.Parent = bezel

	-- Gentle breathing idle pulse
	local idlePulse = TweenService:Create(sc, TweenInfo.new(0.95, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Scale = 1.035,
	})
	idlePulse:Play()

	btn.MouseEnter:Connect(function()
		UITheme.PlaySFX("hover")
		idlePulse:Pause()
		TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.08 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Scale = 1.0 }):Play()
		task.delay(0.16, function()
			if bezel.Parent then idlePulse:Play() end
		end)
	end)
	btn.Activated:Connect(function()
		UITheme.PlaySFX("reward")
		TweenService:Create(sc, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = 0.92 }):Play()
		task.delay(0.08, function()
			TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.05 }):Play()
			if onPlay then onPlay() end
		end)
	end)

	return bezel
end

-- ===== Floating Screen Currency / XP / Unlock Popups =====

function UIComponents.SpawnFloatingPopup(layer, kind, text)
	if not layer or not layer.Parent then return end
	local col = C.GoldMid
	local icon = "coin"
	if kind == "gems" then
		col = C.PurpleMid
		icon = "gem"
	elseif kind == "golden" then
		col = C.GoldTop
		icon = "golden_egg"
	elseif kind == "xp" or kind == "levelup" then
		col = C.BlueMid
		icon = "bolt"
	elseif kind == "boost" then
		col = C.GreenMid
		icon = "bolt"
	end

	local jitterX = (math.random() - 0.5) * 180
	local jitterY = (math.random() - 0.5) * 50

	local chip = Instance.new("Frame")
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = UDim2.new(0.5, jitterX, 0.54, jitterY)
	chip.Size = UDim2.new(0, 190, 0, 36)
	chip.BackgroundColor3 = C.SlateBg
	chip.BackgroundTransparency = 0.12
	chip.BorderSizePixel = 0
	chip.Active = false
	UITheme.AddCorner(chip, 18)
	UITheme.AddStroke(chip, col, 2.5)
	chip.Parent = layer

	UIIcons.Create(chip, icon, UDim2.new(0, 26, 0, 26), UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5))

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 36, 0, 0)
	lbl.Size = UDim2.new(1, -44, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.FontDisplay
	lbl.Text = tostring(text)
	lbl.TextSize = (kind == "levelup") and 17 or 15
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = C.White
	lbl.Active = false
	UITheme.AddTextStroke(lbl, C.BlueDark, 1.8)
	lbl.Parent = chip

	local sc = Instance.new("UIScale")
	sc.Scale = 0.3
	sc.Parent = chip

	TweenService:Create(sc, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.05 }):Play()
	TweenService:Create(chip, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, jitterX, 0.36, jitterY - 40),
	}):Play()

	task.delay(0.85, function()
		if not chip.Parent then return end
		TweenService:Create(chip, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(lbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		for _, d in ipairs(chip:GetDescendants()) do
			if d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			elseif d:IsA("Frame") then
				TweenService:Create(d, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
			elseif d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			end
		end
		task.wait(0.38)
		if chip.Parent then chip:Destroy() end
	end)
end

return UIComponents
