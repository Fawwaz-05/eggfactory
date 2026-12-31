-- ModalViews.lua
-- V10 SIMULATOR EDITION: Complete interactive modal views for every Main Menu & In-Game screen:
-- Shop, Pets, Chickens, Upgrades, Daily, Playtime, SpinWheel, Quests, Codes, Inventory,
-- Factory, Trade, Passes, and Settings — 100% wired to server-authoritative gameplay systems!

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimalData = require(ReplicatedStorage.Modules.AnimalData)
local FactoryData = require(ReplicatedStorage.Modules.FactoryData)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local HubData = require(ReplicatedStorage.Modules.HubData)
local LorryData = require(ReplicatedStorage.Modules.LorryData)
local ProductData = require(ReplicatedStorage.Modules.ProductData)
local SimulatorData = require(ReplicatedStorage.Modules.SimulatorData)
local ZoneData = require(ReplicatedStorage.Modules.ZoneData)

local UITheme = require(script.Parent.UITheme)
local UIIcons = require(script.Parent.UIIcons)
local UIComponents = require(script.Parent.UIComponents)

local ModalViews = {}
local C = UITheme.Colors

-- ===== Shared Row & Tab Helpers =====

local function clearBody(container)
	for _, ch in ipairs(container:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") and not ch:IsA("UIGridLayout") then
			ch:Destroy()
		end
	end
end

local function makeSection(parent, text, order, color)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 26)
	lbl.LayoutOrder = order or 0
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.FontDisplay
	lbl.Text = text
	lbl.TextSize = 16
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = color or C.BlueBot
	lbl.Parent = parent
	return lbl
end

local function makeCard(parent, height, order, borderCol)
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, 0, 0, height or 68)
	f.LayoutOrder = order or 0
	f.BackgroundColor3 = C.CardWhite
	f.BorderSizePixel = 0
	UITheme.AddCorner(f, 14)
	UITheme.AddStroke(f, borderCol or C.CardBorder, 2)
	f.Parent = parent
	return f
end

local function makeActionBtn(parent, props, text, enabled, style, onClick)
	local b = Instance.new("TextButton")
	b.Size = props.Size or UDim2.new(0, 156, 0, 40)
	b.Position = props.Position or UDim2.new(1, -12, 0.5, 0)
	b.AnchorPoint = props.AnchorPoint or Vector2.new(1, 0.5)
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Font = UITheme.FontDisplay
	b.Text = text
	b.TextSize = props.TextSize or 14
	UITheme.AddCorner(b, props.Radius or 11)

	if not enabled then
		b.BackgroundColor3 = C.DisabledBg
		b.TextColor3 = C.DisabledText
		UITheme.AddStroke(b, Color3.fromRGB(132, 146, 162), 1.8)
	elseif style == "blue" then
		b.BackgroundColor3 = C.BlueMid
		b.TextColor3 = C.White
		UITheme.AddGradient(b, C.BlueTop, C.BlueBot, 90)
		UITheme.AddStroke(b, C.BlueDark, 2)
		UITheme.AddTextStroke(b, C.BlueDark, 1.5)
	elseif style == "purple" then
		b.BackgroundColor3 = C.PurpleMid
		b.TextColor3 = C.White
		UITheme.AddGradient(b, C.PurpleTop, C.PurpleBot, 90)
		UITheme.AddStroke(b, C.PurpleStroke, 2)
		UITheme.AddTextStroke(b, C.PurpleStroke, 1.5)
	elseif style == "gold" then
		b.BackgroundColor3 = C.GoldMid
		b.TextColor3 = C.White
		UITheme.AddGradient(b, C.GoldTop, C.GoldBot, 90)
		UITheme.AddStroke(b, C.GoldStroke, 2)
		UITheme.AddTextStroke(b, C.GoldStroke, 1.5)
	else
		b.BackgroundColor3 = C.GreenMid
		b.TextColor3 = C.White
		UITheme.AddGradient(b, C.GreenTop, C.GreenBot, 90)
		UITheme.AddStroke(b, C.GreenStroke, 2)
		UITheme.AddTextStroke(b, C.GreenStroke, 1.5)
	end

	b.Parent = parent
	UIComponents.AttachButtonJuice(b)
	if onClick then
		b.Activated:Connect(function()
			UITheme.PlaySFX(enabled and "click" or "error")
			onClick()
		end)
	end
	return b
end

local function makeStandardRow(parent, order, iconName, title, desc, btnText, enabled, style, onClick)
	local card = makeCard(parent, 68, order, enabled and C.BlueMid or C.CardBorder)
	UIIcons.Create(card, iconName or "wrench", UDim2.new(0, 42, 0, 42), UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5))

	local tLbl = Instance.new("TextLabel")
	tLbl.Position = UDim2.new(0, 64, 0, 10)
	tLbl.Size = UDim2.new(1, -244, 0, 22)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = UITheme.FontDisplay
	tLbl.Text = title
	tLbl.TextSize = 16
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd
	tLbl.TextColor3 = C.Ink
	tLbl.Parent = card

	local dLbl = Instance.new("TextLabel")
	dLbl.Position = UDim2.new(0, 64, 0, 34)
	dLbl.Size = UDim2.new(1, -244, 0, 20)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = UITheme.FontMedium
	dLbl.Text = desc
	dLbl.TextSize = 12
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.TextTruncate = Enum.TextTruncate.AtEnd
	dLbl.TextColor3 = C.Muted
	dLbl.Parent = card

	makeActionBtn(card, {}, btnText, enabled, style or "green", onClick)
	return card
end

local function renderSubTabs(ctx, tabs, activeId, onSelect)
	ctx.SetSubBar(true)
	clearBody(ctx.SubBar)

	local sc = Instance.new("ScrollingFrame")
	sc.Size = UDim2.new(1, 0, 1, 0)
	sc.BackgroundTransparency = 1
	sc.BorderSizePixel = 0
	sc.ScrollingDirection = Enum.ScrollingDirection.X
	sc.ScrollBarThickness = 0
	sc.AutomaticCanvasSize = Enum.AutomaticSize.X
	sc.CanvasSize = UDim2.new(0, 0, 0, 0)
	sc.Parent = ctx.SubBar

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = sc

	for _, tab in ipairs(tabs) do
		local sel = (tab.Id == activeId)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0, tab.Width or 106, 0, 32)
		b.BackgroundColor3 = sel and (tab.Color or C.BlueMid) or C.CardSoft
		b.BorderSizePixel = 0
		b.AutoButtonColor = false
		b.Font = UITheme.FontDisplay
		b.Text = tab.Label
		b.TextSize = 13
		b.TextColor3 = sel and C.White or C.Ink
		UITheme.AddCorner(b, 16)
		UITheme.AddStroke(b, sel and C.BlueDark or C.CardBorder, 1.8)
		if sel then UITheme.AddTextStroke(b, C.BlueDark, 1.3) end
		b.Parent = sc
		UIComponents.AttachButtonJuice(b)
		b.Activated:Connect(function()
			UITheme.PlaySFX("click")
			onSelect(tab.Id)
		end)
	end
end

local function getBaseOwned(snap, lvl)
	local o = snap and snap.owned
	if type(o) ~= "table" then return 0 end
	return tonumber(o[lvl] or o[tostring(lvl)]) or 0
end

local function getStarCount(snap, lvl, star)
	local s = snap and snap.starred and (snap.starred[lvl] or snap.starred[tostring(lvl)])
	if type(s) ~= "table" then return 0 end
	return tonumber(s[star] or s[tostring(star)]) or 0
end

-- ===== 1. SHOP (Gem Shop + Boosts + Robux Packs) =====

