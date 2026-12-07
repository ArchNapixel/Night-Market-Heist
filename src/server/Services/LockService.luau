--!strict
-- Stall locks: solid neon barrier, steal prompts refused, non-owners ejected.
-- State lives in stall attributes (Locked, LockEndsAt, LockCooldownEndsAt) using
-- workspace:GetServerTimeNow() so every client can show the countdowns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local DataService = require(script.Parent.DataService)
local StallService = require(script.Parent.StallService)
local SecurityService = require(script.Parent.SecurityService)
local NotifyService = require(script.Parent.NotifyService)
local Analytics = require(script.Parent.AnalyticsService)
local Remotes = require(script.Parent.Parent.Remotes)

local LockService = {}

local tokens: { [number]: number } = {}

-- The barrier is the invisible collider; clients draw the shutters (StallFxController).
local function setBarrier(stall: StallService.Stall, locked: boolean)
	stall.parts.barrier.CanCollide = locked
end

function LockService.isLocked(stall: StallService.Stall): boolean
	return stall.parts.model:GetAttribute("Locked") == true
end

local function unlock(stall: StallService.Stall)
	stall.parts.model:SetAttribute("Locked", false)
	setBarrier(stall, false)
	StallService.updateWorldUi(stall.index)
end

function LockService.activate(player: Player): Types.Result
	local stall = StallService.ofPlayer(player)
	local data = DataService.get(player)
	if not stall or not data then
		return { ok = false, error = "Still loading, try again" }
	end
	local model = stall.parts.model
	local now = workspace:GetServerTimeNow()
	if LockService.isLocked(stall) then
		return { ok = false, error = "Your stall is already locked" }
	end
	local cooldownEnd = model:GetAttribute("LockCooldownEndsAt")
	if type(cooldownEnd) == "number" and now < cooldownEnd then
		return { ok = false, error = "Lock ready in " .. Format.timer(cooldownEnd - now) }
	end
	local level = Upgrades.byId.lock.levels[data.upgrades.lock]
	local duration = level.duration or 20
	local cooldown = level.cooldown or 90

	model:SetAttribute("Locked", true)
	model:SetAttribute("LockEndsAt", now + duration)
	model:SetAttribute("LockCooldownEndsAt", now + duration + cooldown)
	setBarrier(stall, true)
	SecurityService.ejectIntruders(stall)
	StallService.updateWorldUi(stall.index)
	Analytics.custom(player, "LockActivated", data.upgrades.lock)

	local token = (tokens[stall.index] or 0) + 1
	tokens[stall.index] = token
	task.delay(duration, function()
		if tokens[stall.index] == token and stall.owner == player then
			unlock(stall)
		end
	end)
	return { ok = true }
end

-- Debug: end the cooldown now (if not locked).
function LockService.skipCooldown(player: Player)
	local stall = StallService.ofPlayer(player)
	if stall then
		stall.parts.model:SetAttribute("LockCooldownEndsAt", workspace:GetServerTimeNow())
	end
end

function LockService.init()
	Remotes.onInvoke("ActivateLock", 0, function(player)
		return LockService.activate(player)
	end)
	for _, stall in StallService.all() do
		stall.lockPrompt.Triggered:Connect(function(player)
			if stall.owner ~= player then
				return
			end
			local result = LockService.activate(player)
			if not result.ok and result.error then
				NotifyService.notify(player, "warning", result.error)
			end
		end)
	end
	-- A freed stall starts unlocked with no cooldown for the next owner.
	DataService.onReleasing(function(player)
		local stall = StallService.ofPlayer(player)
		if stall then
			tokens[stall.index] = (tokens[stall.index] or 0) + 1
			stall.parts.model:SetAttribute("LockEndsAt", nil)
			stall.parts.model:SetAttribute("LockCooldownEndsAt", nil)
			unlock(stall)
		end
	end)
end

function LockService.start()
	for _, stall in StallService.all() do
		stall.parts.model:SetAttribute("Locked", false)
		setBarrier(stall, false)
	end
end

return LockService
