-- SimulatorData.lua
-- V10 SIMULATOR EDITION: Shared configuration for Player Level/XP, Gems, Lucky Spin Wheel,
-- Playtime Gift Chests, Promo Codes metadata, Consumable Inventory, Gem Shop, and Market Trading.

local SimulatorData = {}

-- ===== Player Level & XP Curve =====
SimulatorData.MaxLevel = 100

function SimulatorData.GetXPForLevel(level)
	local lv = math.clamp(math.floor(tonumber(level) or 1), 1, SimulatorData.MaxLevel)
	return math.floor(100 * (1.26 ^ (lv - 1)) + 0.5)
end

function SimulatorData.GetLevelGemReward(level)
	local lv = math.max(1, math.floor(tonumber(level) or 1))
	return math.min(120, 15 + lv * 5)
end

-- ===== Overdrive ("SPEED UP [⚡]") =====
SimulatorData.OverdriveDuration = 20
SimulatorData.OverdriveCooldown = 45
SimulatorData.OverdriveSpeedMult = 1.75
SimulatorData.OverdriveGemCost = 15

-- ===== Lucky Spin Wheel (8 Slices) =====
SimulatorData.WheelCooldownSeconds = 600 -- 1 free spin every 10 minutes (first spin is immediate!)
SimulatorData.GemSpinCost = 35

SimulatorData.WheelPrizes = {
	{ Index = 1, Id = "coins_s",  Label = "COINS",      Sub = "250x Egg",  Color = Color3.fromRGB(255, 198, 45),  Weight = 24, Kind = "CashMult",   Mult = 250 },
	{ Index = 2, Id = "gems_25",  Label = "+25 GEMS",   Sub = "Gems",      Color = Color3.fromRGB(198, 88, 255),  Weight = 20, Kind = "Gems",       Amount = 25 },
	{ Index = 3, Id = "boost_2x", Label = "2X SPEED",   Sub = "3 Min",     Color = Color3.fromRGB(64, 186, 255),  Weight = 16, Kind = "Item",       ItemId = "BoostPotion", Amount = 1 },
	{ Index = 4, Id = "hatch_8",  Label = "+8 EGGS",    Sub = "Hatcher",   Color = Color3.fromRGB(82, 214, 105),  Weight = 15, Kind = "HatchEggs",  Amount = 8 },
	{ Index = 5, Id = "coins_m",  Label = "BIG COINS",  Sub = "800x Egg",  Color = Color3.fromRGB(255, 138, 48),  Weight = 11, Kind = "CashMult",   Mult = 800 },
	{ Index = 6, Id = "yolk_1",   Label = "GOLD EGG",   Sub = "+1 Token",  Color = Color3.fromRGB(255, 222, 75),  Weight = 7,  Kind = "Yolks",      Amount = 1 },
	{ Index = 7, Id = "gems_80",  Label = "+80 GEMS",   Sub = "Jackpot!",  Color = Color3.fromRGB(255, 88, 162),  Weight = 5,  Kind = "Gems",       Amount = 80 },
	{ Index = 8, Id = "mutant",   Label = "MUTANT!",    Sub = "Rare Pet",  Color = Color3.fromRGB(116, 92, 255),  Weight = 2,  Kind = "Item",       ItemId = "HatchTicket", Amount = 1 },
}

-- ===== Timed Playtime Treasure Chests =====
SimulatorData.PlaytimeChests = {
	{ Tier = 1, WaitSec = 75,  Title = "Bronze Barn Chest",   CashMult = 160,  Gems = 15, Yolks = 0, ItemId = nil },
	{ Tier = 2, WaitSec = 150, Title = "Silver Coop Chest",   CashMult = 360,  Gems = 25, Yolks = 0, ItemId = "BoostPotion" },
	{ Tier = 3, WaitSec = 240, Title = "Golden Crate Chest",  CashMult = 720,  Gems = 40, Yolks = 0, ItemId = "SpinTicket" },
	{ Tier = 4, WaitSec = 330, Title = "Crystal Silo Chest",  CashMult = 1300, Gems = 60, Yolks = 1, ItemId = "SuperFeed" },
	{ Tier = 5, WaitSec = 420, Title = "Royal Tycoon Chest",  CashMult = 2200, Gems = 90, Yolks = 1, ItemId = "HatchTicket" },
	{ Tier = 6, WaitSec = 540, Title = "Mythic Egg Jackpot",  CashMult = 4200, Gems = 150,Yolks = 2, ItemId = "HatchTicket" },
}

