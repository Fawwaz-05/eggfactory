-- FactoryData.lua
-- Central data definitions for all V8 Factory, Logistics, Husbandry, Economy & Lab features.

local FactoryData = {}

-- Idea #1: Egg Grader & Carton Packer (Lv 0-10)
FactoryData.PackerMaxTier = 10
FactoryData.PackerNames = {
	[0] = "Raw Loose Eggs",
	[1] = "Washed Grade-B",
	[2] = "Candled Grade-A",
	[3] = "6-Egg Carton",
	[4] = "12-Egg Carton",
	[5] = "24-Egg Tray",
	[6] = "Farm Wooden Crate",
	[7] = "Sealed Export Crate",
	[8] = "Insulated Cold Box",
	[9] = "Shrink-Wrap Pallet",
	[10] = "Royal Gold Pallet",
}
function FactoryData.GetPackerMult(tier)
	local t = math.clamp(math.floor(tonumber(tier) or 0), 0, FactoryData.PackerMaxTier)
	return 1 + t * 0.18 -- up to 2.8x at Lv10
end
function FactoryData.GetPackerCost(tier)
	local t = math.clamp(math.floor(tonumber(tier) or 0), 0, FactoryData.PackerMaxTier)
	if t >= FactoryData.PackerMaxTier then return nil end
	return math.floor(3500 * (3.2 ^ t) + 0.5)
end

-- Idea #2: Value-Added Factory Processing Machines (stacking bonus!)
FactoryData.Machines = {
	{ Id = "MayoVat",     Name = "Mayonnaise Vat",         Emoji = "🫙", Bonus = 0.35, Cost = 250000,       Color = Color3.fromRGB(255, 245, 200) },
	{ Id = "Pasteurizer", Name = "Liquid Egg Pasteurizer", Emoji = "🧪", Bonus = 0.55, Cost = 18000000,     Color = Color3.fromRGB(120, 210, 255) },
	{ Id = "Bakery",      Name = "Golden Cake Bakery",     Emoji = "🍰", Bonus = 0.85, Cost = 2500000000,   Color = Color3.fromRGB(255, 175, 95)  },
	{ Id = "Gourmet",     Name = "Royal Omelette Kitchen", Emoji = "🍳", Bonus = 1.25, Cost = 450000000000, Color = Color3.fromRGB(255, 215, 70)  },
}
FactoryData.MachineById = {}
for _, m in ipairs(FactoryData.Machines) do FactoryData.MachineById[m.Id] = m end

function FactoryData.GetMachinesMult(unlockedMachines)
	local mult = 1
	if type(unlockedMachines) == "table" then
		for _, m in ipairs(FactoryData.Machines) do
			if unlockedMachines[m.Id] then
				mult += m.Bonus
			end
		end
	end
	return mult -- up to 4.0x with all 4 lines active!
end

-- Idea #4: Cold-Storage Silo Buffer (Lv 0-10)
FactoryData.SiloMaxTier = 10
function FactoryData.GetSiloCapacity(tier)
	local t = math.clamp(math.floor(tonumber(tier) or 0), 0, FactoryData.SiloMaxTier)
	if t == 0 then return 200 end -- starter mini-cooler buffer so eggs aren't wasted!
	return math.floor(600 * (1.75 ^ (t - 1)) + 0.5) -- up to ~93,000 kg (93 t)
end
function FactoryData.GetSiloCost(tier)
	local t = math.clamp(math.floor(tonumber(tier) or 0), 0, FactoryData.SiloMaxTier)
	if t >= FactoryData.SiloMaxTier then return nil end
	return math.floor(6000 * (3.0 ^ t) + 0.5)
end

-- Idea #5: Cargo Air-Freight Helipad (Tier 3 Transport)
FactoryData.HeliMaxTier = 8
FactoryData.HeliExportMult = 1.5 -- +50% International Export price bonus!
FactoryData.HeliIdleDepartSeconds = 14
function FactoryData.GetHeliCapacity(tier)
	local t = math.clamp(math.floor(tonumber(tier) or 1), 1, FactoryData.HeliMaxTier)
	return math.floor(4000 * (1.5 ^ (t - 1)) + 0.5) -- 4 t -> 68 t