function ModalViews.RenderShop(ctx)
	local snap = ctx.Snap
	local sim = snap.sim or {}
	local gems = tonumber(sim.gems) or 0
	local perks = sim.gemPerks or {}

	ctx.SetTitle("EGG FACTORY SHOP")
	renderSubTabs(ctx, {
		{ Id = "Gems",  Label = "Gem Shop (" .. gems .. ")", Width = 148, Color = C.PurpleMid },
		{ Id = "Coins", Label = "Coin Packs",                Width = 122, Color = C.GoldMid },
		{ Id = "VIP",   Label = "VIP & Passes",              Width = 128, Color = C.GreenMid },
	}, ctx.State.shopTab, function(id)
		ctx.State.shopTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local order = 1

	if ctx.State.shopTab == "Gems" then
		makeSection(ctx.Body, "SPEND GEMS ON BOOSTS, CAPSULES & PERMANENT PERKS", order, C.PurpleBot) order += 1
		for _, item in ipairs(SimulatorData.GemShop) do
			local ownedPerk = (item.Kind == "Perk") and (perks[item.PerkId] == true)
			local canBuy = (not ownedPerk) and (gems >= item.Gems)
			local icon = (item.Kind == "CashMult" and "coin") or (item.Kind == "Yolks" and "golden_egg") or (item.Kind == "Perk" and "vip") or "gem"
			makeStandardRow(
				ctx.Body,
				order,
				icon,
				item.Name,
				item.Desc,
				ownedPerk and "OWNED!" or (item.Gems .. " Gems"),
				canBuy,
				"purple",
				function()
					ctx.Invoke("RF_SimAction", "buyGemItem", item.Id)
				end
			)
			order += 1
		end

	elseif ctx.State.shopTab == "Coins" then
		makeSection(ctx.Body, "INSTANT ROBUX COIN & MULTIPLIER PACKS", order, C.GoldBot) order += 1
		local keys = { "Boost_2X_10Min", "Boost_5X_10Min", "EggBoost_1_5X", "Rebirth_Instant", "Cash_10K", "Cash_100K", "Cash_1M", "Cash_10M" }
		for _, key in ipairs(keys) do
			local entry = ProductData.Products[key]
			if entry then
				local ready = entry.Id ~= 0
				makeStandardRow(
					ctx.Body,
					order,
					"coin",
					entry.Name,
					ready and ("Instant Developer Product • R$ " .. entry.Robux) or ("R$ " .. entry.Robux .. " (Configure Product ID in ProductData)"),
					ready and ("R$ " .. entry.Robux) or "USE GEMS TAB",
					ready,
					"gold",
					function()
						if ready then
							ctx.Invoke("RF_BuyProduct", "product", key)
						else
							ctx.State.shopTab = "Gems"
							ctx.ForceRebuild()
						end
					end
				)
				order += 1
			end
		end

	else
		ctx.OpenModal("Passes")
	end
end

-- ===== 2. CHICKENS & HABITATS (All 8 Animal Zones, Buy 1x/5x/10x, Merge 5 -> ★, Hatchery) =====

function ModalViews.RenderChickens(ctx)
	local snap = ctx.Snap
	ctx.SetTitle("CHICKENS & HABITATS")

	local tabs = {}
	for _, zId in ipairs(ZoneData.Order) do
		local z = ZoneData.ById[zId]
		local tInfo = AnimalData.Types[z.AnimalType]
		table.insert(tabs, { Id = zId, Label = z.AnimalType, Color = (tInfo and tInfo.Color) or C.BlueMid, Width = 96 })
	end
	renderSubTabs(ctx, tabs, ctx.State.zoneTab, function(id)
		ctx.State.zoneTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local zId = ctx.State.zoneTab
	local zone = ZoneData.ById[zId] or ZoneData.ById.Coop
	local unlocked = snap.zonesUnlocked and snap.zonesUnlocked[zId] == true
	local used = (snap.zoneUsed and snap.zoneUsed[zId]) or 0
	local slots = (snap.zoneSlots and snap.zoneSlots[zId]) or zone.BaseSlots
	local tCol = (AnimalData.Types[zone.AnimalType] and AnimalData.Types[zone.AnimalType].Color) or C.BlueMid

	-- Zone Capacity & Expand / Unlock Banner
	local top = makeCard(ctx.Body, 70, 1, tCol)
	UIIcons.Create(top, "chick", UDim2.new(0, 44, 0, 44), UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5))

	local zTitle = Instance.new("TextLabel")
	zTitle.Position = UDim2.new(0, 64, 0, 10)
	zTitle.Size = UDim2.new(1, -260, 0, 22)
	zTitle.BackgroundTransparency = 1
	zTitle.Font = UITheme.FontDisplay
	zTitle.Text = string.format("%s  (%d / %d Slots)", zone.Name, used, slots)
	zTitle.TextSize = 18
	zTitle.TextXAlignment = Enum.TextXAlignment.Left
	zTitle.TextColor3 = C.Ink
	zTitle.Parent = top

	local zSub = Instance.new("TextLabel")
	zSub.Position = UDim2.new(0, 64, 0, 35)
	zSub.Size = UDim2.new(1, -260, 0, 20)
	zSub.BackgroundTransparency = 1
	zSub.Font = UITheme.FontMedium
	zSub.Text = unlocked
		and ("Tip: Merge 5 identical animals into 1-Star..3-Star to save 4 slots + boost +20% output!")
		or ("Requires $" .. FormatNumber.fmt(zone.UnlockCost) .. " Total Earned (You have $" .. FormatNumber.fmt(snap.totalEarned or 0) .. ")")
	zSub.TextSize = 12
	zSub.TextXAlignment = Enum.TextXAlignment.Left
	zSub.TextTruncate = Enum.TextTruncate.AtEnd
	zSub.TextColor3 = C.Muted
	zSub.Parent = top

	if unlocked then
		local expCost = zone.SlotExpansionCost * slots
		local canExp = (snap.money or 0) >= expCost
		makeActionBtn(top, { Size = UDim2.new(0, 180, 0, 42) }, "+" .. zone.SlotExpansionStep .. " Slots ($" .. FormatNumber.fmt(expCost) .. ")", canExp, "blue", function()
			ctx.Invoke("RF_ExpandSlots", zId)
		end)
	else
		local canUnlock = (snap.totalEarned or 0) >= zone.UnlockCost
		makeActionBtn(top, { Size = UDim2.new(0, 180, 0, 44) }, "UNLOCK HABITAT!", canUnlock, "green", function()
			ctx.Invoke("RF_UnlockZone", zId)
		end)
		return
	end

	-- Buy Quantity & Hatchery Incubator Bar
	local bar = makeCard(ctx.Body, 64, 2, C.PurpleMid)
	local qx = 12
	for _, q in ipairs({ 1, 5, 10 }) do
		local sel = (ctx.State.buyQty == q)
		makeActionBtn(bar, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, qx, 0.5, 0),
			Size = UDim2.new(0, 52, 0, 36),
		}, q .. "x", true, sel and "gold" or "blue", function()
			ctx.State.buyQty = q
			ctx.ForceRebuild()
		end)
		qx += 58
	end

	local hProg = snap.hatchProgress or 0
	local hNeed = snap.eggsPerHatch or FactoryData.EggsPerHatch
	local hPct = snap.hatchDivert or 0

	local hLbl = Instance.new("TextLabel")
	hLbl.Position = UDim2.new(0, 198, 0, 6)
	hLbl.Size = UDim2.new(0, 210, 0, 18)
	hLbl.BackgroundTransparency = 1
	hLbl.Font = UITheme.FontDisplay
	hLbl.Text = string.format("HATCHER: %d/%d EGGS", hProg, hNeed)
	hLbl.TextSize = 12
	hLbl.TextXAlignment = Enum.TextXAlignment.Left
	hLbl.TextColor3 = C.PurpleBot
	hLbl.Parent = bar

	local dx = 198
	for _, pct in ipairs(FactoryData.HatchDivertOptions) do
		local sel = (hPct == pct)
		makeActionBtn(bar, {
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.new(0, dx, 0, 27),
			Size = UDim2.new(0, 52, 0, 28),
			TextSize = 12,
		}, pct .. "%", true, sel and "purple" or "blue", function()
			ctx.Invoke("RF_AnimalAction", "setHatchDivert", pct)
		end)
		dx += 58
	end

	local hatchCost = FactoryData.GetInstantHatchCost(zone.AnimalType, zone.UnlockCost)
	makeActionBtn(bar, { Size = UDim2.new(0, 174, 0, 40), TextSize = 13 }, "Hatch Mutant ($" .. FormatNumber.fmt(hatchCost) .. ")", (snap.money or 0) >= hatchCost, "purple", function()
		ctx.Invoke("RF_AnimalAction", "instantHatch", zId)
	end)

	-- Animal Rows
	local order = 10
	for _, entry in ipairs(AnimalData.Levels) do
		if entry.Type == zone.AnimalType then
			local baseCnt = getBaseOwned(snap, entry.Level)
			local s1 = getStarCount(snap, entry.Level, 1)
			local s2 = getStarCount(snap, entry.Level, 2)
			local s3 = getStarCount(snap, entry.Level, 3)
			local eggVal = AnimalData.GetEggValue(entry.Level, snap.rebirthMultiplier or 1)

			local row = makeCard(ctx.Body, 68, order, tCol)
			order += 1

			local eggCircle = Instance.new("Frame")
			eggCircle.AnchorPoint = Vector2.new(0, 0.5)
			eggCircle.Position = UDim2.new(0, 12, 0.5, 0)
			eggCircle.Size = UDim2.new(0, 42, 0, 46)
			eggCircle.BackgroundColor3 = entry.EggColor
			eggCircle.BorderSizePixel = 0
			UITheme.AddCorner(eggCircle, 21)
			UITheme.AddStroke(eggCircle, C.BlueDark, 2)
			eggCircle.Parent = row

			local ownTxt = "Owned: " .. baseCnt
			if s1 > 0 then ownTxt ..= "  |  1-Star:" .. s1 end
			if s2 > 0 then ownTxt ..= "  |  2-Star:" .. s2 end
			if s3 > 0 then ownTxt ..= "  |  3-Star:" .. s3 end

			local nLbl = Instance.new("TextLabel")
			nLbl.Position = UDim2.new(0, 66, 0, 10)
			nLbl.Size = UDim2.new(0.46, 0, 0, 22)
			nLbl.BackgroundTransparency = 1
			nLbl.Font = UITheme.FontDisplay
			nLbl.Text = string.format("Lv.%d  %s", entry.Level, entry.Name)
			nLbl.TextSize = 16
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			nLbl.TextColor3 = C.Ink
			nLbl.Parent = row

			local sLbl = Instance.new("TextLabel")
			sLbl.Position = UDim2.new(0, 66, 0, 34)
			sLbl.Size = UDim2.new(0.50, 0, 0, 20)
			sLbl.BackgroundTransparency = 1
			sLbl.Font = UITheme.FontMedium
			sLbl.Text = string.format("$%s/egg  •  %.1fs  •  %s", FormatNumber.fmt(eggVal), entry.LaySpeed, ownTxt)
			sLbl.TextSize = 12
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.TextColor3 = C.Muted
			sLbl.Parent = row

			local mergeFrom = (baseCnt >= 5 and 0) or (s1 >= 5 and 1) or (s2 >= 5 and 2) or nil
			if mergeFrom ~= nil then
				makeActionBtn(row, {
					Position = UDim2.new(1, -166, 0.5, 0),
					Size = UDim2.new(0, 112, 0, 40),
					TextSize = 13,
				}, "MERGE 5!", true, "gold", function()
					ctx.Invoke("RF_AnimalAction", "merge", entry.Level, mergeFrom)
				end)
			end

			local cost = entry.Cost * ctx.State.buyQty
			local canBuy = ((snap.money or 0) >= entry.Cost) and (used < slots)
			makeActionBtn(row, {
				Size = UDim2.new(0, 146, 0, 42),
				TextSize = 13,
			}, "BUY " .. ctx.State.buyQty .. "x ($" .. FormatNumber.fmt(cost) .. ")", canBuy, "green", function()
				ctx.Invoke("RF_BuyAnimal", entry.Level, ctx.State.buyQty)
			end)
		end
	end
