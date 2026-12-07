--!strict
-- Thief and owner tools (3.4, 3.5): bought with coins, single use, a few of each
-- carried (saved). Every effect is applied here; clients only draw it from the
-- attributes and Moments this sets. None of them do damage: they hide, mark,
-- slow or stun briefly.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Chase = require(ReplicatedStorage.Shared.Config.Chase)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local DataService = require(script.Parent.DataService)
local StallService = require(script.Parent.StallService)
local SecurityService = require(script.Parent.SecurityService)
local StealService = require(script.Parent.StealService)
local MapService = require(script.Parent.MapService)
local NotifyService = require(script.Parent.NotifyService)
local Analytics = require(script.Parent.AnalyticsService)
local Remotes = require(script.Parent.Parent.Remotes)

local ToolService = {}

type Result = { ok: boolean, error: string? }

local lastUse: { [Player]: number } = {}
local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local function moment(payload: Types.MomentPayload)
	Net.re("Moment"):FireAllClients(payload)
end

local function fail(message: string): Result
	return { ok = false, error = message }
end

local function effectPart(props: { [string]: any }, seconds: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = workspace
	Debris:AddItem(p, seconds)
	return p
end

-- The nearest other player carrying loot, within range.
local function nearestCarrier(player: Player, range: number): Player?
	local root = SecurityService.rootOf(player)
	if not root then
		return nil
	end
	local best: Player? = nil
	local bestDistance = range
	for thief in StealService.activeCarries() do
		local theirs = SecurityService.rootOf(thief)
		if thief ~= player and theirs then
			local d = (theirs.Position - root.Position).Magnitude
			if d <= bestDistance then
				best, bestDistance = thief, d
			end
		end
	end
	return best
end

-- Effects ---------------------------------------------------------------------

local effects: { [string]: (player: Player, root: BasePart, aim: Vector3) -> Result } = {}

effects.smoke = function(player, root)
	local cloud =
		effectPart({ Name = "SmokeCloud", Transparency = 1, Size = Vector3.new(8, 6, 8) }, Chase.smokeSeconds + 2)
	cloud.Position = root.Position
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(170, 170, 180))
	e.Size = NumberSequence.new(4, 7)
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Speed = NumberRange.new(1, 3)
	e.Lifetime = NumberRange.new(2, 3)
	e.Rate = 40
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = cloud
	task.delay(Chase.smokeSeconds, function()
		e.Enabled = false
	end)
	player:SetAttribute("SmokedUntil", now() + Chase.smokeSeconds)
	local carry = StealService.carryOf(player)
	local highlight = carry and carry.highlight
	if highlight then
		highlight.Enabled = false
		task.delay(Chase.smokeSeconds, function()
			if highlight.Parent then
				highlight.Enabled = true
			end
		end)
	end
	moment({ kind = "smoke", userId = player.UserId, position = root.Position })
	return { ok = true }
end

effects.firecracker = function(player, root)
	local best: StallService.Stall? = nil
	local bestDistance = Chase.firecrackerRange
	for _, stall in StallService.all() do
		local d = (stall.parts.zone.Position - root.Position).Magnitude
		if stall.owner ~= player and d <= bestDistance then
			best, bestDistance = stall, d
		end
	end
	if not best then
		return fail("No stall close enough to throw it into")
	end
	local stall = best :: StallService.Stall
	local model = stall.parts.model
	local untilTime = now() + Chase.distractSeconds
	local spot = stall.parts.zone.Position - Vector3.new(0, stall.parts.zone.Size.Y / 2 - 0.5, 0)
	model:SetAttribute("DistractedUntil", untilTime)
	model:SetAttribute("DistractPos", spot)
	StealService.refreshHoldTimes(stall)
	task.delay(Chase.distractSeconds, function()
		if model:GetAttribute("DistractedUntil") == untilTime then
			model:SetAttribute("DistractedUntil", nil)
			model:SetAttribute("DistractPos", nil)
			StealService.refreshHoldTimes(stall)
		end
	end)
	moment({ kind = "firecracker", userId = player.UserId, stallIndex = stall.index, position = spot })
	return { ok = true }
end

effects.grapple = function(player, root)
	local carry = StealService.carryOf(player)
	if not carry then
		return fail("Use it while carrying loot")
	end
	if carry.grappleUsed then
		return fail("Already used on this carry")
	end
	local target: Vector3? = nil
	local bestDistance = Chase.grappleRange
	for _, inst in CollectionService:GetTagged("Rooftop") do
		if inst:IsA("BasePart") then
			local p = inst.CFrame:PointToObjectSpace(root.Position)
			local half = inst.Size / 2
			local closest = inst.CFrame
				* Vector3.new(math.clamp(p.X, -half.X, half.X), half.Y, math.clamp(p.Z, -half.Z, half.Z))
			local d = ((closest - root.Position) * Vector3.new(1, 0, 1)).Magnitude
			if d <= bestDistance then
				target, bestDistance = closest, d
			end
		end
	end
	if not target then
		return fail("No rooftop in reach")
	end
	carry.grappleUsed = true
	local landing = (target :: Vector3) + Vector3.new(0, 3, 0)
	moment({ kind = "grapple", userId = player.UserId, position = landing })
	SecurityService.teleport(player, CFrame.new(landing) * root.CFrame.Rotation)
	return { ok = true }
end

effects.decoySack = function(player, root)
	local spot = root.Position - Vector3.new(0, 2, 0)
	local bag = effectPart({
		Name = "DecoySack",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(150, 110, 60),
	}, Chase.decoySackSeconds)
	bag.Position = spot
	player:SetAttribute("DecoyUntil", now() + Chase.decoySackSeconds)
	player:SetAttribute("DecoyPos", spot)
	return { ok = true }