end
function FactoryData.GetHeliUpgradeCost(tier)
	local t = math.clamp(math.floor(tonumber(tier) or 1), 1, FactoryData.HeliMaxTier)
	if t >= FactoryData.HeliMaxTier then return nil end
	return math.floor(2e13 * (3.5 ^ (t - 1)) + 0.5)
end

-- Idea #6: Feed Mill & Auto-Feeder Silo
FactoryData.FeedDuration = 180 -- 3 minutes full trough
FactoryData.FeedLaySpeedMult = 1.6 -- 60% faster laying when fed
FactoryData.FeedValueMult = 1.25 -- +25% Happy Animal egg value
FactoryData.AutoFeederCost = 250000

-- Idea #7: Incubator & Hatchery
FactoryData.HatchDivertOptions = { 0, 10, 25 } -- % of laid eggs diverted to incubator progress
FactoryData.EggsPerHatch = 40 -- 40 diverted eggs = 1 free mutation hatch!
function FactoryData.GetInstantHatchCost(animalType, zoneUnlockCost)
	return math.max(5000, math.floor((tonumber(zoneUnlockCost) or 0) * 0.15 + 5000))
end

-- Idea #9: Egg Fragility & Rubber Cushion / Air-Ride Suspension (Lv 0-5)
FactoryData.CushionMaxTier = 5
function FactoryData.GetCrackChance(beltTier, cushionTier)
	local bt = tonumber(beltTier) or 1
	local ct = math.clamp(math.floor(tonumber(cushionTier) or 0), 0, FactoryData.CushionMaxTier)
	if bt < 3 or ct >= 5 then return 0 end
	local raw = 0.03 + (bt - 3) * 0.015 -- up to 13.5% on fast uncushioned belts
	return math.max(0, raw - ct * 0.03)
end
function FactoryData.GetCushionIntactMult(cushionTier)
	local ct = math.clamp(math.floor(tonumber(cushionTier) or 0), 0, FactoryData.CushionMaxTier)
	return 1 + ct * 0.05 -- +25% Grade-A Intact premium at Lv5
end
function FactoryData.GetCushionCost(cushionTier)
	local ct = math.clamp(math.floor(tonumber(cushionTier) or 0), 0, FactoryData.CushionMaxTier)
	if ct >= FactoryData.CushionMaxTier then return nil end
	return math.floor(4000 * (3.6 ^ ct) + 0.5)
end

-- Idea #10: Wholesale Contracts
FactoryData.Contracts = {
	{ Id = "c_market",  Client = "Town Supermarket",  Emoji = "🏪", Stat = "eggsShipped", Target = 45,  CashMult = 900,  Yolks = 1, Desc = "Ship 45 graded eggs" },
	{ Id = "c_bakery",  Client = "Golden Bakery",     Emoji = "🥐", Stat = "eggsShipped", Target = 120, CashMult = 2400, Yolks = 1, Desc = "Ship 120 bakery eggs" },
	{ Id = "c_express", Client = "Express Logistics", Emoji = "🚛", Stat = "sellTrips",   Target = 3,   CashMult = 1800, Yolks = 1, Desc = "Complete 3 transport trips" },
	{ Id = "c_freight", Client = "National Freight",  Emoji = "🚂", Stat = "sellTrips",   Target = 6,   CashMult = 3800, Yolks = 2, Desc = "Complete 6 transport trips" },
	{ Id = "c_hatch",   Client = "Genetics Institute",Emoji = "🧬", Stat = "hatches",     Target = 1,   CashMult = 2200, Yolks = 2, Desc = "Hatch 1 mutated animal" },
	{ Id = "c_banquet", Client = "Royal Palace Chef", Emoji = "👑", Stat = "eggsShipped", Target = 250, CashMult = 5500, Yolks = 3, Desc = "Deliver 250 banquet eggs" },
}

