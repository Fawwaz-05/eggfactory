-- AnimalData.lua
-- V8 MASTER: 25 animal levels across 8 types + TierColors, Emojis, Habitat roof clearances,
-- Rare Mutations (Shiny, Golden, Crystal, Giant), and Star Evolution (★1..★3).

local AnimalData = {}

AnimalData.Types = {
	Chicken   = { DisplayName="Chicken",   Emoji="🐔", Color=Color3.fromRGB(245, 195, 40),  SizeScale=1.0, Zone="Coop",       EggStyle="ClassicOval",     Weight=1,  Habitat="Barn",      WallHeight=8,  OpenTop=false },
	Duck      = { DisplayName="Duck",      Emoji="🦆", Color=Color3.fromRGB(52, 152, 219),  SizeScale=1.5, Zone="DuckPond",   EggStyle="GreenOval",       Weight=2,  Habitat="Pond",      WallHeight=9,  OpenTop=false },
	Crocodile = { DisplayName="Crocodile", Emoji="🐊", Color=Color3.fromRGB(39, 174, 96),   SizeScale=2.5, Zone="CrocPit",    EggStyle="LeatheryLong",    Weight=3,  Habitat="Swamp",     WallHeight=13, OpenTop=true  },
	Dinosaur  = { DisplayName="Dinosaur",  Emoji="🦖", Color=Color3.fromRGB(231, 76, 60),   SizeScale=4.0, Zone="DinoPen",    EggStyle="PatternedSpiked", Weight=5,  Habitat="Paddock",   WallHeight=27, OpenTop=true  },
	Dragon    = { DisplayName="Dragon",    Emoji="🐉", Color=Color3.fromRGB(243, 156, 18),  SizeScale=6.0, Zone="DragonLair", EggStyle="GlowingScaled",   Weight=8,  Habitat="Cavern",    WallHeight=29, OpenTop=true  },
	Turtle    = { DisplayName="Turtle",    Emoji="🐢", Color=Color3.fromRGB(26, 188, 156),  SizeScale=3.0, Zone="TurtleCove", EggStyle="ShelledRound",    Weight=10, Habitat="Lagoon",    WallHeight=14, OpenTop=true  },
	Eagle     = { DisplayName="Eagle",     Emoji="🦅", Color=Color3.fromRGB(211, 138, 44),  SizeScale=3.5, Zone="EagleNest",  EggStyle="SpeckledLarge",   Weight=12, Habitat="Aviary",    WallHeight=26, OpenTop=false },
	Python    = { DisplayName="Python",    Emoji="🐍", Color=Color3.fromRGB(124, 179, 66),  SizeScale=4.5, Zone="PythonPit",  EggStyle="CoiledSoft",      Weight=15, Habitat="Terrarium", WallHeight=19, OpenTop=false },
}

-- V8: Level 1 Chicken has a real livestock price ($25) so players can't spam 20 free clones;
-- starter profile & every rebirth grant 2 Chickens + starter cash automatically.
AnimalData.Levels = {
	{Level=1,Type="Chicken",Name="Chicken",LaySpeed=5.0,EggName="Small Egg",EggValue=10,Cost=25,EggColor=Color3.fromRGB(255,255,255)},
	{Level=2,Type="Chicken",Name="Brown Hen",LaySpeed=4.5,EggName="Speckled Egg",EggValue=40,Cost=500,EggColor=Color3.fromRGB(196,148,100)},
	{Level=3,Type="Chicken",Name="White Leghorn",LaySpeed=4.0,EggName="Smooth Egg",EggValue=150,Cost=2500,EggColor=Color3.fromRGB(245,240,220)},
	{Level=4,Type="Chicken",Name="Golden Hen",LaySpeed=3.5,EggName="Golden Egg",EggValue=600,Cost=10000,EggColor=Color3.fromRGB(255,215,0)},
	{Level=5,Type="Chicken",Name="Crystal Hen",LaySpeed=3.0,EggName="Crystal Egg",EggValue=2500,Cost=50000,EggColor=Color3.fromRGB(150,220,255)},
	{Level=6,Type="Chicken",Name="Rainbow Hen",LaySpeed=2.5,EggName="Rainbow Egg",EggValue=10000,Cost=250000,EggColor=Color3.fromRGB(255,100,200)},
	{Level=7,Type="Chicken",Name="Cosmic Hen",LaySpeed=2.0,EggName="Cosmic Egg",EggValue=45000,Cost=1000000,EggColor=Color3.fromRGB(70,40,160)},
	{Level=8,Type="Chicken",Name="Mythic Phoenix Hen",LaySpeed=1.5,EggName="Phoenix Egg",EggValue=200000,Cost=5000000,EggColor=Color3.fromRGB(255,80,20)},
	{Level=9,Type="Chicken",Name="Celestial Hen",LaySpeed=1.0,EggName="Celestial Egg",EggValue=900000,Cost=25000000,EggColor=Color3.fromRGB(230,230,255)},
	{Level=10,Type="Duck",Name="Duck",LaySpeed=4.0,EggName="Duck Egg",EggValue=4000000,Cost=100000000,EggColor=Color3.fromRGB(180,230,190)},
	{Level=11,Type="Duck",Name="Golden Duck",LaySpeed=3.5,EggName="Golden Duck Egg",EggValue=18000000,Cost=400000000,EggColor=Color3.fromRGB(255,200,60)},
	{Level=12,Type="Duck",Name="Royal Duck",LaySpeed=3.0,EggName="Royal Egg",EggValue=80000000,Cost=1500000000,EggColor=Color3.fromRGB(120,80,220)},
	{Level=13,Type="Crocodile",Name="Crocodile",LaySpeed=2.4,EggName="Croc Egg",EggValue=350000000,Cost=6000000000,EggColor=Color3.fromRGB(110,140,80)},
	{Level=14,Type="Crocodile",Name="Ancient Croc",LaySpeed=2.0,EggName="Ancient Croc Egg",EggValue=1500000000,Cost=25000000000,EggColor=Color3.fromRGB(80,100,60)},
	{Level=15,Type="Dinosaur",Name="Dinosaur (Raptor)",LaySpeed=2.0,EggName="Raptor Egg",EggValue=7000000000,Cost=100000000000,EggColor=Color3.fromRGB(200,170,120)},
	{Level=16,Type="Dinosaur",Name="Stegosaurus",LaySpeed=1.6,EggName="Stego Egg",EggValue=30000000000,Cost=400000000000,EggColor=Color3.fromRGB(140,200,120)},
	{Level=17,Type="Dinosaur",Name="Triceratops",LaySpeed=1.6,EggName="Trike Egg",EggValue=130000000000,Cost=1500000000000,EggColor=Color3.fromRGB(220,180,100)},
	{Level=18,Type="Dinosaur",Name="T-Rex",LaySpeed=1.2,EggName="T-Rex Egg",EggValue=600000000000,Cost=6000000000000,EggColor=Color3.fromRGB(180,60,40)},
	{Level=19,Type="Dragon",Name="Dragon",LaySpeed=1.2,EggName="Dragon Egg",EggValue=2500000000000,Cost=25000000000000,EggColor=Color3.fromRGB(200,40,60)},
	{Level=20,Type="Dragon",Name="Elder Dragon",LaySpeed=0.5,EggName="Elder Dragon Egg",EggValue=10000000000000,Cost=100000000000000,EggColor=Color3.fromRGB(120,0,40)},
	{Level=21,Type="Turtle",Name="Sea Turtle",LaySpeed=2.0,EggName="Turtle Egg",EggValue=40000000000000,Cost=600000000000000,EggColor=Color3.fromRGB(120,200,180)},
	{Level=22,Type="Turtle",Name="Ancient Turtle",LaySpeed=1.5,EggName="Ancient Turtle Egg",EggValue=150000000000000,Cost=2500000000000000,EggColor=Color3.fromRGB(80,160,140)},
	{Level=23,Type="Eagle",Name="Golden Eagle",LaySpeed=1.5,EggName="Golden Eagle Egg",EggValue=600000000000000,Cost=10000000000000000,EggColor=Color3.fromRGB(255,210,90)},
	{Level=24,Type="Eagle",Name="Storm Eagle",LaySpeed=1.2,EggName="Storm Eagle Egg",EggValue=2500000000000000,Cost=40000000000000000,EggColor=Color3.fromRGB(150,200,255)},
	{Level=25,Type="Python",Name="Titan Python",LaySpeed=1.0,EggName="Titan Python Egg",EggValue=10000000000000000,Cost=180000000000000000,EggColor=Color3.fromRGB(180,220,120)},
}

