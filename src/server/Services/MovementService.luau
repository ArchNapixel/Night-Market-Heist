--!strict
-- Movement for both sides (3.1): sprint with stamina, dash, vault, slide, climb.
-- The client asks through the "Move" remote; the server checks cooldowns, stamina
-- and (for vault/climb) a nearby tagged part, then grants the carry sanity check
-- an allowance so the burst isn't flagged. This is the only place that sets
-- WalkSpeed: base (or carry speed) + sprint + hot pursuit, slowed by nets,
-- zero while frozen. Inputs are player attributes set by other services.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chase = require(ReplicatedStorage.Shared.Config.Chase)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local Anims = require(ReplicatedStorage.Shared.Config.Animations)
local SecurityService = require(script.Parent.SecurityService)
local Remotes = require(script.Parent.Parent.Remotes)

local MovementService = {}

type MoveState = { sprinting: boolean, stamina: number, lastDrain: number, cooldowns: { [string]: number } }

local states: { [Player]: MoveState } = {}

local function stateOf(player: Player): MoveState
	local st = states[player]
	if not st then
		st = { sprinting = false, stamina = Chase.staminaMax, lastDrain = 0, cooldowns = {} }
		states[player] = st
	end
	return st :: MoveState
end

local function num(player: Player, name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Distance from a point to the nearest point of a part's box.
local function distanceTo(p: BasePart, position: Vector3): number
	local local_ = p.CFrame:PointToObjectSpace(position)
	local half = p.Size / 2
	local clamped = Vector3.new(
		math.clamp(local_.X, -half.X, half.X),
		math.clamp(local_.Y, -half.Y, half.Y),
		math.clamp(local_.Z, -half.Z, half.Z)
	)
	return (local_ - clamped).Magnitude
end

function MovementService.nearTagged(position: Vector3, tagName: string, range: number): BasePart?
	for _, inst in CollectionService:GetTagged(tagName) do
		if inst:IsA("BasePart") and distanceTo(inst, position) <= range then
			return inst
		end
	end
	return nil
end

local function carryDrain(player: Player): number
	local itemId = player:GetAttribute("CarryingItemId")
	if type(itemId) ~= "string" then
		return 1
	end
	return Chase.carryDrainMultiplier[Anims.carrySize[itemId] or "medium"] or 1
end

local function tick(dt: number)
	local t = now()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = SecurityService.rootOf(player)
		if not humanoid or not root or humanoid.Health <= 0 then
			continue
		end
		local st = stateOf(player)
		local carrying = player:GetAttribute("CarryingItemId") ~= nil
		local v = root.AssemblyLinearVelocity
		local moving = Vector3.new(v.X, 0, v.Z).Magnitude > 2
		local sprint = st.sprinting and moving and st.stamina > 0
		if sprint then
			st.stamina = math.max(0, st.stamina - Chase.staminaDrain * carryDrain(player) * dt)
			st.lastDrain = os.clock()
			if st.stamina <= 0 then
				st.sprinting = false
			end
		elseif os.clock() - st.lastDrain >= Chase.staminaRegenDelay then
			st.stamina = math.min(Chase.staminaMax, st.stamina + Chase.staminaRegen * dt)
		end

		local base = if carrying and num(player, "CarrySpeed") > 0
			then num(player, "CarrySpeed")
			else StealConfig.normalWalkSpeed
		local speed = base
			+ (if sprint then (if carrying then Chase.carrySprintBonus else Chase.sprintBonus) else 0)
			+ num(player, "PursuitBonus")
		if t < num(player, "SlowedUntil") then
			speed *= Chase.netSlowMultiplier
		end
		if t < num(player, "FrozenUntil") then
			speed = 0
		end
		if humanoid.WalkSpeed ~= speed then
			humanoid.WalkSpeed = speed
		end
		player:SetAttribute("MoveCap", speed)
		player:SetAttribute("Sprinting", sprint)
		local rounded = math.floor(st.stamina + 0.5)
		if player:GetAttribute("Stamina") ~= rounded then
			player:SetAttribute("Stamina", rounded)
		end
	end
end

local function ready(st: MoveState, action: string, cooldown: number): boolean
	local t = os.clock()
	if t < (st.cooldowns[action] or 0) then
		return false
	end
	st.cooldowns[action] = t + cooldown
	return true
end

local ACTIONS = { sprintOn = true, sprintOff = true, dash = true, vault = true, slide = true, climb = true }

local function move(player: Player, action: any): { ok: boolean }
	if type(action) ~= "string" or not ACTIONS[action] then
		return Remotes.bad(player, "Move", "bad action")
	end
	local st = stateOf(player)
	local root = SecurityService.rootOf(player)
	if not root or now() < num(player, "FrozenUntil") then
		return { ok = false }
	end
	if action == "sprintOn" then
		st.sprinting = st.stamina >= Chase.minStaminaToSprint
		return { ok = st.sprinting }
	elseif action == "sprintOff" then
		st.sprinting = false
		return { ok = true }
	end

	local ok = false
	if action == "dash" then
		ok = st.stamina >= Chase.dashStamina and ready(st, "dash", Chase.dashCooldown)
		if ok then
			st.stamina -= Chase.dashStamina
		end
	elseif action == "slide" then
		ok = st.stamina >= Chase.slideStamina and ready(st, "slide", Chase.slideCooldown)
		if ok then
			st.stamina -= Chase.slideStamina
		end
	elseif action == "vault" then
		ok = MovementService.nearTagged(root.Position, "Vaultable", Chase.vaultRange) ~= nil
			and ready(st, "vault", Chase.vaultCooldown)
	elseif action == "climb" then
		ok = MovementService.nearTagged(root.Position, "Climbable", Chase.climbRange) ~= nil
			and ready(st, "climb", Chase.climbCooldown)
	end
	if ok then
		st.lastDrain = os.clock()
		SecurityService.grant(player, Chase.allowance[action] or 0)
	end
	return { ok = ok }
end

function MovementService.init()
	Remotes.onInvoke("Move", 1, move)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			local st = stateOf(player)
			st.sprinting = false
			st.stamina = Chase.staminaMax
		end)
	end)
end

function MovementService.start()
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(Chase.tickSeconds)
			local t = os.clock()
			local ok, err = pcall(tick :: any, t - last)
			last = t
			if not ok then
				warn("[MovementService] tick failed: " .. tostring(err))
			end
		end
	end)
end

return MovementService
