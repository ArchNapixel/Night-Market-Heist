--!strict
-- Plays the Config/Animations set on characters, driven by replicated state:
-- grab attributes, carry attributes, Moment events, stall locks and shoves.
-- id ~= 0: the published asset plays on your own character (Roblox replicates it).
-- id == 0: the procedural keyframes play on every character, on every client.
-- Also owns the carry visuals: item pose and wobble, sweat drops, loot trail.
-- Cosmetic only: the server never waits for any of this.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Anims = require(ReplicatedStorage.Shared.Config.Animations)
local Theme = require(script.Parent.Parent.Ui.Theme)

local AnimationController = {}

local localPlayer = Players.LocalPlayer
local rng = Random.new()

local JOINTS: { [string]: string } = {
	Root = "LowerTorso",
	Waist = "UpperTorso",
	Neck = "Head",
	LeftShoulder = "LeftUpperArm",
	RightShoulder = "RightUpperArm",
	LeftElbow = "LeftLowerArm",
	RightElbow = "RightLowerArm",
	LeftHip = "LeftUpperLeg",
	RightHip = "RightUpperLeg",
	LeftKnee = "LeftLowerLeg",
	RightKnee = "RightLowerLeg",
}

type Track = { name: string, start: number, speed: number, stopAt: number? }

type Rig = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	motors: { [string]: Motor6D },
	base: Track?, -- looping pose (grab loop, carry pose)
	oneShot: Track?, -- plays over base, then ends
	additive: Track?, -- added on top (carry run)
	assetTracks: { [string]: AnimationTrack },
	-- carry visuals
	trail: Trail?,
	sweat: BillboardGui?,
}

