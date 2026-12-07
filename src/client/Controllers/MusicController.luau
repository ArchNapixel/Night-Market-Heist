--!strict
-- Dynamic music in layers (Phase 5): one track split into stems that fade in and
-- out with what is happening to you, plus each market event's own track.
--   calm      always: musicBase (an event's track replaces it while the event runs)
--   tension   someone is inside your stall, or you are grabbing: + percussion
--   chase     you are carrying loot or chasing a thief: + percussion, drums, brass
--   final 10  the last seconds of your carry: + ticking clock, heartbeat
-- Ids of 0 stay silent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Anims = require(ReplicatedStorage.Shared.Config.Animations)
local State = require(script.Parent.Parent.State)

local MusicController = {}

local FADE = 1.2
local STEMS = { "stemPercussion", "stemDrums", "stemBrass", "stemTicking", "stemHeartbeat" }

local player = Players.LocalPlayer
local folder = Instance.new("Folder")
folder.Name = "Music"
folder.Parent = SoundService

local tracks: { [string]: Sound } = {}
local levels: { [string]: number } = {}

local function track(key: string): Sound?
	local def = Sounds[key]
	if not def or def.id == 0 then
		return nil
	end
	local sound = tracks[key]
	if not sound then
		local s = Instance.new("Sound")
		s.Name = key
		s.SoundId = "rbxassetid://" .. def.id
		s.Looped = true
		s.Volume = 0
		s.Parent = folder
		tracks[key] = s
		sound = s
	end
	return sound
end

-- Fade one track to its config volume times `level` (0 stops it after the fade).
function MusicController.fade(key: string, level: number)
	if levels[key] == level then
		return
	end
	levels[key] = level
	local sound = track(key)
	if not sound then
		return
	end
	if level > 0 and not sound.IsPlaying then
		-- stems start in step with the base so they stay in time
		local base = tracks.musicBase
		sound.TimePosition = if base and base.IsPlaying then base.TimePosition % math.max(sound.TimeLength, 1) else 0
		sound:Play()
	end
	local tween = TweenService:Create(sound, TweenInfo.new(FADE), { Volume = Sounds[key].volume * level })
	if level <= 0 then
		tween.Completed:Once(function()
			if levels[key] == 0 then
				sound:Stop()
			end
		end)
	end
	tween:Play()
end

local function eventKey(id: string): string
	return "music" .. string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
end

local function isInside(box: BasePart, position: Vector3): boolean
	local p = box.CFrame:PointToObjectSpace(position)
	local half = box.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

local function intruderInMyStall(): boolean
	local stall = State.myStall()
	local zone = stall and stall:FindFirstChild("Zone", true)
	if not zone or not zone:IsA("BasePart") then
		return false
	end
	for _, other in Players:GetPlayers() do
		local root = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and isInside(zone, root.Position) then
			return true
		end
	end
	return false
end

local currentEvent: string? = nil

local function update()
	local event = workspace:GetAttribute("Event")
	local eventId = if type(event) == "string" then event else nil
	if eventId ~= currentEvent then
		if currentEvent then
			MusicController.fade(eventKey(currentEvent), 0)
		end
		currentEvent = eventId
		if eventId then
			MusicController.fade(eventKey(eventId), 1)
		end
	end
	MusicController.fade("musicBase", if eventId then 0 else 1)

	local carrying = player:GetAttribute("CarryingItemId") ~= nil
	local chasing = player:GetAttribute("PursuingUserId") ~= nil
	local grabbing = player:GetAttribute("GrabRarity") ~= nil
	local deadline = player:GetAttribute("CarryDeadline")
	local final = carrying
		and type(deadline) == "number"
		and deadline - workspace:GetServerTimeNow() <= Anims.sweatSeconds
	local chase = carrying or chasing
	local tension = chase or grabbing or intruderInMyStall()
	local wanted: { [string]: number } = {
		stemPercussion = if tension then 1 else 0,
		stemDrums = if chase then 1 else 0,
		stemBrass = if chase then 1 else 0,
		stemTicking = if final then 1 else 0,
		stemHeartbeat = if final then 1 else 0,
	}
	for _, key in STEMS do
		MusicController.fade(key, wanted[key])
	end
end

function MusicController.start()
	task.spawn(function()
		while true do
			update()
			task.wait(0.25)
		end
	end)
end

return MusicController