-- ===== Consumable Inventory Items =====
SimulatorData.InventoryItems = {
	{
		Id = "BoostPotion",
		Name = "2x Turbo Potion",
		Badge = "2X BOOST",
		Desc = "Activates 2x Coin & Production Boost for 3 minutes!",
		Color = Color3.fromRGB(72, 184, 255),
		Icon = "bolt",
	},
	{
		Id = "SpinTicket",
		Name = "Lucky Wheel Ticket",
		Badge = "FREE SPIN",
		Desc = "Grants 1 instant free spin on the Lucky Prize Wheel!",
		Color = Color3.fromRGB(255, 112, 182),
		Icon = "wheel",
	},
	{
		Id = "HatchTicket",
		Name = "Mutant Egg Capsule",
		Badge = "RARE PET",
		Desc = "Instantly hatches a Shiny/Golden/Crystal/Giant pet in your top habitat!",
		Color = Color3.fromRGB(168, 102, 255),
		Icon = "paw",
	},
	{
		Id = "SuperFeed",
		Name = "Golden Grain Sack",
		Badge = "1.6X FEED",
		Desc = "Refills all farm troughs to 100% + grants +250 Player XP!",
		Color = Color3.fromRGB(92, 208, 108),
		Icon = "chick",
	},
}
SimulatorData.ItemById = {}
for _, it in ipairs(SimulatorData.InventoryItems) do
	SimulatorData.ItemById[it.Id] = it
end

-- ===== Gem Shop & F2P VIP Perks =====
SimulatorData.GemShop = {
	{ Id = "gem_coins",       Name = "Mega Coin Pouch",        Desc = "Instant Coins (1,200x your top Egg Value, min $5K)", Gems = 40,  Color = Color3.fromRGB(255, 198, 45), Kind = "CashMult", Mult = 1200, MinCash = 5000 },
	{ Id = "gem_boost",       Name = "2x Turbo Potion",        Desc = "Adds 1x 2x Coin & Speed Potion (3m) to Inventory",   Gems = 30,  Color = Color3.fromRGB(72, 184, 255), Kind = "Item", ItemId = "BoostPotion", Amount = 1 },
	{ Id = "gem_spin",        Name = "Lucky Spin Ticket",      Desc = "Adds 1x Spin Wheel Ticket to Inventory",             Gems = 35,  Color = Color3.fromRGB(255, 112, 182),Kind = "Item", ItemId = "SpinTicket",  Amount = 1 },
	{ Id = "gem_hatch",       Name = "Mutant Egg Capsule",     Desc = "Hatches a guaranteed mutated pet anytime!",          Gems = 75,  Color = Color3.fromRGB(168, 102, 255),Kind = "Item", ItemId = "HatchTicket", Amount = 1 },
	{ Id = "gem_yolk",        Name = "Golden Egg Token",       Desc = "+1 Golden Egg for the Rebirth Research Lab!",        Gems = 90,  Color = Color3.fromRGB(255, 168, 36), Kind = "Yolks", Amount = 1 },
	{ Id = "gem_autocollect", Name = "Auto-Manager Perk",      Desc = "Permanent +20% XP & smart Silo/Truck Auto-Dispatch!",Gems = 150, Color = Color3.fromRGB(76, 208, 112), Kind = "Perk", PerkId = "AutoPerk" },
	{ Id = "gem_vipcrown",    Name = "Golden VIP Crown Perk",  Desc = "Permanent VIP Badge + +25% Coin Multiplier!",        Gems = 300, Color = Color3.fromRGB(255, 196, 42), Kind = "Perk", PerkId = "VIPCrown" },
}
SimulatorData.GemShopById = {}
for _, g in ipairs(SimulatorData.GemShop) do
	SimulatorData.GemShopById[g.Id] = g
end

-- ===== Wholesale Trading & Exchange Offers =====
SimulatorData.TradeOffers = {
	{ Id = "tr_hatch_gems", Title = "Hatcher Egg Export",   GiveText = "15 Hatcher Eggs",  GetText = "+35 Gems",              Color = Color3.fromRGB(186, 98, 255) },
	{ Id = "tr_yolk_gems",  Title = "Golden Egg Broker",    GiveText = "1 Golden Egg",     GetText = "+65 Gems",              Color = Color3.fromRGB(255, 192, 48) },
	{ Id = "tr_gems_yolk",  Title = "Royal Yolk Mint",      GiveText = "85 Gems",          GetText = "+1 Golden Egg",         Color = Color3.fromRGB(255, 148, 42) },
	{ Id = "tr_coins_pack", Title = "Farmer Supply Bundle", GiveText = "Coins (350x Egg)", GetText = "+1 Grain Sack & +15 Gems", Color = Color3.fromRGB(82, 204, 112) },
}

-- Public starter promo codes shown as friendly hints in the Codes window
SimulatorData.StarterCodeHints = {
	"EGGFACTORY",
	"GOLDENYOLK",
	"SUPERCHICK",
	"MEGAFARM",
	"WELCOME2026",
}

return SimulatorData
