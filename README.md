# 🥚 Egg Factory Tycoon

A playful, kid-friendly egg-farming tycoon & simulator for **Roblox** — raise a flock of weird and wonderful animals, automate the whole egg-to-truck pipeline, and ship everything to town while your factory empire grows.

> 🚜 Personal side project — built and playtested in Roblox Studio.

## ✨ Features

- **Four separate farm plots** — every player gets their own private farm in a shared neighborhood
- **8 animal habitats** — Chickens, Turtles, Eagles, Cows and more, up to Pythons, each with its own pen
- **Full logistics chain** — egg grader & carton packer, conveyor belts, a 5-bay lorry terminal, a double-track cargo **train**, cold-storage silo and an air-freight helipad
- **Value-added machines** — Mayo Vat, Pasteurizer, Bakery and Gourmet line for premium products
- **Husbandry** — Feed Mill + auto-feeder silo, Hatchery incubator with mutation chance, and 5 → ★ Star Merge evolution
- **Live world events** — Rainbow Egg Rain, Lucky Egg Balloon, Party Speed Fever, Golden Star Shower, rotating market surges, weather & day/night cycle, sneaky fox pests vs. guard dog
- **Progression** — XP levels, Rebirth "Egg Research Lab", Eggpedia codex, 7-day daily gift calendar, spin wheel, playtime chests, quests, wholesale contracts and promo codes
- **Economy** — coins, gems, Golden Eggs & Yolks, merchant & neighbor trading, F2P gem shop
- **Vehicles & staff** — driveable Farm ATV, plus walking NPC staff (Collector, Mechanic, Breeder)
- **Zone music** (Roblox-licensed APM tracks) & playful scenery — pinwheel windmill, bunting garlands, hot-air balloon, butterflies
- **Simulator-style UI** — animated main menu with 3D camera showcase + mobile-friendly in-game HUD

## 🎮 Play it

1. Download `EggsFactory.rbxl` from this repo
2. Open it in [Roblox Studio](https://www.roblox.com/create)
3. Press **Play** (F5)

## 📁 Repo layout

```
EggsFactory.rbxl       # the whole game — open this in Roblox Studio
default.project.json   # Rojo project for live-syncing src/ into an open place
src/
├── server/            # ServerScriptService — Bootstrap + 22 game services
├── client/            # StarterPlayerScripts — UI, music, scenery animation
└── shared/            # ReplicatedStorage — data modules & UI kit
```

All **44 first-party Luau scripts** are mirrored here (verified 1:1 against the place file).
The driveable ATV uses the third-party **A-Chassis** free model from the Roblox Toolbox — it ships inside the `.rbxl` only, not in `src/`.

## 🛠️ Editing with Rojo (optional)

```bash
rojo serve default.project.json
```

Connect the Rojo plugin in Roblox Studio and edit the scripts in your own editor. Naming convention: `*.server.lua` → `Script`, `*.client.lua` → `LocalScript`, `*.lua` → `ModuleScript`.

## 🔐 Notes

- **Server-authoritative**: purchases, payouts and DataStore writes all happen on the server, with per-remote rate limiting, NaN validation and DataStore wipe protection (retry + read-only fallback).
- Robux Game Pass / Developer Product IDs in `src/shared/Modules/ProductData.lua` are `0` placeholders — add your own from the Creator Dashboard.
- Music is streamed via Roblox's licensed APM catalog (asset IDs in `MusicController`).
- This is a personal side project. No open-source license is granted — all rights reserved.
- Not affiliated with or endorsed by Roblox Corporation.