end

-- ===== 3. PETS & MUTATION COLLECTION (Mutants + Guard Dog + Eggpedia) =====

function ModalViews.RenderPets(ctx)
	local snap = ctx.Snap
	local f = snap.factory or {}
	local sim = snap.sim or {}

	ctx.SetTitle("PETS, MUTATIONS & EGGPEDIA")
	renderSubTabs(ctx, {
		{ Id = "Mutants", Label = "My Mutant Pets", Width = 144, Color = C.PurpleMid },
		{ Id = "Codex",   Label = "Eggpedia (" .. tostring(f.codexCount or 0) .. "/29)", Width = 152, Color = C.BlueMid },
	}, ctx.State.petsTab, function(id)
		ctx.State.petsTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local order = 1

	if ctx.State.petsTab == "Mutants" then
		-- Guard Dog Companion Card
		makeStandardRow(
			ctx.Body,
			order,
			"paw",
			"Loyal Farm Guard Dog",
			f.guardDog and "ON DUTY! Automatically chases away Sneaky Fox thieves for big coin rewards!" or "Adopt a 3D Guard Dog that patrols your farm & auto-chases foxes!",
			f.guardDog and "ACTIVE" or ("$" .. FormatNumber.fmt(FactoryData.GuardDogCost)),
			(not f.guardDog) and ((snap.money or 0) >= FactoryData.GuardDogCost),
			"gold",
			function()
				if not f.guardDog then ctx.Invoke("RF_FactoryAction", "buyGuardDog") end
			end
		)
		order += 1

		-- Quick Mutant Capsule / Instant Hatch
		local capsules = tonumber(sim.inventory and sim.inventory.HatchTicket) or 0
		if capsules > 0 then
			makeStandardRow(
				ctx.Body,
				order,
				"golden_egg",
				"Mutant Egg Capsule (x" .. capsules .. " Owned)",
				"Crack open your capsule now for a guaranteed Shiny / Golden / Crystal / Giant Pet!",
				"HATCH NOW!",
				true,
				"purple",
				function()
					ctx.Invoke("RF_SimAction", "useItem", "HatchTicket")
				end
			)
			order += 1
		else
			local hatchCost = FactoryData.GetInstantHatchCost("Chicken", 0)
			makeStandardRow(
				ctx.Body,
				order,
				"golden_egg",
				"Hatchery Incubator (" .. (snap.hatchProgress or 0) .. "/" .. (snap.eggsPerHatch or 40) .. " Eggs)",
				"Hatch a Shiny (2x), Golden (5x), Crystal (12x), or Giant (25x) Mutant Pet!",
				"HATCH ($" .. FormatNumber.fmt(hatchCost) .. ")",
				(snap.money or 0) >= hatchCost,
				"purple",
				function()
					ctx.Invoke("RF_AnimalAction", "instantHatch", "Coop")
				end
			)
			order += 1
		end

		makeSection(ctx.Body, "ACTIVE MUTANT PETS IN YOUR HABITATS", order, C.PurpleBot) order += 1
		local totalShown = 0
		for _, zId in ipairs(ZoneData.Order) do
			local list = snap.mutations and snap.mutations[zId]
			if type(list) == "table" then
				for _, m in ipairs(list) do
					totalShown += 1
					local aInfo = AnimalData.Get(m.level)
					local mDef = AnimalData.MutationById[m.mut] or AnimalData.Mutations[1]
					makeStandardRow(
						ctx.Body,
						order,
						"paw",
						string.format("%s %s  (%dx Output!)", mDef.Name, aInfo and aInfo.Name or "Pet", mDef.Mult),
						"Roaming in " .. (ZoneData.ById[zId] and ZoneData.ById[zId].Name or zId) .. " • Permanent session multiplier!",
						"EQUIPPED",
						false,
						"purple"
					)
					order += 1
				end
			end
		end
		if totalShown == 0 then
			makeStandardRow(
				ctx.Body,
				order,
				"chick",
				"No Mutant Pets Hatched Yet!",
				"Click HATCH above, spin the Lucky Wheel, or divert 10%-25% eggs in Chickens!",
				"OPEN CHICKENS",
				true,
				"blue",
				function() ctx.OpenModal("Chickens") end
			)
		end

	else
		makeSection(ctx.Body, string.format("EGGPEDIA COLLECTION: %d/29 DISCOVERED  (%.2fx GLOBAL BONUS!)", f.codexCount or 0, f.codexMult or 1), order, C.BlueBot)
		order += 1

		local gridCard = makeCard(ctx.Body, 224, order, C.BlueMid)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 12)
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = gridCard

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0, 118, 0, 34)
		gl.CellPadding = UDim2.new(0, 8, 0, 8)
		gl.Parent = gridCard

		local codex = f.codex or {}
		for _, entry in ipairs(AnimalData.Levels) do
			local got = codex["L" .. entry.Level] == true
			local chip = Instance.new("Frame")
			chip.BackgroundColor3 = got and C.BlueMid or C.DisabledBg
			chip.BorderSizePixel = 0
			UITheme.AddCorner(chip, 8)
			chip.Parent = gridCard

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -8, 1, 0)
			lbl.Position = UDim2.new(0, 4, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.FontDisplay
			lbl.Text = got and ("Lv" .. entry.Level .. " " .. entry.Name) or ("Lv" .. entry.Level .. " ???")
			lbl.TextSize = 11
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.TextColor3 = got and C.White or C.DisabledText
			lbl.Parent = chip
		end
		for _, m in ipairs(AnimalData.Mutations) do
			local got = codex["M_" .. m.Id] == true
			local chip = Instance.new("Frame")
			chip.BackgroundColor3 = got and C.PurpleMid or C.DisabledBg
			chip.BorderSizePixel = 0
			UITheme.AddCorner(chip, 8)
			chip.Parent = gridCard

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -8, 1, 0)
			lbl.Position = UDim2.new(0, 4, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.FontDisplay
			lbl.Text = got and (m.Name .. " (" .. m.Mult .. "x)") or (m.Name .. " ???")
			lbl.TextSize = 11
			lbl.TextColor3 = got and C.White or C.DisabledText
			lbl.Parent = chip
		end
	end
end

-- ===== 4. UPGRADES (Packer, Belt, Silo, Cushions, Lorry Fleet, Train, Chopper, Speed) =====

function ModalViews.RenderUpgrades(ctx)
	local snap = ctx.Snap
	local f = snap.factory or {}
	ctx.SetTitle("FACTORY & LOGISTICS UPGRADES")
	ctx.SetSubBar(false)
	clearBody(ctx.Body)
	local order = 1

	makeSection(ctx.Body, "EGG WASHING, GRADING & CONVEYOR UPGRADES", order) order += 1

	local pCost = f.packerNextCost
	makeStandardRow(ctx.Body, order, "factory", "Egg Wash & Carton Packer: " .. (f.packerName or "Raw Eggs"), string.format("Lv.%d/%d • Multiplies every egg value by %.2fx!", f.packerTier or 0, FactoryData.PackerMaxTier, f.packerMult or 1), pCost and ("$" .. FormatNumber.fmt(pCost)) or "MAX", pCost ~= nil and (snap.money or 0) >= pCost, "green", function()
		ctx.Invoke("RF_FactoryAction", "upgradePacker")
	end) order += 1

	makeStandardRow(ctx.Body, order, "wrench", "High-Speed Conveyor Belts Lv." .. (snap.beltTier or 1), "Belt speed: " .. tostring(snap.beltSpeed or 8) .. " studs/s • Higher egg queue capacity!", snap.beltNextCost and ("$" .. FormatNumber.fmt(snap.beltNextCost)) or "MAX", snap.beltNextCost ~= nil and (snap.money or 0) >= snap.beltNextCost, "green", function()
		ctx.Invoke("RF_UpgradeBelt")
	end) order += 1

	local cCost = f.cushionNextCost
	makeStandardRow(ctx.Body, order, "wrench", "Air-Ride Belt Cushions Lv." .. (f.cushionTier or 0), string.format("Prevents egg cracks on fast belts • %.2fx Grade-A intact bonus!", f.cushionMult or 1), cCost and ("$" .. FormatNumber.fmt(cCost)) or "MAX", cCost ~= nil and (snap.money or 0) >= cCost, "blue", function()
		ctx.Invoke("RF_FactoryAction", "upgradeCushion")
	end) order += 1

	local sCost = f.siloNextCost
	makeStandardRow(ctx.Body, order, "factory", string.format("Cold-Storage Silo Lv.%d (%s / %s)", f.siloTier or 0, FormatNumber.fmtWeight(f.siloWeight or 0), FormatNumber.fmtWeight(f.siloCap or 200)), "Buffers overflow eggs while delivery trucks are on the road!", sCost and ("$" .. FormatNumber.fmt(sCost)) or "MAX", sCost ~= nil and (snap.money or 0) >= sCost, "blue", function()
		ctx.Invoke("RF_FactoryAction", "upgradeSilo")
	end) order += 1

	makeStandardRow(ctx.Body, order, "chick", "Selective Breeding Speed Lv." .. (snap.eggSpeedTier or 0), string.format("All animals lay eggs %.2fx faster!", snap.eggSpeedMult or 1), snap.eggSpeedCost and ("$" .. FormatNumber.fmt(snap.eggSpeedCost)) or "MAX", snap.eggSpeedCost ~= nil and (snap.money or 0) >= snap.eggSpeedCost, "green", function()
		ctx.Invoke("RF_UpgradeEggSpeed")
	end) order += 1

	makeSection(ctx.Body, "DELIVERY FLEET, TRAIN & CARGO CHOPPER", order) order += 1

	local lCost = snap.nextLorryCost
	makeStandardRow(ctx.Body, order, "wrench", string.format("Delivery Truck Capacity Lv.%d (%s)", snap.lorryTier or 1, tostring(snap.lorryPhaseName or "Open Tray")), "Fleet capacity: " .. FormatNumber.fmtWeight(snap.lorryCapacity or 20) .. " across " .. (snap.lorryCount or 1) .. " bay(s)!", lCost and ("$" .. FormatNumber.fmt(lCost)) or "MAX", lCost ~= nil and (snap.money or 0) >= lCost, "green", function()
		ctx.Invoke("RF_UpgradeLorry", 1)
	end) order += 1

	makeStandardRow(ctx.Body, order, "factory", "5-Bay Delivery Terminal Lv." .. (snap.hubTier or 1) .. "/" .. HubData.MaxTier, "Adds more active delivery trucks + terminal loading speed!", snap.hubUpgradeCost and ("$" .. FormatNumber.fmt(snap.hubUpgradeCost)) or "MAX", snap.hubUpgradeCost ~= nil and (snap.money or 0) >= snap.hubUpgradeCost, "blue", function()
		ctx.Invoke("RF_UpgradeHub")
	end) order += 1

	makeStandardRow(ctx.Body, order, "bolt", "Turbo Truck Engines Lv." .. (snap.lorrySpeedTier or 0), string.format("Trucks drive & return %.1fx faster!", snap.lorrySpeedMult or 1), snap.lorrySpeedCost and ("$" .. FormatNumber.fmt(snap.lorrySpeedCost)) or "MAX", snap.lorrySpeedCost ~= nil and (snap.money or 0) >= snap.lorrySpeedCost, "blue", function()
		ctx.Invoke("RF_UpgradeLorrySpeed")
	end) order += 1

	makeStandardRow(ctx.Body, order, "bolt", "Farmer Sprint Boots Lv." .. (snap.walkTier or 1), "Walk speed: " .. tostring(snap.walkSpeed or 16) .. " studs/s", snap.walkNextCost and ("$" .. FormatNumber.fmt(snap.walkNextCost)) or "MAX", snap.walkNextCost ~= nil and (snap.money or 0) >= snap.walkNextCost, "blue", function()
		ctx.Invoke("RF_UpgradeSpeed")
	end) order += 1

	local ti = snap.trainInfo or {}
	if ti.unlocked then
		makeStandardRow(ctx.Body, order, "factory", "Freight Egg Train (" .. (ti.cars or 2) .. " Cars)", FormatNumber.fmtWeight(ti.loadedWeight or 0) .. " / " .. FormatNumber.fmtWeight(ti.capacity or 1000) .. " loaded", ti.carUpgradeCost and ("+2 Cars $" .. FormatNumber.fmt(ti.carUpgradeCost)) or "MAX", ti.carUpgradeCost ~= nil and (snap.money or 0) >= ti.carUpgradeCost, "gold", function()
			ctx.Invoke("RF_UpgradeTrain")
		end) order += 1
	else
		local need = snap.trainUnlockNeed or { lorryPhase = 5, totalEarned = 1e12 }
		local canT = (snap.lorryPhase or 1) >= need.lorryPhase and (snap.totalEarned or 0) >= need.totalEarned
		makeStandardRow(ctx.Body, order, "factory", "Unlock Double-Track Egg Train", "Requires Truck Phase " .. need.lorryPhase .. " & $" .. FormatNumber.fmt(need.totalEarned) .. " earned", "UNLOCK", canT, "gold", function()
			ctx.Invoke("RF_UnlockTrain")
		end) order += 1
	end

	if f.heliUnlocked then
		makeStandardRow(ctx.Body, order, "bolt", "Cargo Air-Freight Chopper Lv." .. (f.heliTier or 1), "+50% Overseas Export Bonus! Capacity: " .. FormatNumber.fmtWeight(f.heliCap or 4000), f.heliNextCost and ("$" .. FormatNumber.fmt(f.heliNextCost)) or "MAX", f.heliNextCost ~= nil and (snap.money or 0) >= f.heliNextCost, "purple", function()
			ctx.Invoke("RF_FactoryAction", "upgradeHeli")
		end)
	else
		local hNeed = snap.heliUnlockNeed or GameConfig.HeliUnlockTotalEarned
		local canH = ti.unlocked and (snap.totalEarned or 0) >= hNeed
		makeStandardRow(ctx.Body, order, "bolt", "Unlock Cargo Air-Freight Helipad", "Requires Egg Train & $" .. FormatNumber.fmt(hNeed) .. " earned (+50% Export Bonus!)", "UNLOCK", canH, "purple", function()
			ctx.Invoke("RF_FactoryAction", "unlockHeli")
		end)
	end
end

-- ===== 5. FACTORY & EMPLOYEES (Machines, Belt Route, Feed, Staff, ATV) =====

function ModalViews.RenderFactory(ctx)
	local snap = ctx.Snap
	local f = snap.factory or {}
	ctx.SetTitle("FACTORY & EMPLOYEES")
	renderSubTabs(ctx, {
		{ Id = "Machines", Label = "Processing Lines", Width = 148, Color = C.BlueMid },
		{ Id = "Staff",    Label = "Employees & Feed", Width = 148, Color = C.GreenMid },
		{ Id = "Fleet",    Label = "Routing & ATV",    Width = 136, Color = C.GoldMid },
	}, ctx.State.factoryTab, function(id)
		ctx.State.factoryTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local order = 1

	if ctx.State.factoryTab == "Machines" then
		makeSection(ctx.Body, string.format("VALUE-ADDED PROCESSING MACHINES  (+%d%% BONUS)", math.floor(((f.machinesMult or 1) - 1) * 100)), order) order += 1
		local machines = f.machines or {}
		for _, m in ipairs(FactoryData.Machines) do
			local owned = machines[m.Id] == true
			makeStandardRow(ctx.Body, order, "factory", m.Name, "Permanently adds +" .. math.floor(m.Bonus * 100) .. "% value to every processed egg!", owned and "ACTIVE" or ("$" .. FormatNumber.fmt(m.Cost)), (not owned) and ((snap.money or 0) >= m.Cost), "green", function()
				if not owned then ctx.Invoke("RF_FactoryAction", "buyMachine", m.Id) end
			end)
			order += 1
		end

	elseif ctx.State.factoryTab == "Staff" then
		makeSection(ctx.Body, "FEED MILL & AUTO-FEEDER", order) order += 1
		makeStandardRow(ctx.Body, order, "chick", "Refill All Habitat Feed Troughs", f.autoFeeder and "Auto-Feeder Silo keeps troughs 100% full forever!" or ((f.feedRemaining or 0) > 0 and ("Well Fed (" .. f.feedRemaining .. "s left) • 1.6x Lay Speed & +25% Egg Value!") or "Troughs empty — refill for free 1.6x Speed!"), f.autoFeeder and "AUTO ON" or "FEED FREE!", not f.autoFeeder, "green", function()
			ctx.Invoke("RF_FactoryAction", "refillFeed")
		end) order += 1

		makeStandardRow(ctx.Body, order, "factory", "Auto-Feeder Grain Silo", "Automatically keeps all 8 habitats well-fed 24/7!", f.autoFeeder and "OWNED" or ("$" .. FormatNumber.fmt(FactoryData.AutoFeederCost)), (not f.autoFeeder) and ((snap.money or 0) >= FactoryData.AutoFeederCost), "blue", function()
			ctx.Invoke("RF_FactoryAction", "buyAutoFeeder")
		end) order += 1

		makeSection(ctx.Body, "3D WALKING FACTORY EMPLOYEES", order) order += 1
		local staff = f.staff or {}
		for _, sDef in ipairs(FactoryData.Staff) do
			local lv = tonumber(staff[sDef.Id]) or 0
			local cost = FactoryData.GetStaffCost(sDef.Id, lv)
			makeStandardRow(ctx.Body, order, "staff", string.format("%s  (Lv.%d/%d)", sDef.Name, lv, sDef.MaxLevel), sDef.Desc, cost and ("HIRE $" .. FormatNumber.fmt(cost)) or "MAX", cost ~= nil and ((snap.money or 0) >= cost), "purple", function()
				ctx.Invoke("RF_FactoryAction", "hireStaff", sDef.Id)
			end)
			order += 1
		end

	else
		makeSection(ctx.Body, "CONVEYOR ROUTING & FARM VEHICLES", order) order += 1
		local bs = snap.beltStatus or {}
		local rCard = makeCard(ctx.Body, 72, order, C.BlueMid) order += 1
		local rLbl = Instance.new("TextLabel")
		rLbl.Position = UDim2.new(0, 14, 0, 8)
		rLbl.Size = UDim2.new(1, -28, 0, 20)
		rLbl.BackgroundTransparency = 1
		rLbl.Font = UITheme.FontDisplay
		rLbl.Text = "Active Belt Priority: " .. tostring(bs.priority or "Balanced")
		rLbl.TextSize = 15
		rLbl.TextXAlignment = Enum.TextXAlignment.Left
		rLbl.TextColor3 = C.Ink
		rLbl.Parent = rCard

		local rx = 14
		for _, mode in ipairs(GameConfig.BeltPriorities) do
			local sel = (bs.priority == mode)
			makeActionBtn(rCard, {
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.new(0, rx, 0, 34),
				Size = UDim2.new(0, 108, 0, 30),
				TextSize = 13,
			}, mode, true, sel and "green" or "blue", function()
				ctx.Invoke("RF_SetBeltPriority", mode)
			end)
			rx += 116
		end

		makeStandardRow(ctx.Body, order, "bolt", "Spawn & Drive Farm Quad ATV", "Zoom across your 900-stud farm at 58 studs/s and auto-grab Golden & Rainbow Eggs!", "RIDE ATV!", true, "gold", function()
			ctx.CloseModal()
			ctx.Invoke("RF_VehicleAction", "spawnATV")
		end) order += 1

		makeStandardRow(ctx.Body, order, "factory", "Dispatch All Loaded Transports", "Immediately sends loaded Lorries, Egg Train & Cargo Chopper to market!", "SEND ALL!", true, "green", function()
			ctx.Invoke("RF_SimAction", "sellEggs")
		end)
	end
end

-- ===== 6. DAILY REWARDS & TIMED PLAYTIME CHESTS =====

function ModalViews.RenderDaily(ctx)
	local snap = ctx.Snap
	local d = snap.daily or { dayIndex = 1, canClaim = false, days = {} }
	local sim = snap.sim or {}

	ctx.SetTitle("DAILY & PLAYTIME REWARDS")
	renderSubTabs(ctx, {
		{ Id = "Calendar", Label = "7-Day Login Gifts", Width = 154, Color = C.GreenMid },
		{ Id = "Playtime", Label = "Timed Chests",      Width = 140, Color = C.GoldMid },
	}, ctx.State.dailyTab, function(id)
		ctx.State.dailyTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local order = 1

	if ctx.State.dailyTab == "Calendar" then
		makeSection(ctx.Body, "7-DAY LOGIN STREAK CALENDAR  (STREAK: " .. tostring(d.streakCount or 0) .. " DAYS)", order) order += 1
		local gridWrap = Instance.new("Frame")
		gridWrap.Size = UDim2.new(1, 0, 0, 268)
		gridWrap.LayoutOrder = order
		gridWrap.BackgroundTransparency = 1
		gridWrap.Parent = ctx.Body

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0, 188, 0, 122)
		gl.CellPadding = UDim2.new(0, 10, 0, 10)
		gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		gl.Parent = gridWrap

		for _, entry in ipairs(d.days or {}) do
			local card = Instance.new("Frame")
			card.BackgroundColor3 = C.CardWhite
			card.BorderSizePixel = 0
			UITheme.AddCorner(card, 14)
			UITheme.AddStroke(card, entry.ready and C.GreenMid or (entry.claimed and C.DisabledBg or C.BlueMid), entry.ready and 3 or 2)
			card.Parent = gridWrap

			local head = Instance.new("Frame")
			head.Size = UDim2.new(1, 0, 0, 28)
			head.BackgroundColor3 = entry.claimed and C.DisabledBg or (entry.ready and C.GreenMid or C.BlueMid)
			head.BorderSizePixel = 0
			UITheme.AddCorner(head, 13)
			head.Parent = card

			local hLbl = Instance.new("TextLabel")
			hLbl.Size = UDim2.new(1, -8, 1, 0)
			hLbl.Position = UDim2.new(0, 4, 0, 0)
			hLbl.BackgroundTransparency = 1
			hLbl.Font = UITheme.FontDisplay
			hLbl.Text = "DAY " .. entry.day .. " • " .. tostring(entry.badge)
			hLbl.TextSize = 12
			hLbl.TextColor3 = C.White
			hLbl.Parent = head

			local tLbl = Instance.new("TextLabel")
			tLbl.Position = UDim2.new(0, 8, 0, 32)
			tLbl.Size = UDim2.new(1, -16, 0, 20)
			tLbl.BackgroundTransparency = 1
			tLbl.Font = UITheme.FontDisplay
			tLbl.Text = entry.title
			tLbl.TextSize = 13
			tLbl.TextColor3 = C.Ink
			tLbl.Parent = card

			local sLbl = Instance.new("TextLabel")
			sLbl.Position = UDim2.new(0, 8, 0, 52)
			sLbl.Size = UDim2.new(1, -16, 0, 30)
			sLbl.BackgroundTransparency = 1
			sLbl.Font = UITheme.FontMedium
			sLbl.Text = entry.summary
			sLbl.TextWrapped = true
			sLbl.TextSize = 11
			sLbl.TextColor3 = C.Muted
			sLbl.Parent = card

			if entry.ready then
				makeActionBtn(card, {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -6),
					Size = UDim2.new(0.84, 0, 0, 28),
					TextSize = 12,
				}, "CLAIM GIFT!", true, "green", function()
					ctx.Invoke("RF_ClaimDaily")
				end)
			else
				local stLbl = Instance.new("TextLabel")
				stLbl.AnchorPoint = Vector2.new(0.5, 1)
				stLbl.Position = UDim2.new(0.5, 0, 1, -7)
				stLbl.Size = UDim2.new(1, 0, 0, 20)
				stLbl.BackgroundTransparency = 1
				stLbl.Font = UITheme.FontDisplay
				stLbl.Text = entry.claimed and "CLAIMED ✓" or "LOCKED"
				stLbl.TextSize = 12
				stLbl.TextColor3 = entry.claimed and C.GreenBot or C.DisabledText
				stLbl.Parent = card
			end
		end

	else
		local curTier = tonumber(sim.chestTier) or 1
		local rem = tonumber(sim.chestRemaining) or 0
		makeSection(ctx.Body, "SESSION PLAYTIME TREASURE CHESTS", order, C.GoldBot) order += 1
		for _, ch in ipairs(SimulatorData.PlaytimeChests) do
			local isCurrent = (ch.Tier == curTier)
			local ready = isCurrent and (rem <= 0)
			local desc = string.format("Coins (%dx Egg) + %d Gems%s%s", ch.CashMult, ch.Gems, (ch.Yolks > 0 and (" + " .. ch.Yolks .. " Golden Egg") or ""), (ch.ItemId and (" + " .. SimulatorData.ItemById[ch.ItemId].Name) or ""))
			local btnTxt = (ch.Tier < curTier) and "OPENED ✓"
				or (ready and "OPEN CHEST!" or (isCurrent and string.format("%02d:%02d", math.floor(rem / 60), rem % 60) or "NEXT"))
			makeStandardRow(ctx.Body, order, "chest", "Chest #" .. ch.Tier .. ": " .. ch.Title, desc, btnTxt, ready, "gold", function()
				if ready then ctx.Invoke("RF_SimAction", "claimChest") end
			end)
			order += 1
		end
	end
end

-- ===== 7. ANIMATED LUCKY SPIN WHEEL =====

local wheelSpinning = false

function ModalViews.RenderSpinWheel(ctx)
	local snap = ctx.Snap
	local sim = snap.sim or {}
	ctx.SetTitle("LUCKY PRIZE WHEEL")
	ctx.SetSubBar(false)
	clearBody(ctx.Body)

	local stage = makeCard(ctx.Body, 310, 1, C.GoldMid)
	stage.BackgroundColor3 = C.CardSoft

	-- Wheel Disc on left-center
	local outerRim = Instance.new("Frame")
	outerRim.AnchorPoint = Vector2.new(0, 0.5)
	outerRim.Position = UDim2.new(0, 28, 0.5, 0)
	outerRim.Size = UDim2.new(0, 244, 0, 244)
	outerRim.BackgroundColor3 = C.GoldMid
	outerRim.BorderSizePixel = 0
	UITheme.AddCorner(outerRim, 122)
	UITheme.AddStroke(outerRim, C.GoldStroke, 4)
	outerRim.Parent = stage

	local disc = Instance.new("Frame")
	disc.Name = "WheelDisc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.new(0.5, 0, 0.5, 0)
	disc.Size = UDim2.new(0, 224, 0, 224)
	disc.BackgroundColor3 = Color3.fromRGB(38, 92, 168)
	disc.BorderSizePixel = 0
	disc.ClipsDescendants = true
	UITheme.AddCorner(disc, 112)
	disc.Parent = outerRim

	-- 4 subtle golden divider lines across diameter (8 equal 45° sectors)
	for dIdx = 0, 3 do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.new(0.5, 0, 0.5, 0)
		line.Size = UDim2.new(0, 3, 1, 0)
		line.Rotation = dIdx * 45 + 22.5
		line.BackgroundColor3 = C.GoldTop
		line.BackgroundTransparency = 0.25
		line.BorderSizePixel = 0
		line.Parent = disc
	end

	-- 8 radial prize badges placed around center (0.5, 0.5) so disc.Rotation spins cleanly!
	for i, p in ipairs(SimulatorData.WheelPrizes) do
		local deg = (i - 1) * 45
		local rad = math.rad(deg - 90)
		local cx = 0.5 + math.cos(rad) * 0.32
		local cy = 0.5 + math.sin(rad) * 0.32

		local badge = Instance.new("Frame")
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.new(cx, 0, cy, 0)
		badge.Size = UDim2.new(0, 58, 0, 44)
		badge.Rotation = deg
		badge.BackgroundColor3 = p.Color
		badge.BorderSizePixel = 0
		badge.ZIndex = 3
		UITheme.AddCorner(badge, 12)
		UITheme.AddStroke(badge, C.BlueDark, 1.8)
		badge.Parent = disc

		local sLbl = Instance.new("TextLabel")
		sLbl.Size = UDim2.new(1, -4, 1, -4)
		sLbl.Position = UDim2.new(0, 2, 0, 2)
		sLbl.BackgroundTransparency = 1
		sLbl.Font = UITheme.FontDisplay
		sLbl.Text = p.Label
		sLbl.TextSize = 10
		sLbl.TextWrapped = true
		sLbl.TextColor3 = C.White
		sLbl.ZIndex = 4
		UITheme.AddTextStroke(sLbl, C.BlueDark, 1.3)
		sLbl.Parent = badge
	end

	local centerCap = Instance.new("Frame")
	centerCap.AnchorPoint = Vector2.new(0.5, 0.5)
	centerCap.Position = UDim2.new(0.5, 0, 0.5, 0)
	centerCap.Size = UDim2.new(0, 52, 0, 52)
	centerCap.BackgroundColor3 = C.GoldTop
	centerCap.BorderSizePixel = 0
	centerCap.ZIndex = 5
	UITheme.AddCorner(centerCap, 26)
	UITheme.AddStroke(centerCap, C.GoldStroke, 3)
	centerCap.Parent = outerRim

	-- Top Red Pointer Arrow
	local pointer = Instance.new("Frame")
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.new(0, 150, 0, 26)
	pointer.Size = UDim2.new(0, 24, 0, 24)
	pointer.Rotation = 45
	pointer.BackgroundColor3 = C.RedMid
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 8
	UITheme.AddCorner(pointer, 4)
	UITheme.AddStroke(pointer, C.RedStroke, 2)
	pointer.Parent = stage

	-- Right Info & Spin Trigger Column
	local freeReady = sim.freeSpinReady == true
	local tickets = tonumber(sim.spinTickets) or 0
	local cd = tonumber(sim.spinCooldown) or 0
	local gems = tonumber(sim.gems) or 0

	local infoTitle = Instance.new("TextLabel")
	infoTitle.Position = UDim2.new(0, 296, 0, 26)
	infoTitle.Size = UDim2.new(1, -316, 0, 30)
	infoTitle.BackgroundTransparency = 1
	infoTitle.Font = UITheme.FontDisplay
	infoTitle.Text = "SPIN FOR RARE PRIZES!"
	infoTitle.TextSize = 22
	infoTitle.TextXAlignment = Enum.TextXAlignment.Left
	infoTitle.TextColor3 = C.Ink
	infoTitle.Parent = stage

	local resultBanner = Instance.new("TextLabel")
	resultBanner.Position = UDim2.new(0, 296, 0, 62)
	resultBanner.Size = UDim2.new(1, -316, 0, 48)
	resultBanner.BackgroundTransparency = 1
	resultBanner.Font = UITheme.FontMedium
	resultBanner.TextWrapped = true
	resultBanner.TextXAlignment = Enum.TextXAlignment.Left
	resultBanner.TextSize = 14
	resultBanner.TextColor3 = C.Muted
	resultBanner.Text = ctx.State.lastWheelResult
		or "Win Coins, up to +80 Gems, Golden Eggs, 2x Potions, or a Rare Mutant Egg Capsule!"
	resultBanner.Parent = stage

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Position = UDim2.new(0, 296, 0, 120)
	statusLbl.Size = UDim2.new(1, -316, 0, 24)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = UITheme.FontDisplay
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextSize = 14
	statusLbl.TextColor3 = C.PurpleBot
	statusLbl.Text = freeReady and "1 FREE SPIN READY NOW!"
		or (tickets > 0 and ("Spin Tickets Owned: x" .. tickets) or string.format("Next Free Spin in %02d:%02d", math.floor(cd / 60), cd % 60))
	statusLbl.Parent = stage

	local canFreeOrTicket = freeReady or (tickets > 0)
	local btnLabel = freeReady and "SPIN FREE!" or (tickets > 0 and ("USE TICKET (x" .. tickets .. ")") or ("SPIN (" .. SimulatorData.GemSpinCost .. " GEMS)"))
	local canSpin = (not wheelSpinning) and (canFreeOrTicket or gems >= SimulatorData.GemSpinCost)

	makeActionBtn(stage, {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 296, 0, 162),
		Size = UDim2.new(0, 230, 0, 54),
		TextSize = 19,
		Radius = 16,
	}, wheelSpinning and "SPINNING..." or btnLabel, canSpin, canFreeOrTicket and "green" or "purple", function()
		if wheelSpinning or not canSpin then return end
		wheelSpinning = true
		local ok, res = ctx.InvokeRaw("RF_SimAction", "spinWheel", not canFreeOrTicket)
		if not ok or type(res) ~= "table" then
			wheelSpinning = false
			ctx.ForceRebuild()
			return
		end
		local slice = tonumber(res.slice) or 1
		local targetAngle = 360 * 5 - ((slice - 1) * 45)
		if disc and disc.Parent then
			disc.Rotation = 0
			local tw = TweenService:Create(disc, TweenInfo.new(2.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Rotation = targetAngle,
			})
			tw:Play()
			tw.Completed:Wait()
		end
		UITheme.PlaySFX("reward")
		ctx.State.lastWheelResult = "WON: " .. tostring(res.summary)
		wheelSpinning = false
		ctx.RefreshAll()
		ctx.ForceRebuild()
	end)
