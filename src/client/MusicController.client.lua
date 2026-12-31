-- MusicController.client.lua
-- V10: Smooth zone-based non-copyright playful background music (APMOfficial)
--   * Lobby / Town Plaza & Boulevard (X <= -92): "Happy Feet" & "Little Toys"
--   * Farm Area (X > -92): "Charming View Ukulele" & "Simple Pleasures Ukulele"
--   * Includes smooth crossfade + playful Music ON/OFF pill button!

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local musicFolder = SoundService:WaitForChild("Music")

local LOBBY_THRESHOLD_X = -92
local TARGET_VOL = {
	Farm = 0.28,
	Lobby = 0.30,
}

local playlists = {
	Farm = {
		musicFolder:WaitForChild("FarmMusic_1"),
		musicFolder:WaitForChild("FarmMusic_2"),
	},
	Lobby = {
		musicFolder:WaitForChild("LobbyMusic_1"),
		musicFolder:WaitForChild("LobbyMusic_2"),
	},
}

-- Prepare all sounds (clean single-owner playback, soft start)
for _, list in pairs(playlists) do
	for _, s in ipairs(list) do
		s.Looped = false
		s.Volume = 0
		s.RollOffMode = Enum.RollOffMode.InverseTapered
	end
end

local muted = false
local currentZone = nil
local currentSound = nil
local trackIdx = { Farm = 1, Lobby = 1 }
local endedConn = nil

local function fadeTo(sound, targetVol, duration, stopAfter)
	if not sound then return end
	local tw = TweenService:Create(sound, TweenInfo.new(duration or 1.4, Enum.EasingStyle.Sine), {
		Volume = targetVol,
	})
	tw:Play()
	if stopAfter then
		task.delay((duration or 1.4) + 0.05, function()
			if sound ~= currentSound then
				pcall(function() sound:Stop() end)
			end
		end)
	end
end

local function playTrack(zoneName)
	local list = playlists[zoneName]
	if not list or #list == 0 then return end
	local idx = ((trackIdx[zoneName] - 1) % #list) + 1
	local nextSound = list[idx]

	if endedConn then
		endedConn:Disconnect()
		endedConn = nil
	end
	if currentSound and currentSound ~= nextSound then
		fadeTo(currentSound, 0, 1.3, true)
	end

	currentSound = nextSound
	currentZone = zoneName
	if not nextSound.IsPlaying then
		pcall(function() nextSound:Play() end)
	end
	fadeTo(nextSound, muted and 0 or (TARGET_VOL[zoneName] or 0.28), 1.3, false)

	endedConn = nextSound.Ended:Connect(function()
		if currentSound == nextSound then
			trackIdx[zoneName] = (idx % #list) + 1
			playTrack(zoneName)
		end
	end)
end

-- Sync mute state via Player attribute ("MusicMuted") controlled by Settings & HUD!
local function syncMuteFromAttr()
	local attr = player:GetAttribute("MusicMuted")
	local nextMuted = (attr == true)
	if nextMuted ~= muted then
		muted = nextMuted
		if currentSound then
			fadeTo(currentSound, muted and 0 or (TARGET_VOL[currentZone] or 0.28), 0.35, false)
		end
	end
end

player:GetAttributeChangedSignal("MusicMuted"):Connect(syncMuteFromAttr)
task.defer(syncMuteFromAttr)

-- Zone detector loop (smoothly switches between Lobby & Farm music!)
local function detectZone()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return "Lobby" end
	return (hrp.Position.X <= LOBBY_THRESHOLD_X) and "Lobby" or "Farm"
end

task.spawn(function()
	task.wait(0.8)
	playTrack(detectZone())
	while true do
		task.wait(1.0)
		local z = detectZone()
		if z ~= currentZone then
			playTrack(z)
		end
	end
end)
