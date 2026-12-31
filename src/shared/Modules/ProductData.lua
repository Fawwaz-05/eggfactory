-- ProductData.lua
-- Robux monetization data. ALL IDs are placeholders (0 = NOT SET YET).
-- The player must create the items in the Roblox Creator Dashboard and paste
-- the real IDs here. Code skips (and reports) any entry with Id == 0.

local ProductData = {}

-- ============ DEVELOPER PRODUCTS (repeat purchase, consumed) ============
ProductData.Products = {
	-- ===== CASH PACKS (instant money) =====
	Cash_1K   = { Id=0, Robux=5,    Type="Cash", Amount=1000,          Name="Starter Cash",     Icon="" },
	Cash_10K  = { Id=0, Robux=25,   Type="Cash", Amount=10000,         Name="Small Cash Pack",  Icon="" },
	Cash_100K = { Id=0, Robux=79,   Type="Cash", Amount=100000,        Name="Medium Cash Pack", Icon="" },
	Cash_1M   = { Id=0, Robux=199,  Type="Cash", Amount=1000000,       Name="Big Cash Pack",    Icon="" },
	Cash_10M  = { Id=0, Robux=399,  Type="Cash", Amount=10000000,      Name="Mega Cash Pack",   Icon="" },
	Cash_100M = { Id=0, Robux=799,  Type="Cash", Amount=100000000,     Name="Ultra Cash Pack",  Icon="" },
	Cash_1B   = { Id=0, Robux=1499, Type="Cash", Amount=1000000000,    Name="Giga Cash Pack",   Icon="" },
	Cash_10B  = { Id=0, Robux=2499, Type="Cash", Amount=10000000000,   Name="Tera Cash Pack",   Icon="" },
	Cash_100B = { Id=0, Robux=3999, Type="Cash", Amount=100000000000,  Name="Omega Cash Pack",  Icon="" },
	Cash_1T   = { Id=0, Robux=7999, Type="Cash", Amount=1000000000000, Name="Cosmic Cash Pack", Icon="" },

	-- ===== INSTANT REBIRTH (skip requirement, keep multiplier) =====
	Rebirth_Instant = { Id=0, Robux=499, Type="InstantRebirth", Name="Instant Rebirth", Icon="" },

	-- ===== LUCK / MULTIPLIER BOOSTS (temporary, 10 min) =====
	Boost_2X_10Min = { Id=0, Robux=99,  Type="MoneyBoost", Multiplier=2, Duration=600, Name="2x Money (10 min)", Icon="" },
	Boost_5X_10Min = { Id=0, Robux=249, Type="MoneyBoost", Multiplier=5, Duration=600, Name="5x Money (10 min)", Icon="" },

	-- ===== EGG VALUE BOOST (permanent for session) =====
	EggBoost_1_5X = { Id=0, Robux=199, Type="EggValueBoost", Multiplier=1.5, Name="+50% Egg Value (permanent)", Icon="" },
}

-- ============ GAME PASSES (one-time purchase, permanent) ============
ProductData.Passes = {
	VIP_2X       = { Id=0, Robux=399,  Type="PermanentMultiplier", Multiplier=2, Name="VIP 2x Money", Icon="" },
	EggValuePass = { Id=0, Robux=299,  Type="EggValueBoost", Multiplier=1.5, Name="Egg Value Pass (+50%)", Icon="" },
	AutoStarter  = { Id=0, Robux=149,  Type="AutoStarter", Name="Auto Starter Chicken", Icon="" },
	ExtraSlots   = { Id=0, Robux=349,  Type="ExtraSlots", SlotsPerZone=5, Name="Extra 5 Slots Per Zone", Icon="" },
	VIP_Lorry    = { Id=0, Robux=499,  Type="StartLorryTier", Tier=3, Name="VIP Lorry (Start Tier 3)", Icon="" },
	VIP_Bundle   = { Id=0, Robux=1299, Type="Bundle", Name="VIP Bundle (All Passes)", Icon="" },
	Includes = nil, -- (set below per entry; kept inline for clarity)
}

ProductData.Passes.VIP_Bundle.Includes = { "VIP_2X", "EggValuePass", "AutoStarter", "ExtraSlots", "VIP_Lorry" }

-- Reverse lookups: real Id -> entry. Populated when the user fills in real IDs.
ProductData.ProductById = {}
ProductData.PassById = {}

return ProductData