end

-- ===== 8. QUESTS, WHOLESALE CONTRACTS & LIVE EVENTS =====

function ModalViews.RenderQuests(ctx)
	local snap = ctx.Snap
	local w = snap.world or {}

	ctx.SetTitle("QUESTS, ORDERS & LIVE EVENTS")
	renderSubTabs(ctx, {
		{ Id = "Quests",    Label = "Daily Quests",     Width = 134, Color = C.GreenMid },
		{ Id = "Contracts", Label = "Wholesale Orders", Width = 154, Color = C.GoldMid },
		{ Id = "Events",    Label = "Live Events",      Width = 128, Color = C.PurpleMid },
	}, ctx.State.questTab, function(id)
		ctx.State.questTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local order = 1

	if ctx.State.questTab == "Quests" then
		makeSection(ctx.Body, "COMPLETE DAILY QUESTS FOR COINS, GEMS & XP!", order) order += 1
		for _, q in ipairs((snap.quests and snap.quests.quests) or {}) do
			local ready = (not q.claimed) and ((q.progress or 0) >= (q.target or 1))
			makeStandardRow(
				ctx.Body,
				order,
				"clipboard",
				string.format("%s  (%d / %d)", q.title, q.progress or 0, q.target or 1),
				string.format("Reward: +$%s Coins  •  +%d Gems  •  +55 XP", FormatNumber.fmt(q.reward or 1000), q.gems or 15),
				q.claimed and "CLAIMED ✓" or (ready and "CLAIM!" or "IN PROGRESS"),
				ready,
				"green",
				function()
					if ready then ctx.Invoke("RF_ClaimQuest", q.id) end
				end
			)
			order += 1
		end

	elseif ctx.State.questTab == "Contracts" then
		makeSection(ctx.Body, "WHOLESALE BUYER CONTRACTS (COINS + GOLDEN EGGS + 20 GEMS!)", order, C.GoldBot) order += 1
		for _, ct in ipairs(w.contracts or {}) do
			local done = (ct.progress or 0) >= (ct.target or 1)
			makeStandardRow(
				ctx.Body,
				order,
				"factory",
				string.format("%s  (%d / %d)", ct.client, ct.progress or 0, ct.target or 1),
				string.format("%s  •  Pays $%s + %d Golden Egg + 20 Gems!", ct.desc, FormatNumber.fmt(ct.cash or 0), ct.yolks or 1),
				done and "FULFILL!" or "REROLL",
				true,
				done and "green" or "blue",
				function()
					ctx.Invoke("RF_ContractAction", done and "claim" or "reroll", ct.slot)
				end
			)
			order += 1
		end

	else
		makeSection(ctx.Body, "LIVE WORLD & SURPRISE EVENTS", order, C.PurpleBot) order += 1
		local fe = w.funEvent
		if fe then
			local actionable = w.balloonActive or ((w.skyEggsLeft or 0) > 0)
			local actKey = w.balloonActive and "popBalloon" or "catchSkyEgg"
			local btnTxt = w.balloonActive and "POP BALLOON!" or (((w.skyEggsLeft or 0) > 0) and ("CATCH (" .. w.skyEggsLeft .. ")") or "ACTIVE!")
			makeStandardRow(ctx.Body, order, "gift", fe.title .. " (" .. fe.timeLeft .. "s left)", fe.desc, btnTxt, actionable, "purple", function()
				if actionable then ctx.Invoke("RF_VehicleAction", actKey) end
			end)
			order += 1
		else
			makeStandardRow(ctx.Body, order, "gift", "Next Surprise Mini-Event in ~" .. tostring(w.nextFunEventIn or 30) .. "s", "Rotates Rainbow Egg Rain, Lucky Balloon, 2x Party Speed Fever & Star Shower!", "UPCOMING", false, "blue")
			order += 1
		end

		if w.foxActive then
			makeStandardRow(ctx.Body, order, "paw", "Sneaky Fox Near Your Conveyor!", "Chase it away now for a bonus Coin + Gem reward!", "CHASE FOX!", true, "gold", function()
				ctx.Invoke("RF_VehicleAction", "chaseFox")
			end)
			order += 1
		end

		local m = w.market or { title = "Steady Market", desc = "+15% all sales", timeLeft = 0 }
		local we = w.weather or { name = "Sunny Skies", desc = "+20% lay speed", timeLeft = 0 }
		makeStandardRow(ctx.Body, order, "coin", "Market Ticker: " .. m.title, m.desc .. " (" .. m.timeLeft .. "s remaining)", "LIVE", false, "gold") order += 1
		makeStandardRow(ctx.Body, order, "bolt", "Farm Weather: " .. we.name, we.desc .. " (" .. we.timeLeft .. "s remaining)", "LIVE", false, "blue")
	end
end

-- ===== 9. PROMO CODES =====

function ModalViews.RenderCodes(ctx)
	local snap = ctx.Snap
	local sim = snap.sim or {}
	local redeemed = sim.redeemedCodes or {}

	ctx.SetTitle("PROMO CODES")
	ctx.SetSubBar(false)
	clearBody(ctx.Body)

	local boxCard = makeCard(ctx.Body, 118, 1, C.BlueMid)
	UIIcons.Create(boxCard, "bird", UDim2.new(0, 56, 0, 56), UDim2.new(0, 16, 0.5, 0), Vector2.new(0, 0.5))

	local head = Instance.new("TextLabel")
	head.Position = UDim2.new(0, 84, 0, 14)
	head.Size = UDim2.new(1, -100, 0, 24)
	head.BackgroundTransparency = 1
	head.Font = UITheme.FontDisplay
	head.Text = "ENTER SECRET CODE FOR FREE GEMS, COINS & BOOSTS!"
	head.TextSize = 15
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.TextColor3 = C.Ink
	head.Parent = boxCard

	local input = Instance.new("TextBox")
	input.Name = "CodeInput"
	input.Position = UDim2.new(0, 84, 0, 50)
	input.Size = UDim2.new(1, -264, 0, 44)
	input.BackgroundColor3 = C.CardSoft
	input.BorderSizePixel = 0
	input.ClearTextOnFocus = false
	input.Font = UITheme.FontDisplay
	input.PlaceholderText = "Type code here (e.g. EGGFACTORY)..."
	input.PlaceholderColor3 = C.Muted
	input.Text = ctx.State.codeDraft or ""
	input.TextSize = 16
	input.TextColor3 = C.Ink
	UITheme.AddCorner(input, 12)
	UITheme.AddStroke(input, C.BlueMid, 2)
	input.Parent = boxCard

	input:GetPropertyChangedSignal("Text"):Connect(function()
		ctx.State.codeDraft = input.Text
	end)

	makeActionBtn(boxCard, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 50),
		Size = UDim2.new(0, 156, 0, 44),
		TextSize = 16,
	}, "REDEEM!", true, "green", function()
		local txt = input.Text
		ctx.State.codeDraft = ""
		ctx.Invoke("RF_SimAction", "redeemCode", txt)
	end)

	makeSection(ctx.Body, "ACTIVE LAUNCH CODES (CLICK ANY CODE TO AUTO-FILL!)", 2)

	local chipsCard = makeCard(ctx.Body, 130, 3, C.CardBorder)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.Parent = chipsCard

	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(0, 168, 0, 42)
	gl.CellPadding = UDim2.new(0, 10, 0, 10)
	gl.Parent = chipsCard

	for _, code in ipairs(SimulatorData.StarterCodeHints) do
		local used = redeemed[code] == true
		local b = Instance.new("TextButton")
		b.BackgroundColor3 = used and C.DisabledBg or C.BlueMid
		b.BorderSizePixel = 0
		b.AutoButtonColor = false
		b.Font = UITheme.FontDisplay
		b.Text = used and (code .. " ✓") or code
		b.TextSize = 13
		b.TextColor3 = used and C.DisabledText or C.White
		UITheme.AddCorner(b, 10)
		UITheme.AddStroke(b, used and C.CardBorder or C.BlueDark, 1.8)
		b.Parent = chipsCard
		UIComponents.AttachButtonJuice(b)
		b.Activated:Connect(function()
			if used then return end
			UITheme.PlaySFX("click")
			ctx.State.codeDraft = code
			input.Text = code
		end)
	end
