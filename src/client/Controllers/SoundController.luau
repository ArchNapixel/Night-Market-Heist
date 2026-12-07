--!strict
-- Plays the sounds from Config/Sounds. Ids of 0 are silently skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local SoundController = {}

local folder = Instance.new("Folder")
folder.Name = "NightMarketSounds"
folder.Parent = SoundService

local cache: { [string]: Sound } = {}

local function get(key: string): Sound?
	local def = Sounds[key]
	if not def or def.id == 0 then
		return nil
	end
	local sound = cache[key]
	if not sound then
		local s = Instance.new("Sound")
		s.Name = key
		s.SoundId = "rbxassetid://" .. def.id
		s.Volume = def.volume
		s.Looped = def.looped
		s.Parent = folder
		cache[key] = s
		sound = s
	end
	return sound
end

-- One-shot. `speed` changes pitch (crate shake rises).
function SoundController.play(key: string, speed: number?)
	local sound = get(key)
	if not sound then
		return
	end
	if sound.Looped then
		sound.PlaybackSpeed = speed or 1
		sound:Play()
		return
	end
	local clone = sound:Clone()
	clone.PlaybackSpeed = speed or 1
	clone.Parent = folder
	clone.Ended:Once(function()
		clone:Destroy()
	end)
	clone:Play()
end

function SoundController.startLoop(key: string)
	local sound = get(key)
	if sound and not sound.IsPlaying then
		sound.Looped = true
		sound:Play()
	end
end

function SoundController.stopLoop(key: string)
	local sound = cache[key]
	if sound then
		sound:Stop()
	end
end

function SoundController.start()
	SoundController.startLoop("ambience")
end

return SoundController