end

effects.paint = function(player)
	local target = nearestCarrier(player, Chase.paintRange)
	if not target then
		return fail("No thief in range")
	end
	local theirs = SecurityService.rootOf(target)
	target:SetAttribute("PaintedUntil", now() + Chase.paintSeconds)
	moment({
		kind = "paint",
		userId = target.UserId,
		otherUserId = player.UserId,
		position = if theirs then theirs.Position else nil,
	})
	NotifyService.notify(target, "warning", "You've been paint-bombed! You're leaving footprints.")
	return { ok = true }
end

effects.net = function(player, root, aim)
	local dir = aim * Vector3.new(1, 0, 1)
	if dir.Magnitude < 0.1 then
		return fail("Aim first")
	end
	dir = dir.Unit
	local net = effectPart({
		Name = "Net",
		Size = Vector3.new(3, 3, 0.3),
		Material = Enum.Material.ForceField,
		Color = Color3.fromRGB(240, 240, 255),
	}, Chase.netRange / Chase.netSpeed + 1)
	local position = root.Position + dir * 2
	net.CFrame = CFrame.lookAt(position, position + dir)
	local travelled = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		local step = Chase.netSpeed * dt
		travelled += step
		position += dir * step
		net.CFrame = CFrame.lookAt(position, position + dir)
		for thief in StealService.activeCarries() do
			local theirs = SecurityService.rootOf(thief)
			if thief ~= player and theirs and (theirs.Position - position).Magnitude <= Chase.netHitRadius then
				thief:SetAttribute("SlowedUntil", now() + Chase.netSlowSeconds)
				moment({ kind = "netHit", userId = thief.UserId, otherUserId = player.UserId, position = position })
				NotifyService.notify(player, "success", `Netted {thief.DisplayName}!`)
				conn:Disconnect()
				net:Destroy()
				return
			end
		end
		if travelled >= Chase.netRange or not net.Parent then
			conn:Disconnect()
			net:Destroy()
		end
	end)
	return { ok = true }
end

effects.bell = function(player)
	local stall = StallService.ofPlayer(player)
	if not stall then
		return fail("You need a stall")
	end
	local revealed = 0
	for _, other in Players:GetPlayers() do
		local theirs = SecurityService.rootOf(other)
		if
			other ~= player
			and theirs
			and MapService.isInside(stall.parts.zone, theirs.Position)
			and other.Character
		then
			local highlight = Instance.new("Highlight")
			highlight.Name = "AlarmReveal"
			highlight.FillColor = Color3.fromRGB(255, 140, 0)
			highlight.OutlineColor = Color3.fromRGB(255, 200, 80)
			highlight.FillTransparency = 0.5
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Parent = other.Character
			Debris:AddItem(highlight, Chase.bellRevealSeconds)
			NotifyService.notify(other, "danger", `{player.DisplayName} rang the alarm: everyone can see you!`)
			revealed += 1
		end
	end
	moment({ kind = "bell", userId = player.UserId, stallIndex = stall.index })
	NotifyService.notify(
		player,
		"info",
		if revealed > 0 then `Revealed {revealed} thief(s)!` else "Nobody's in your stall"
	)
	return { ok = true }
end

effects.decoyItem = function(player)
	local stall = StallService.ofPlayer(player)
	if not stall then
		return fail("You need a stall")
	end
	-- Something tempting: a random Epic
	local tempting: { string } = {}
	for _, def in Items.list do
		if def.rarity == "Epic" then
			table.insert(tempting, def.id)
		end
	end
	if not StallService.addDecoy(stall, tempting[rng:NextInteger(1, #tempting)]) then
		return fail("No free pedestal (or a decoy is already out)")
	end
	return { ok = true }
end

-- Remotes -----------------------------------------------------------------------

local function buy(player: Player, id: any): Result
	if not Remotes.isId(id) or Chase.tools[id] == nil then
		return Remotes.bad(player, "BuyTool", "bad tool id") :: any
	end
	local data = DataService.get(player)
	if not data then
		return fail("Still loading, try again")
	end
	local count = data.tools[id] or 0
	if count >= Chase.toolMax then
		return fail(`You can carry {Chase.toolMax} at most`)
	end
	if not DataService.trySpend(player, Chase.tools[id].price, "tool", id) then
		return fail("Not enough coins")
	end
	data.tools[id] = count + 1
	DataService.push(player, { "tools" })
	return { ok = true }
end

local function use(player: Player, id: any, aim: any): Result
	if not Remotes.isId(id) or Chase.tools[id] == nil then
		return Remotes.bad(player, "UseTool", "bad tool id") :: any
	end
	if typeof(aim) ~= "Vector3" or aim.Magnitude ~= aim.Magnitude or aim.Magnitude > 2 then
		return Remotes.bad(player, "UseTool", "bad aim") :: any
	end
	local data = DataService.get(player)
	local root = SecurityService.rootOf(player)
	if not data or not root then
		return fail("Still loading, try again")
	end
	if (data.tools[id] or 0) <= 0 then
		return fail("You don't have any")
	end
	if os.clock() - (lastUse[player] or 0) < Chase.toolCooldown then
		return fail("Too fast")
	end
	local result = effects[id](player, root, aim)
	if result.ok then
		lastUse[player] = os.clock()
		data.tools[id] -= 1
		if data.tools[id] <= 0 then
			data.tools[id] = nil
		end
		DataService.push(player, { "tools" })
		Analytics.custom(player, "ToolUsed_" .. id, 1)
	end
	return result
end

function ToolService.init()
	Remotes.onInvoke("BuyTool", 1, buy)
	Remotes.onInvoke("UseTool", 2, use)
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
end

function ToolService.start() end

return ToolService