end

-- ===== 10. INVENTORY (Consumables, Active Boosts, Stored Stock) =====

function ModalViews.RenderInventory(ctx)
	local snap = ctx.Snap
	local sim = snap.sim or {}
	local inv = sim.inventory or {}
	local f = snap.factory or {}

	ctx.SetTitle("BACKPACK INVENTORY")
	ctx.SetSubBar(false)
	clearBody(ctx.Body)
	local order = 1

	makeSection(ctx.Body, "USABLE ITEMS & BOOST CAPSULES", order) order += 1
	for _, item in ipairs(SimulatorData.InventoryItems) do
		local count = tonumber(inv[item.Id]) or 0
		makeStandardRow(
			ctx.Body,
			order,
			item.Icon or "backpack",
			string.format("%s  (x%d)", item.Name, count),
			item.Desc,
			count > 0 and "USE ITEM!" or "GET IN SHOP",
			true,
			count > 0 and "green" or "blue",
			function()
				if count > 0 then
					ctx.Invoke("RF_SimAction", "useItem", item.Id)
				else
					ctx.State.shopTab = "Gems"
					ctx.OpenModal("Shop")
				end
			end
		)
		order += 1
	end

	makeSection(ctx.Body, "WAREHOUSE STOCK & PERMANENT STATS", order) order += 1
	makeStandardRow(
		ctx.Body,
		order,
		"egg",
		string.format("Factory Egg Stock: %s / %s", UITheme.FormatComma(sim.storedWeight or 0, FormatNumber.fmt), UITheme.FormatComma(sim.maxCapacity or 220, FormatNumber.fmt)),
		string.format("Production: %s/sec  •  Cold Silo: %s  •  Rebirth Mult: x%s", tostring(sim.eggsPerSec or 0), FormatNumber.fmtWeight(f.siloWeight or 0), FormatNumber.fmt(snap.rebirthMultiplier or 1)),
		"SELL STOCK",
		(sim.storedWeight or 0) > 0,
		"green",
		function()
			ctx.Invoke("RF_SimAction", "sellEggs")
		end
	)
