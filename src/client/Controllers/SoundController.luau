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

local timeScale = 1 -- < 1 pitches everything down (tackle slow-mo)

-- One-shot. `speed` changes pitch (crate shake rises).
function SoundController.play(key: string, speed: number?)
	local sound = get(key)
	if not sound then
		return
	end
	if sound.Looped then
		sound.PlaybackSpeed = (speed or 1) * timeScale
		sound:Play()
		return
	end
	local clone = sound:Clone()
	clone.PlaybackSpeed = (speed or 1) * timeScale
	clone.Parent = folder
	clone.Ended:Once(function()
		clone:Destroy()
	end)
	clone:Play()
end

-- One-shot from a world position (so players can hear where the action is).
function SoundController.playAt(key: string, at: BasePart | Attachment | Vector3, speed: number?)
	local sound = get(key)
	if not sound then
		return
	end
	local holder: Instance
	if typeof(at) == "Vector3" then
		local att = Instance.new("Attachment")
		att.WorldPosition = at
		att.Parent = workspace.Terrain
		holder = att
	else
		holder = at
	end
	local clone = sound:Clone()
	clone.Looped = false
	clone.PlaybackSpeed = (speed or 1) * timeScale
	clone.Parent = holder
	clone.Ended:Once(function()
		clone:Destroy()
		if typeof(at) == "Vector3" then
			holder:Destroy()
		end
	end)
	clone:Play()
end

-- A looping sound attached to a part (alarm hum at an item). Returns it to stop/pitch later.
function SoundController.loopAt(key: string, at: Instance): Sound?
	local sound = get(key)
	if not sound then
		return nil
	end
	local clone = sound:Clone()
	clone.Looped = true
	clone.Parent = at
	clone:Play()
	return clone
end

function SoundController.setTimeScale(scale: number)
	local ratio = scale / timeScale
	timeScale = scale
	for _, s in folder:GetChildren() do
		if s:IsA("Sound") and s.IsPlaying then
			s.PlaybackSpeed *= ratio
		end
	end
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
	for key in Sounds do
		if string.sub(key, 1, 8) == "ambience" then
			SoundController.startLoop(key)
		end
	end
end

return SoundController