local rigs: { [Player]: Rig } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function length(name: string): number
	local keys = Anims.animations[name].keys
	return keys[#keys].t
end

local function rigFor(player: Player): Rig?
	local rig = rigs[player]
	local character = player.Character
	if rig and rig.character == character then
		return rig
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local motors: { [string]: Motor6D } = {}
	for joint, partName in JOINTS do
		local p = character:FindFirstChild(partName)
		local motor = p and p:FindFirstChild(joint)
		if motor and motor:IsA("Motor6D") then
			motors[joint] = motor
		end
	end
	local created: Rig = {
		player = player,
		character = character,
		humanoid = humanoid,
		motors = motors,
		base = nil,
		oneShot = nil,
		additive = nil,
		assetTracks = {},
		trail = nil,
		sweat = nil,
	}
	rigs[player] = created
	return created
end

-- Asset animations: only on my own character (they replicate to everyone).
local function assetTrack(rig: Rig, name: string): AnimationTrack?
	local def = Anims.animations[name]
	if def.id == 0 or rig.player ~= localPlayer then
		return nil
	end
	local track = rig.assetTracks[name]
	if not track then
		local animator = rig.humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			return nil
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. def.id
		local loaded = animator:LoadAnimation(animation)
		loaded.Looped = def.loop
		loaded.Priority = if def.additive then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Action
		rig.assetTracks[name] = loaded
		return loaded
	end
	return track
end

local function startTrack(rig: Rig, name: string, speed: number?, seconds: number?): Track
	local s = speed or 1
	local asset = assetTrack(rig, name)
	if asset then
		asset:Play(0.1, 1, s)
		if seconds then
			task.delay(seconds, function()
				asset:Stop(0.2)
			end)
		end
	end
	return { name = name, start = os.clock(), speed = s, stopAt = if seconds then os.clock() + seconds else nil }
end

local function stopTrack(rig: Rig, track: Track?)
	if track then
		local asset = rig.assetTracks[track.name]
		if asset then
			asset:Stop(0.15)
		end
	end
end

-- Public API ----------------------------------------------------------------

-- One-shot over whatever is playing. `seconds` lets a looping def (dizzy) end.
function AnimationController.play(player: Player, name: string, speed: number?, seconds: number?)
	local rig = rigFor(player)
	if rig then
		stopTrack(rig, rig.oneShot)
		rig.oneShot = startTrack(rig, name, speed, seconds)
	end
end

function AnimationController.setBase(player: Player, name: string?, speed: number?)
	local rig = rigFor(player)
	if not rig or (rig.base and name and rig.base.name == name) then
		return
	end
	stopTrack(rig, rig.base)
	rig.base = if name then startTrack(rig, name, speed) else nil
end

local function setAdditive(rig: Rig, name: string?)
	if (rig.additive and rig.additive.name) == name then
		return
	end
	stopTrack(rig, rig.additive)
	rig.additive = if name then startTrack(rig, name) else nil
end

-- Keyframe evaluation ---------------------------------------------------------

type Sample = { [string]: { number } }

local function sample(name: string, elapsed: number): Sample
	local def = Anims.animations[name]
	local keys = def.keys
	local total = keys[#keys].t
	local t = if def.loop and total > 0 then elapsed % total else math.min(elapsed, total)
	local a, b = keys[1], keys[#keys]
	for i = 1, #keys - 1 do
		if t >= keys[i].t and t <= keys[i + 1].t then
			a, b = keys[i], keys[i + 1]
			break
		end
	end
	local span = b.t - a.t
	local alpha = if span > 0 then (t - a.t) / span else 1
	alpha = alpha * alpha * (3 - 2 * alpha) -- smoothstep
	local out: Sample = {}
	local function blend(joint: string)
		if out[joint] then
			return
		end
		local va = a.pose[joint] or { 0, 0, 0 }
		local vb = b.pose[joint] or { 0, 0, 0 }
		out[joint] = {
			va[1] + (vb[1] - va[1]) * alpha,
			va[2] + (vb[2] - va[2]) * alpha,
			va[3] + (vb[3] - va[3]) * alpha,
		}
	end
	for joint in a.pose do
		blend(joint)
	end
	for joint in b.pose do
		blend(joint)
	end
	return out
end

local function jointCFrame(v: { number }): CFrame
	return CFrame.Angles(math.rad(v[1]), math.rad(v[2]), math.rad(v[3]))
end

local function apply(rig: Rig, pose: Sample, additive: boolean)
	local rootOffset = pose.RootOffset
	for joint, motor in rig.motors do
		local v = pose[joint]
		if not v and not (joint == "Root" and rootOffset) then
			continue
		end
		local cf = if v then jointCFrame(v) else CFrame.identity
		if joint == "Root" and rootOffset then
			cf = CFrame.new(rootOffset[1], rootOffset[2], rootOffset[3]) * cf
		end
		motor.Transform = if additive then motor.Transform * cf else cf
	end
end

local function procedural(rig: Rig, track: Track?, additive: boolean)
	if track and Anims.animations[track.name].id == 0 then
		apply(rig, sample(track.name, (os.clock() - track.start) * track.speed), additive)
	end
end

local function stepRig(rig: Rig)
	local shot = rig.oneShot
	if shot then
		local ended = if shot.stopAt
			then os.clock() >= shot.stopAt
			else not Anims.animations[shot.name].loop and (os.clock() - shot.start) * shot.speed >= length(
				shot.name
			)
		if ended then
			rig.oneShot = nil
			shot = nil
		end
	end
	if shot then
		procedural(rig, shot, false)
	else
		procedural(rig, rig.base, false)
	end
	procedural(rig, rig.additive, true)
end

-- NPC thieves (no Animate script): walk cycle, grab loop, arms up while carrying
type NpcRig = { model: Model, humanoid: Humanoid, motors: { [string]: Motor6D } }
local npcRigs: { [Model]: NpcRig } = {}

local function stepNpcs()
	for _, model in CollectionService:GetTagged("NpcThief") do
		if not model:IsA("Model") or not model.Parent then
			continue
		end
		local rig = npcRigs[model]
		if not rig then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if not humanoid then
				continue
			end
			local motors: { [string]: Motor6D } = {}
			for joint, partName in JOINTS do
				local p = model:FindFirstChild(partName)
				local motor = p and p:FindFirstChild(joint)
				if motor and motor:IsA("Motor6D") then
					motors[joint] = motor
				end
			end
			rig = { model = model, humanoid = humanoid, motors = motors }
			npcRigs[model] = rig
		end
		local r = rig :: NpcRig
		local pseudo = { motors = r.motors } :: any
		local t = os.clock()
		if model:GetAttribute("Grabbing") ~= nil then
			apply(pseudo, sample("grabWork", t), false)
		elseif model.PrimaryPart and model.PrimaryPart.AssemblyLinearVelocity.Magnitude > 1 then
			apply(pseudo, sample("npcWalk", t), false)
		end
		if model:GetAttribute("CarryingItemId") ~= nil then
			apply(pseudo, sample("carryLarge", t), false)
		end
	end
	for model in npcRigs do
		if not model.Parent then
			npcRigs[model] = nil
		end
	end
end

-- Grab state ------------------------------------------------------------------

local grabbing: { [Player]: boolean } = {}

local function grabFresh(player: Player): boolean
	local started = player:GetAttribute("GrabStartedAt")
	local seconds = player:GetAttribute("GrabSeconds")
	return type(started) == "number" and type(seconds) == "number" and now() - started <= seconds + 1
end

local function onGrabChanged(player: Player)
	local rarity = player:GetAttribute("GrabRarity")
	if type(rarity) == "string" and grabFresh(player) then
		grabbing[player] = true
		local loop = Anims.grabLoop[rarity] or Anims.grabLoop.Common
		AnimationController.play(player, "grabStart")
		AnimationController.setBase(player, loop.name, loop.speed)
		return
	end
	if not grabbing[player] then
		return
	end
	grabbing[player] = nil
	AnimationController.setBase(player, nil)
	task.delay(Anims.grabResultWindow, function()
		if player:GetAttribute("CarryingItemId") ~= nil then
			AnimationController.play(player, "grabSuccess")
		else
			AnimationController.play(player, "grabInterrupted")
		end
	end)
end

-- Carry state and visuals ----------------------------------------------------

local CARRY_POSE = { small = "carrySmall", medium = "carryMedium", large = "carryLarge" }

local function carrySize(itemId: string): string
	return Anims.carrySize[itemId] or "medium"
end

local function dropCarryVisuals(rig: Rig)
	if rig.trail then
		rig.trail:Destroy()
		rig.trail = nil
	end
	if rig.sweat then
		rig.sweat:Destroy()
		rig.sweat = nil
	end
end

local function onCarryChanged(player: Player)
	local rig = rigFor(player)
	if not rig then
		return
	end
	local itemId = player:GetAttribute("CarryingItemId")
	if type(itemId) ~= "string" then
		AnimationController.setBase(player, nil)
		setAdditive(rig, nil)
		dropCarryVisuals(rig)
		return
	end
	AnimationController.setBase(player, CARRY_POSE[carrySize(itemId)])
	-- Loot trail in the rarity colour, so chasers can follow the path
	dropCarryVisuals(rig)
	local root = rig.character:FindFirstChild("HumanoidRootPart")
	local def = Items.byId[itemId]
	if root and def then
		local a0 = Instance.new("Attachment")
		a0.Name = "LootTrailTop"
		a0.Position = Vector3.new(0, Anims.trailWidth / 2, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Name = "LootTrailBottom"
		a1.Position = Vector3.new(0, -Anims.trailWidth / 2, 0)
		a1.Parent = root
		local trail = Instance.new("Trail")
		trail.Name = "LootTrail"
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(Theme.rarity(def.rarity))
		trail.LightEmission = 1
		trail.Transparency = NumberSequence.new(0.3, 1)
		trail.Lifetime = Anims.trailLifetime
		trail.Parent = root
		trail.Destroying:Once(function()
			a0:Destroy()
			a1:Destroy()
		end)
		rig.trail = trail
	end
end

-- Item pose by size + wobble per step; sweat drops near the deadline.
local function updateCarry(rig: Rig)
	local itemId = rig.player:GetAttribute("CarryingItemId")
	if type(itemId) ~= "string" then
		return
	end
	local moving = rig.humanoid.MoveDirection.Magnitude > 0.1
	setAdditive(rig, if moving then "carryRun" else nil)

	local carried = rig.character:FindFirstChild("CarriedItem")
	local weld = carried and carried:FindFirstChild("CarryWeld", true)
	if weld and weld:IsA("Weld") then
		local o = Anims.carryOffset[carrySize(itemId)]
		local t = os.clock() * Anims.wobbleSpeed
		local amount = if moving then 1 else 0.3
		weld.C0 = CFrame.new(o[1], o[2] + math.abs(math.sin(t)) * Anims.wobbleBounce * amount, o[3])
			* CFrame.Angles(
				math.rad(math.sin(t) * Anims.wobbleDegrees * amount),
				0,
				math.rad(math.sin(t * 0.5) * Anims.wobbleDegrees * amount)
			)
	end

	local deadline = rig.player:GetAttribute("CarryDeadline")
	local panic = type(deadline) == "number" and deadline - now() <= Anims.sweatSeconds
	if panic and not rig.sweat then
		local head = rig.character:FindFirstChild("Head")
		if head then
			local gui = Instance.new("BillboardGui")
			gui.Name = "PanicMarks"
			gui.Size = UDim2.fromScale(3, 1.5)
			gui.StudsOffset = Vector3.new(1.5, 1.5, 0)
			gui.LightInfluence = 0
			gui.Adornee = head
			gui.Parent = head
			Theme.label({
				Text = "💦❗",
				TextScaled = true,
				Size = UDim2.fromScale(1, 1),
				Parent = gui,
			})
			rig.sweat = gui
		end
	end
	if rig.trail then
		local smoked = rig.player:GetAttribute("SmokedUntil")
		rig.trail.Enabled = not (type(smoked) == "number" and now() < smoked)
	end
	if rig.sweat then
		rig.sweat.StudsOffset = Vector3.new(1.5, 1.5 + math.abs(math.sin(os.clock() * 6)) * 0.4, 0)
	end
end

-- Moments, locks, shoves ------------------------------------------------------

local function onMoment(payload: Types.MomentPayload)
	local thief = Players:GetPlayerByUserId(payload.userId)
	local other = if payload.otherUserId then Players:GetPlayerByUserId(payload.otherUserId) else nil
	if payload.kind == "deliver" and thief then
		AnimationController.play(thief, "deliverSlam")
		task.delay(Anims.slamSeconds, function()
			AnimationController.play(thief, Anims.celebrations[rng:NextInteger(1, #Anims.celebrations)])
		end)
	elseif payload.kind == "tackle" then -- Golden Crate: knocked off the crate
		if thief then
			AnimationController.play(thief, "tackle")
		end
		if other then
			AnimationController.play(other, "grabInterrupted")
		end
	elseif payload.kind == "catch" then
		if other then
			AnimationController.play(other, "tackle")
		end
		if thief then
			AnimationController.play(thief, "caughtSpin")
		end
	end
end

-- After the poof, the caught thief reappears dizzy.
function AnimationController.dizzy(player: Player)
	AnimationController.play(player, "dizzy", 1, Anims.dizzySeconds)
end

local function watchPlayer(player: Player)
	for _, attr in { "GrabRarity", "GrabStartedAt" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			onGrabChanged(player)
		end)
	end
	player:GetAttributeChangedSignal("CarryingItemId"):Connect(function()
		onCarryChanged(player)
	end)
	player:GetAttributeChangedSignal("ShovedAt"):Connect(function()
		AnimationController.play(player, "shoved")
	end)
	player.CharacterAdded:Connect(function()
		grabbing[player] = nil
	end)
end

local function watchStall(stall: Instance)
	stall:GetAttributeChangedSignal("Locked"):Connect(function()
		local ownerId = stall:GetAttribute("OwnerUserId")
		local owner = if type(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
		if owner and stall:GetAttribute("Locked") == true then
			AnimationController.play(owner, "lockSlap")
		end
	end)
end

function AnimationController.start()
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		rigs[player] = nil
		grabbing[player] = nil
	end)
	for _, stall in CollectionService:GetTagged("Stall") do
		watchStall(stall)
	end
	CollectionService:GetInstanceAddedSignal("Stall"):Connect(watchStall)
	Net.re("Moment").OnClientEvent:Connect(onMoment)

	-- After the Animator has written this frame's walk/run, layer our poses on top.
	RunService.Stepped:Connect(function()
		for _, player in Players:GetPlayers() do
			local rig = rigFor(player)
			if rig and rig.humanoid.Health > 0 then
				updateCarry(rig)
				stepRig(rig)
			end
		end
		stepNpcs()
	end)
end

return AnimationController