-- Idea #7: Hatchery Mutations
AnimalData.Mutations = {
	{ Id = "Shiny",   Name = "Shiny",   Emoji = "✨", Mult = 2,  Weight = 62, Color = Color3.fromRGB(95, 235, 255), Scale = 1.05 },
	{ Id = "Golden",  Name = "Golden",  Emoji = "🌟", Mult = 5,  Weight = 26, Color = Color3.fromRGB(255, 210, 55), Scale = 1.10 },
	{ Id = "Crystal", Name = "Crystal", Emoji = "💎", Mult = 12, Weight = 9,  Color = Color3.fromRGB(170, 230, 255), Scale = 1.15 },
	{ Id = "Giant",   Name = "Giant",   Emoji = "👑", Mult = 25, Weight = 3,  Color = Color3.fromRGB(255, 105, 220), Scale = 1.32 },
}
AnimalData.MutationById = {}
for _, m in ipairs(AnimalData.Mutations) do AnimalData.MutationById[m.Id] = m end

-- Idea #8: Animal Evolution / Merge Bench (5 identical -> 1 next-star animal, freeing 4 slots + +20% output)
AnimalData.MaxStar = 3
AnimalData.MergeCount = 5
AnimalData.StarOutputMult = {
	[0] = 1,
	[1] = 6,   -- 5 merged -> 6x egg output (20% bonus, uses 1 slot instead of 5!)
	[2] = 36,  -- 25 base animals -> 36x egg output
	[3] = 220, -- 125 base animals -> 220x egg output
}

AnimalData.ByLevel = {}
for _, e in ipairs(AnimalData.Levels) do AnimalData.ByLevel[e.Level] = e end

function AnimalData.Get(l) return AnimalData.ByLevel[l] end

function AnimalData.GetByType(t)
	local out = {}
	for _, e in ipairs(AnimalData.Levels) do
		if e.Type == t then table.insert(out, e) end
	end
	return out
end

function AnimalData.GetEggValue(l, m)
	local d = AnimalData.ByLevel[l]
	if not d then return 0 end
	return d.EggValue * (m or 1)
end

function AnimalData.GetEggWeight(l)
	local d = AnimalData.ByLevel[l]
	if not d then return 1 end
	local t = AnimalData.Types[d.Type]
	return (t and t.Weight) or 1
end

function AnimalData.GetHighestOwnedLevel(owned, starred)
	local h = 0
	for lvl, c in pairs(owned or {}) do
		local n = tonumber(lvl)
		if n and c > 0 and n > h then h = n end
	end
	for lvl, stars in pairs(starred or {}) do
		local n = tonumber(lvl)
		if n and type(stars) == "table" then
			for _, sc in pairs(stars) do
				if (tonumber(sc) or 0) > 0 and n > h then h = n end
			end
		end
	end
	return h
end

return AnimalData
