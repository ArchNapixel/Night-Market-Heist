--!strict
-- Intruder detection (camera alerts), ejecting non-owners from locked stalls,
-- and movement sanity checks for players carrying a stolen item.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local StallService = require(script.Parent.StallService)
local MapService = require(script.Parent.MapService)
local Analytics = require(script.Parent.AnalyticsService)

local SecurityService = {}

SecurityService.hooks = {
	-- StealService: a carrier moved further than allowed.
	onCarryViolation = nil :: ((player: Player) -> ())?,
}

type Sample = { position: Vector3, time: number }

local samples: { [Player]: Sample } = {}
local insideByStall: { [number]: { [Player]: boolean } } = {}
local lastAlert: { [number]: { [Player]: number } } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
SecurityService.rootOf = rootOf

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Start (or restart) movement sampling from where the player is now.
function SecurityService.resetBaseline(player: Player)
	local root = rootOf(player)
	if root then
		samples[player] = { position = root.Position, time = os.clock() }
	else
		samples[player] = nil
	end
end

-- Server-side teleport that the carry sanity check knows about.
function SecurityService.teleport(player: Player, cframe: CFrame)
	local character = player.Character
	if not character then
		return
	end
	character:PivotTo(cframe)
	samples[player] = { position = cframe.Position, time = os.clock() }
end

function SecurityService.ejectIntruders(stall: StallService.Stall)
	for _, player in Players:GetPlayers() do
		if player ~= stall.owner then
			local root = rootOf(player)
			if root and MapService.isInside(stall.parts.zone, root.Position) then
				SecurityService.teleport(player, MapService.outsideEntrance(stall.parts))
			end
		end
	end
end

local function sanityCheck()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("CarryingItemId") == nil then
			samples[player] = nil
			continue
		end
		local root = rootOf(player)
		local last = samples[player]
		if not root then
			continue
		end
		if last then
			local dt = now - last.time
			local speed = player:GetAttribute("CarrySpeed")
			local carrySpeed = if type(speed) == "number" then speed else StealConfig.carrySpeed
			local allowed = carrySpeed * dt * StealConfig.sanityMultiplier + StealConfig.sanitySlack
			local moved = (flat(root.Position) - flat(last.position)).Magnitude
			if moved > allowed then
				Analytics.suspicious(
					player,
					"CarrySpeed",
					string.format("moved %.1f studs in %.2fs (allowed %.1f)", moved, dt, allowed)
				)
				samples[player] = nil
				local hook = SecurityService.hooks.onCarryViolation
				if hook then
					hook(player)
				end
				continue
			end
		end
		samples[player] = { position = root.Position, time = now }
	end
end

local function intruderCheck()
	local now = os.clock()
	for _, stall in StallService.all() do
		local owner = stall.owner
		local inside = insideByStall[stall.index] or {}
		local nowInside: { [Player]: boolean } = {}
		if owner then
			local locked = stall.parts.model:GetAttribute("Locked") == true
			local camera = StallService.upgradeLevel(stall, "camera")
			for _, player in Players:GetPlayers() do
				if player == owner then
					continue
				end
				local root = rootOf(player)
				if not root or not MapService.isInside(stall.parts.zone, root.Position) then
					continue
				end
				if locked then
					SecurityService.teleport(player, MapService.outsideEntrance(stall.parts))
					continue
				end
				nowInside[player] = true
				if not inside[player] and camera >= 1 then
					local alerts = lastAlert[stall.index] or {}
					lastAlert[stall.index] = alerts
					local last = alerts[player]
					if last == nil or now - last >= Upgrades.cameraAlertCooldown then
						alerts[player] = now
						local payload: Types.IntruderPayload = { userId = player.UserId }
						Net.re("IntruderAlert"):FireClient(owner, payload)
					end
				end
			end
		end
		insideByStall[stall.index] = nowInside
	end
end

function SecurityService.init()
	Players.PlayerRemoving:Connect(function(player)
		samples[player] = nil
		for _, set in insideByStall do
			set[player] = nil
		end
		for _, set in lastAlert do
			set[player] = nil
		end
	end)
end

function SecurityService.start()
	task.spawn(function()
		while true do
			task.wait(StealConfig.sanityInterval)
			local ok, err = pcall(sanityCheck :: any)
			if not ok then
				warn("[SecurityService] sanity check failed: " .. tostring(err))
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(StealConfig.intruderInterval)
			local ok, err = pcall(intruderCheck :: any)
			if not ok then
				warn("[SecurityService] intruder check failed: " .. tostring(err))
			end
		end
	end)
end

return SecurityService