-- Idea #11: Dynamic Market Ticker (rotating 3-min surges)
FactoryData.MarketDuration = 180
FactoryData.MarketEvents = {
	{ Id = "Normal",    Title = "Steady Farm Market",       Emoji = "📊", Types = {},                           Transport = nil,    Mult = 1.15, Desc = "+15% all egg sales" },
	{ Id = "Breakfast", Title = "Morning Breakfast Rush!",  Emoji = "🍳", Types = { Chicken=true, Duck=true },   Transport = nil,    Mult = 2.25, Desc = "2.25x Chicken & Duck eggs" },
	{ Id = "Wetlands",  Title = "Coastal Gourmet Boom!",   Emoji = "🌊", Types = { Crocodile=true, Turtle=true },Transport = nil,   Mult = 2.5,  Desc = "2.5x Croc & Turtle eggs" },
	{ Id = "Jurassic",  Title = "Museum Fossil Expo!",      Emoji = "🦖", Types = { Dinosaur=true },             Transport = nil,    Mult = 2.5,  Desc = "2.5x Dinosaur eggs" },
	{ Id = "Mythic",    Title = "Royal Dragon Festival!",   Emoji = "🐉", Types = { Dragon=true },               Transport = nil,    Mult = 3.0,  Desc = "3.0x Dragon eggs" },
	{ Id = "Apex",      Title = "Sky & Jungle Surge!",      Emoji = "🦅", Types = { Eagle=true, Python=true },   Transport = nil,    Mult = 2.5,  Desc = "2.5x Eagle & Python eggs" },
	{ Id = "RailBoom",  Title = "Rail Freight Subsidy!",    Emoji = "🚂", Types = {},                           Transport = "Train", Mult = 2.0, Desc = "2.0x all Train payouts" },
	{ Id = "AirBoom",   Title = "Global Air Export Boom!",  Emoji = "🚁", Types = {},                           Transport = "Heli",  Mult = 2.25,Desc = "2.25x all Cargo Heli payouts" },
}

-- Idea #12: Weather & Day/Night Cycles (rotating every 150s)
FactoryData.WeatherDuration = 150
FactoryData.WeatherTypes = {
	{ Id = "Sunny",       Name = "Sunny Skies",   Emoji = "☀️", Clock = 11.5, BoostTypes = { Chicken=true, Eagle=true },            LayMult = 1.20, MoonlitChance = 0,    Desc = "+20% Chicken & Eagle lay speed" },
	{ Id = "Rainstorm",   Name = "Warm Rain",     Emoji = "🌧️", Clock = 15.0, BoostTypes = { Duck=true, Crocodile=true, Turtle=true }, LayMult = 1.35, MoonlitChance = 0, Desc = "+35% Duck, Croc & Turtle lay speed" },
	{ Id = "Heatwave",    Name = "Volcanic Heat", Emoji = "🔥", Clock = 13.5, BoostTypes = { Dinosaur=true, Dragon=true, Python=true }, LayMult = 1.35, MoonlitChance = 0, Desc = "+35% Dino, Dragon & Python lay speed" },
	{ Id = "StarryNight", Name = "Starry Night",  Emoji = "🌙", Clock = 21.5, BoostTypes = {},                                    LayMult = 1.15, MoonlitChance = 0.08, Desc = "+15% lay speed & 8% 5x Moonlit Eggs!" },
}

-- Idea #13: Farm Guard Dog & Fox Pest
FactoryData.GuardDogCost = 75000
FactoryData.FoxInterval = { 85, 135 } -- seconds between sneaky fox visits