end

-- ===== 11. TRADING CENTER (Wholesale Exchange + Neighbor Gift Crates) =====

function ModalViews.RenderTrade(ctx)
	local snap = ctx.Snap
	local sim = snap.sim or {}

	ctx.SetTitle("EGG TRADING & NEIGHBOR EXCHANGE")
	renderSubTabs(ctx, {
		{ Id = "Market",    Label = "Merchant Exchange", Width = 156, Color = C.BlueMid },
		{ Id = "Neighbors", Label = "Plot Neighbors (" .. #(sim.neighbors or {}) .. ")", Width = 160, Color = C.GreenMid },
	}, ctx.State.tradeTab, function(id)
		ctx.State.tradeTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local order = 1

	if ctx.State.tradeTab == "Market" then
		makeSection(ctx.Body, "INSTANT RESOURCE & GEM EXCHANGE", order) order += 1
		for _, off in ipairs(SimulatorData.TradeOffers) do
			makeStandardRow(
				ctx.Body,
				order,
				"trade",
				off.Title,
				"Trade " .. off.GiveText .. "  ➡  Receive " .. off.GetText,
				"TRADE!",
				true,
				"green",
				function()
					ctx.Invoke("RF_SimAction", "tradeOffer", off.Id)
				end
			)
			order += 1
		end
	else
		makeSection(ctx.Body, "SEND GIFT CRATES TO NEIGHBOR FARMERS (+15 GENEROSITY GEMS!)", order) order += 1
		local neighbors = sim.neighbors or {}
		if #neighbors == 0 then
			makeStandardRow(
				ctx.Body,
				order,
				"staff",
				"No Other Farmers in Plots #2-#4 Right Now",
				"Invite friends to join your 4-Plot Neighborhood — or trade with Town Merchants in Tab 1!",
				"MERCHANTS",
				true,
				"blue",
				function()
					ctx.State.tradeTab = "Market"
					ctx.ForceRebuild()
				end
			)
		else
			for _, nb in ipairs(neighbors) do
				makeStandardRow(
					ctx.Body,
					order,
					"gift",
					string.format("%s  [LVL %d]", nb.name, nb.level or 1),
					"Send an Egg Care Crate (+Coins & +5 Hatcher Eggs to them, +15 Gems to you!)",
					"SEND GIFT",
					true,
					"green",
					function()
						ctx.Invoke("RF_SimAction", "giftNeighbor", nb.userId)
					end
				)
				order += 1
			end
		end
	end
end

-- ===== 12. PASSES, REBIRTH LAB & LEADERBOARD =====

function ModalViews.RenderPasses(ctx)
	local snap = ctx.Snap
	local sim = snap.sim or {}
	local perks = sim.gemPerks or {}
	local gems = tonumber(sim.gems) or 0

	ctx.SetTitle("VIP PASSES, REBIRTH LAB & RANKS")
	renderSubTabs(ctx, {
		{ Id = "Passes", Label = "VIP & Perks",   Width = 128, Color = C.GoldMid },
		{ Id = "Lab",    Label = "Rebirth Lab",   Width = 128, Color = C.PurpleMid },
		{ Id = "Ranks",  Label = "Leaderboards",  Width = 136, Color = C.BlueMid },
	}, ctx.State.passesTab, function(id)
		ctx.State.passesTab = id
		ctx.ForceRebuild()
	end)

	clearBody(ctx.Body)
	local order = 1

	if ctx.State.passesTab == "Passes" then
		makeSection(ctx.Body, "UNLOCK PERMANENT VIP PERKS WITH GEMS (NO ROBUX NEEDED!)", order, C.PurpleBot) order += 1
		for _, id in ipairs({ "gem_autocollect", "gem_vipcrown" }) do
			local item = SimulatorData.GemShopById[id]
			local owned = perks[item.PerkId] == true
			makeStandardRow(ctx.Body, order, "vip", item.Name, item.Desc, owned and "ACTIVE ✓" or (item.Gems .. " Gems"), (not owned) and (gems >= item.Gems), "purple", function()
				ctx.Invoke("RF_SimAction", "buyGemItem", item.Id)
			end)
			order += 1
		end

		makeSection(ctx.Body, "ROBUX GAME PASSES", order, C.GoldBot) order += 1
		local ownedPasses = snap.ownedPasses or {}
		local passKeys = { "VIP_2X", "EggValuePass", "AutoStarter", "ExtraSlots", "VIP_Lorry", "VIP_Bundle" }
		for _, key in ipairs(passKeys) do
			local entry = ProductData.Passes[key]
			if entry then
				local owned = ownedPasses[key] == true
				local ready = entry.Id ~= 0
				makeStandardRow(ctx.Body, order, "vip", entry.Name, ready and ("Permanent Game Pass • R$ " .. entry.Robux) or ("R$ " .. entry.Robux .. " (Set real GamePass ID in ProductData to sell)"), owned and "OWNED ✓" or (ready and ("R$ " .. entry.Robux) or "COMING SOON"), (not owned) and ready, "gold", function()
					if ready then ctx.Invoke("RF_BuyProduct", "pass", key) end
				end)
				order += 1
			end
		end

	elseif ctx.State.passesTab == "Lab" then
		local req = snap.rebirthRequirement or 1e9
		local canReb = (snap.totalEarned or 0) >= req
		makeStandardRow(
			ctx.Body,
			order,
			"golden_egg",
			string.format("Rebirth #%d  (x%s Multiplier)", snap.rebirthCount or 0, FormatNumber.fmt(snap.rebirthMultiplier or 1)),
			string.format("Requires $%s Total Earned  •  Awards +%d Golden Eggs!", FormatNumber.fmt(req), snap.rebirthYolkReward or 1),
			canReb and "REBIRTH!" or "LOCKED",
			canReb,
			"purple",
			function()
				if canReb then ctx.Invoke("RF_Rebirth") end
			end
		)
		order += 1

		local yolks = snap.goldenYolks or 0
		makeSection(ctx.Body, "GOLDEN EGG RESEARCH LAB  (YOU HAVE " .. yolks .. " GOLDEN EGGS)", order, C.GoldBot) order += 1
		local lab = snap.labSkills or {}
		for _, sk in ipairs(FactoryData.LabSkills) do
			local lv = tonumber(lab[sk.Id]) or 0
			local cost = FactoryData.GetLabSkillCost(sk.Id, lv)
			makeStandardRow(ctx.Body, order, "golden_egg", string.format("%s  (Lv.%d/%d)", sk.Name, lv, sk.MaxLevel), sk.Desc, cost and (cost .. " Gold Egg") or "MAX", cost ~= nil and yolks >= cost, "gold", function()
				ctx.Invoke("RF_LabAction", "buySkill", sk.Id)
			end)
			order += 1
		end

	else
		local lb = ctx.GetLeaderboard()
		makeSection(ctx.Body, "TOP TYCOON EARNERS", order, C.GoldBot) order += 1
		for i, line in ipairs(lb.money or {}) do
			local c = makeCard(ctx.Body, 40, order, C.GoldMid) order += 1
			local l = Instance.new("TextLabel")
			l.Position = UDim2.new(0, 14, 0, 0)
			l.Size = UDim2.new(1, -28, 1, 0)
			l.BackgroundTransparency = 1
			l.Font = UITheme.FontDisplay
			l.Text = "#" .. i .. "   " .. tostring(line)
			l.TextSize = 15
			l.TextXAlignment = Enum.TextXAlignment.Left
			l.TextColor3 = C.Ink
			l.Parent = c
		end
		makeSection(ctx.Body, "TOP REBIRTH CHAMPIONS", order, C.PurpleBot) order += 1
		for i, line in ipairs(lb.rebirths or {}) do
			local c = makeCard(ctx.Body, 40, order, C.PurpleMid) order += 1
			local l = Instance.new("TextLabel")
			l.Position = UDim2.new(0, 14, 0, 0)
			l.Size = UDim2.new(1, -28, 1, 0)
			l.BackgroundTransparency = 1
			l.Font = UITheme.FontDisplay
			l.Text = "#" .. i .. "   " .. tostring(line)
			l.TextSize = 15
			l.TextXAlignment = Enum.TextXAlignment.Left
			l.TextColor3 = C.Ink
			l.Parent = c
		end
	end
end

-- ===== 13. SETTINGS & MAIN MENU SWITCHER =====

function ModalViews.RenderSettings(ctx)
	local snap = ctx.Snap
	local sim = snap.sim or {}
	local st = sim.settings or { musicOn = true, sfxOn = true, popupsOn = true, cameraFX = true }

	ctx.SetTitle("GAME SETTINGS")
	ctx.SetSubBar(false)
	clearBody(ctx.Body)
	local order = 1

	local toggles = {
		{ Key = "musicOn",  Title = "Playful Farm & Lobby Music",  Desc = "Toggle zone-based ukulele & toybox background music" },
		{ Key = "sfxOn",    Title = "UI & Reward Sound Effects",   Desc = "Toggle button click, hover & reward chimes" },
		{ Key = "popupsOn", Title = "Floating Coin & XP Popups",   Desc = "Show animated +Coins, +Gems & +XP popups on screen" },
		{ Key = "cameraFX", Title = "Cinematic Menu Camera Orbit", Desc = "Orbit camera over your live 3D factory while on Main Menu" },
	}

	for _, t in ipairs(toggles) do
		local isOn = (st[t.Key] ~= false)
		makeStandardRow(ctx.Body, order, "gear", t.Title, t.Desc, isOn and "ON ✓" or "OFF", true, isOn and "green" or "blue", function()
			ctx.Invoke("RF_SimAction", "setSetting", t.Key, not isOn)
		end)
		order += 1
	end

	local autoOn = (sim.autoCollect ~= false)
	makeStandardRow(ctx.Body, order, "factory", "Auto-Collect & Auto-Dispatch Trucks", "Automatically sends loaded delivery trucks & drains Cold Silo", autoOn and "AUTO ON ✓" or "AUTO OFF", true, autoOn and "green" or "blue", function()
		ctx.Invoke("RF_SimAction", "setAutoCollect", not autoOn)
	end)
	order += 1

	if ctx.IsInMainMenu() then
		makeStandardRow(ctx.Body, order, "chick", "Enter Your Egg Factory", "Close menu and jump straight into your 3D farm!", "PLAY NOW ▶", true, "green", function()
			ctx.CloseModal()
			ctx.EnterGameplay()
		end)
	else
		makeStandardRow(ctx.Body, order, "factory", "Return to Front Main Menu", "Switch back to the showcase Main Menu screen anytime!", "MAIN MENU", true, "gold", function()
			ctx.CloseModal()
			ctx.OpenMainMenu()
		end)
	end
end

return ModalViews