-- Idea #14: Hired NPC Staff (Collector, Mechanic, Breeder)
FactoryData.Staff = {
	{ Id = "Collector", Name = "Farmhand Collector", Emoji = "👨‍🌾", MaxLevel = 5, BaseCost = 15000,  Growth = 4.0, Desc = "+20%/lv belt & silo speed",     Color = Color3.fromRGB(76, 175, 80) },
	{ Id = "Mechanic",  Name = "Dock Mechanic",      Emoji = "🔧", MaxLevel = 5, BaseCost = 35000,  Growth = 4.2, Desc = "+20%/lv lorry/train/heli speed",Color = Color3.fromRGB(52, 152, 219) },
	{ Id = "Breeder",   Name = "Master Breeder",     Emoji = "🧬", MaxLevel = 5, BaseCost = 90000,  Growth = 4.5, Desc = "+30%/lv rare mutation luck",    Color = Color3.fromRGB(171, 71, 188) },
}
FactoryData.StaffById = {}
for _, s in ipairs(FactoryData.Staff) do FactoryData.StaffById[s.Id] = s end
function FactoryData.GetStaffCost(staffId, currentLevel)
	local def = FactoryData.StaffById[staffId]
	if not def then return nil end
	local lv = math.clamp(math.floor(tonumber(currentLevel) or 0), 0, def.MaxLevel)
	if lv >= def.MaxLevel then return nil end
	return math.floor(def.BaseCost * (def.Growth ^ lv) + 0.5)
end

-- Idea #15: Rebirth Skill Tree ("Egg Research Lab" — spent with Golden Yolk Tokens)
FactoryData.LabSkills = {
	{ Id = "StarterFlock",   Name = "Starter Flock",    Emoji = "🐣", MaxLevel = 3, BaseCost = 1, StepCost = 2, Desc = "Start rebirth with Lv2/3/4 Hens + $5K/$25K/$150K" },
	{ Id = "BeltMemory",     Name = "Belt Memory",      Emoji = "⚙️", MaxLevel = 1, BaseCost = 3, StepCost = 3, Desc = "Keep Belt, Cushion & Silo tiers on Rebirth" },
	{ Id = "FleetPermit",    Name = "Fleet Permit",     Emoji = "🚚", MaxLevel = 3, BaseCost = 2, StepCost = 2, Desc = "Start rebirth with Hub Lv2 / Lv3 / Lv4" },
	{ Id = "GoldenGenetics", Name = "Golden Genetics",  Emoji = "🟡", MaxLevel = 10,BaseCost = 1, StepCost = 1, Desc = "+50% permanent Egg Value per level" },
	{ Id = "TurboLogistics", Name = "Turbo Logistics",  Emoji = "🚀", MaxLevel = 5, BaseCost = 2, StepCost = 1, Desc = "+25% permanent Lorry/Train/Heli speed per level" },
	{ Id = "AutoManager",    Name = "Farm Auto-Manager",Emoji = "🤖", MaxLevel = 1, BaseCost = 4, StepCost = 4, Desc = "Auto-refills Feed Troughs & auto-claims Daily Quests" },
}
FactoryData.LabById = {}
for _, sk in ipairs(FactoryData.LabSkills) do FactoryData.LabById[sk.Id] = sk end
function FactoryData.GetLabSkillCost(skillId, currentLevel)
	local sk = FactoryData.LabById[skillId]
	if not sk then return nil end
	local lv = math.clamp(math.floor(tonumber(currentLevel) or 0), 0, sk.MaxLevel)
	if lv >= sk.MaxLevel then return nil end
	return sk.BaseCost + lv * sk.StepCost
end

-- Idea #16: Eggpedia / Collection Codex Milestones (25 Levels + 4 Mutations = 29 entries)
FactoryData.CodexMilestones = {
	{ Count = 5,  Bonus = 0.15, Title = "Novice Collector (+15%)" },
	{ Count = 10, Bonus = 0.35, Title = "Barn Keeper (+35%)" },
	{ Count = 15, Bonus = 0.60, Title = "Exotic Rancher (+60%)" },
	{ Count = 20, Bonus = 0.90, Title = "Mythic Tamer (+90%)" },
	{ Count = 25, Bonus = 1.25, Title = "Master Zoologist (+125%)" },
	{ Count = 29, Bonus = 1.75, Title = "Grand Eggpedia Complete (+175%)" },
}
function FactoryData.GetCodexMult(discoveredCount)
	local c = tonumber(discoveredCount) or 0
	local bonus = 0
	for _, m in ipairs(FactoryData.CodexMilestones) do
		if c >= m.Count then bonus = m.Bonus end
	end
	return 1 + bonus
end

return FactoryData