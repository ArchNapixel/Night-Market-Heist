--!strict
-- Market events (Phase 4). A director starts one event every 6 to 10 minutes,
-- announces it 15 s ahead (workspace NextEvent / NextEventAt) and never runs two
-- at once (workspace Event / EventEndsAt). Gameplay effects are server-side:
--  * blackout: GrabTimeScale + CamerasOffline (read by ChaseService / Security)
--  * patrol: a guard NPC whose lantern beam sends loot carriers home
--  * goldenCrate: hold E for 5 s to open, others can tackle the opener
--  * festival: IncomeMultiplier (read by IncomeService)
--  * smugglers: a cart of grabbable items with a guard pet
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local WeightedPick = require(ReplicatedStorage.Shared.Util.WeightedPick)
local ItemModels = require(ReplicatedStorage.Shared.ItemModels)
local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local InventoryService = require(script.Parent.InventoryService)
local SecurityService = require(script.Parent.SecurityService)
local StealService = require(script.Parent.StealService)
local NotifyService = require(script.Parent.NotifyService)
local Analytics = require(script.Parent.AnalyticsService)

local EventService = {}

local rng = Random.new()
local pickRng: Types.Rng = rng :: any

local function now(): number
	return workspace:GetServerTimeNow()
end

local function moment(payload: Types.MomentPayload)
	Net.re("Moment"):FireAllClients(payload)
end

local function newPart(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

local function newPrompt(kind: string, action: string, object: string, hold: number, parent: Instance): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = StealConfig.grabDistance + 1
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("Kind", kind)
	prompt.Parent = parent
	return prompt
end

-- Server-side hold timing for event prompts (same rule as stealing).
type Hold = { prompt: ProximityPrompt, time: number, ended: number?, tackled: boolean }
local holds: { [Player]: Hold } = {}

local function trackHolds(prompt: ProximityPrompt, onBegan: ((Player) -> ())?, onEnded: ((Player) -> ())?)
	prompt.PromptButtonHoldBegan:Connect(function(player)
		holds[player] = { prompt = prompt, time = os.clock(), ended = nil, tackled = false }
		if onBegan then
			onBegan(player)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		local hold = holds[player]
		if hold and hold.prompt == prompt and hold.ended == nil then
			hold.ended = os.clock()
		end
		if onEnded then
			onEnded(player)
		end
	end)
end

-- Was this trigger a real, full, un-tackled hold from close enough?
local function validHold(player: Player, prompt: ProximityPrompt, required: number): boolean
	local hold = holds[player]
	holds[player] = nil
	if not hold or hold.prompt ~= prompt or hold.tackled then
		return false
	end
	if (hold.ended or os.clock()) - hold.time < required - StealConfig.holdTolerance then
		Analytics.suspicious(player, "EarlyEventGrab", prompt:GetAttribute("Kind") :: string)
		return false
	end
	local root = SecurityService.rootOf(player)
	local anchor = prompt.Parent
	return root ~= nil
		and anchor ~= nil
		and anchor:IsA("BasePart")
		and (root.Position - anchor.Position).Magnitude <= prompt.MaxActivationDistance + StealConfig.distanceSlack
end

local function giveItem(player: Player, itemId: string, source: Types.ItemSource): boolean
	local data = DataService.get(player)
	if not data or InventoryService.isFull(data) then
		NotifyService.notify(player, "warning", "Your backpack is full")
		return false
	end
	InventoryService.addToBackpack(data, HttpService:GenerateGUID(false), {
		id = itemId,
		obtainedAt = os.time(),
		source = source,
	})
	InventoryService.changed(player)
	DataService.requestSave(player)
	return true
end

local function sendHome(player: Player)
	SecurityService.teleport(player, MapService.plazaSpawn.CFrame + Vector3.new(0, 3, 0))
end

-- Events -----------------------------------------------------------------------------

local function blackout()
	workspace:SetAttribute("GrabTimeScale", Events.blackoutGrabScale)
	workspace:SetAttribute("CamerasOffline", true)
	task.wait(Events.blackoutSeconds)
	workspace:SetAttribute("GrabTimeScale", nil)
	workspace:SetAttribute("CamerasOffline", nil)
end

local function buildGuard(): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "NightPatrol"
	local coat = Color3.fromRGB(30, 40, 80)
	local body = newPart(
		{ Name = "Body", Size = Vector3.new(2.4, 3, 1.4), Color = coat, Material = Enum.Material.Fabric },
		model
	)
	newPart({
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		Color = Color3.fromRGB(240, 200, 160),
	}, model)
	newPart({ Name = "Hat", Size = Vector3.new(1.9, 0.6, 1.9), Color = coat }, model)
	newPart({ Name = "Legs", Size = Vector3.new(2, 2.2, 1.2), Color = Color3.fromRGB(20, 20, 30) }, model)
	local lantern = newPart({
		Name = "Lantern",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.9, 0.9, 0.9),
		Color = Color3.fromRGB(255, 220, 140),
		Material = Enum.Material.Neon,
	}, model)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Range = Events.patrolBeamLength
	spot.Angle = Events.patrolBeamAngle * 2
	spot.Brightness = 4
	spot.Color = Color3.fromRGB(255, 220, 140)
	spot.Parent = lantern
	model.PrimaryPart = body
	model.Parent = workspace
	return model, lantern
end

local function placeGuard(model: Model, cf: CFrame)
	local parts = model:GetChildren() :: { any }
	local offsets = {
		Body = CFrame.new(0, 3.7, 0),
		Head = CFrame.new(0, 6, 0),
		Hat = CFrame.new(0, 6.9, 0),
		Legs = CFrame.new(0, 1.1, 0),
		Lantern = CFrame.new(1.3, 3.6, -1.2),
	}
	for _, p in parts do
		p.CFrame = cf * (offsets :: any)[p.Name]
	end
end

local function patrol()
	local model, lantern = buildGuard()
	local route: { Vector3 } = {}
	for _, w in Events.patrolRoute do
		table.insert(route, Vector3.new(w[1], MapService.plazaSpawn.Position.Y - 0.2, w[2]))
	end
	local leg, travelled = 1, 0
	local position = route[1]
	local facing = (route[2] - route[1]).Unit
	local lastCheck = 0
	local ends = now() + Events.patrolSeconds
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	while now() < ends do
		local dt = task.wait()
		local a, b = route[leg], route[leg % #route + 1]
		local length = (b - a).Magnitude
		travelled += Events.patrolSpeed * dt
		if travelled >= length then
			travelled -= length
			leg = leg % #route + 1
			a, b = route[leg], route[leg % #route + 1]
			length = (b - a).Magnitude
		end
		facing = if length > 0 then (b - a).Unit else facing
		position = a + facing * math.min(travelled, length)
		placeGuard(model, CFrame.lookAt(position, position + facing))
		-- Anyone carrying loot inside the lantern beam is sent home
		if os.clock() - lastCheck >= Events.patrolCheckSeconds then
			lastCheck = os.clock()
			local eye = lantern.Position
			for thief, carry in StealService.activeCarries() do
				local root = SecurityService.rootOf(thief)
				if not root then
					continue
				end
				local to = root.Position - eye
				local flat = Vector3.new(to.X, 0, to.Z)
				if flat.Magnitude > Events.patrolBeamLength or flat.Magnitude < 0.1 then
					continue
				end
				local angle = math.deg(math.acos(math.clamp(flat.Unit:Dot(facing), -1, 1)))
				if angle > Events.patrolBeamAngle then
					continue
				end
				params.FilterDescendantsInstances = { model, root.Parent :: Instance }
				if workspace:Raycast(eye, to, params) then
					continue -- a wall in the way
				end
				StealService.cancel(carry, "patrol")
				sendHome(thief)
				moment({ kind = "patrolCatch", userId = thief.UserId, position = root.Position })
				NotifyService.notify(thief, "danger", "Caught in the patrol's lantern! The loot went back.")
			end
		end
	end
	model:Destroy()
end

local function rollGolden(): string?
	local entries = {}
	for rarity, weight in Events.goldenCrateOdds do
		table.insert(entries, { key = rarity, weight = weight })
	end
	local rarity = WeightedPick.pick(entries, pickRng)
	local pool = if rarity then WeightedPick.itemsOfRarity(rarity) else {}
	return if #pool > 0 then pool[rng:NextInteger(1, #pool)] else nil
end

local function goldenCrate()
	local spot = Events.goldenCrateSpots[rng:NextInteger(1, #Events.goldenCrateSpots)]
	local ground = MapService.plazaSpawn.Position.Y - 0.2
	local landing = Vector3.new(spot[1], ground + 1.5, spot[2])
	local folder = Instance.new("Folder")
	folder.Name = "GoldenCrate"
	folder.Parent = workspace
	local crate = newPart({
		Name = "Crate",
		Size = Vector3.new(3, 3, 3),
		Color = Color3.fromHex("#FFC83D"),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Position = landing + Vector3.new(0, Events.goldenCrateHeight, 0),
	}, folder)
	local chute = newPart({
		Name = "Parachute",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(9, 4, 9),
		Color = Color3.fromRGB(215, 38, 61),
		Material = Enum.Material.Fabric,
		Position = crate.Position + Vector3.new(0, 6, 0),
	}, folder)
	local light = Instance.new("PointLight")
	light.Color = crate.Color
	light.Range = 30
	light.Brightness = 3
	light.Parent = crate
	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromScale(10, 2)
	marker.StudsOffset = Vector3.new(0, 4, 0)
	marker.AlwaysOnTop = true
	marker.LightInfluence = 0
	marker.Parent = crate
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "GOLDEN CRATE"
	label.TextScaled = true
	label.TextColor3 = crate.Color
	label.TextStrokeTransparency = 0.2
	label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	label.Parent = marker

	-- Parachute down
	local start = os.clock()
	while os.clock() - start < Events.goldenCrateFallSeconds do
		local a = (os.clock() - start) / Events.goldenCrateFallSeconds
		crate.Position = landing + Vector3.new(math.sin(a * 8) * 2, Events.goldenCrateHeight * (1 - a), 0)
		chute.Position = crate.Position + Vector3.new(0, 6, 0)
		task.wait()
	end
	crate.Position = landing
	chute:Destroy()

	local opened = false
	local prompt = newPrompt("golden", "Open", "Golden Crate", Events.goldenCrateHold, crate)
	local tacklePrompts: { [Player]: ProximityPrompt } = {}
	local function dropTackle(holder: Player)
		local tp = tacklePrompts[holder]
		if tp then
			tp:Destroy()
			tacklePrompts[holder] = nil
		end
		if holder.Parent then
			holder:SetAttribute("OpeningGoldenCrate", nil)
		end
	end
	trackHolds(prompt, function(holder)
		holder:SetAttribute("OpeningGoldenCrate", true)
		local root = SecurityService.rootOf(holder)
		if not root or tacklePrompts[holder] then
			return
		end
		-- Others can tackle the player holding it
		local tp = newPrompt("tackle", "Tackle", holder.DisplayName, 0, root)
		tp.MaxActivationDistance = Events.tackleDistance
		tp:SetAttribute("HolderUserId", holder.UserId)
		tacklePrompts[holder] = tp
		tp.Triggered:Connect(function(tackler)
			local hold = holds[holder]
			local theirs = SecurityService.rootOf(tackler)
			if tackler == holder or not hold or not theirs then
				return
			end
			if (theirs.Position - root.Position).Magnitude > Events.tackleDistance + StealConfig.distanceSlack then
				return
			end
			hold.tackled = true
			holder:SetAttribute("FrozenUntil", now() + Events.tackleStunSeconds)
			moment({ kind = "tackle", userId = tackler.UserId, otherUserId = holder.UserId, position = root.Position })
			NotifyService.notify(holder, "danger", `{tackler.DisplayName} tackled you off the crate!`)
			dropTackle(holder)
		end)
	end, dropTackle)
	prompt.Triggered:Connect(function(player)
		if opened or not validHold(player, prompt, Events.goldenCrateHold) then
			return
		end
		local itemId = rollGolden()
		if not itemId or not giveItem(player, itemId, "crate") then
			return
		end
		opened = true
		local def = Items.byId[itemId]
		NotifyService.announce(
			`{player.DisplayName} opened the Golden Crate: {NotifyService.article(def.rarity)} {def.name}!`,
			def.rarity
		)
		if def.rarity == "Legendary" then
			moment({ kind = "legendaryPull", userId = player.UserId, itemId = itemId })
		end
		Analytics.custom(player, "GoldenCrateOpened", 1)
	end)
	local deadline = os.clock() + Events.goldenCrateSeconds
	while not opened and os.clock() < deadline do
		task.wait(0.25)
	end
	for holder in tacklePrompts do
		dropTackle(holder)
	end
	folder:Destroy()
end

local function festival()
	workspace:SetAttribute("IncomeMultiplier", Events.festivalIncomeMultiplier)
	task.wait(Events.festivalSeconds)
	workspace:SetAttribute("IncomeMultiplier", nil)
end

local function smugglers()
	local cart = Instance.new("Model")
	cart.Name = "SmugglersCart"
	local wood = Color3.fromRGB(110, 70, 40)
	local bed =
		newPart({ Name = "Bed", Size = Vector3.new(5, 1, 9), Color = wood, Material = Enum.Material.WoodPlanks }, cart)
	cart.PrimaryPart = bed
	local parts: { [BasePart]: CFrame } = {}
	local function attach(p: BasePart, offset: CFrame)
		parts[p] = offset
	end
	attach(bed, CFrame.new(0, 1.8, 0))
	for _, x in { -2.8, 2.8 } do
		for _, z in { -3, 3 } do
			attach(
				newPart({
					Name = "Wheel",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.5, 2.6, 2.6),
					Color = Color3.fromRGB(60, 40, 25),
					Material = Enum.Material.Wood,
				}, cart),
				CFrame.new(x, 1.3, z)
			)
		end
	end
	-- The cart's guard pet sits on the front
	attach(
		newPart({ Name = "GuardDog", Size = Vector3.new(1.2, 1.2, 1.8), Color = Color3.fromHex("#E8B04B") }, cart),
		CFrame.new(0, 2.9, -3.6)
	)
	-- Items on the cart, each grabbable once
	local crate = Crates.byId[Events.smugglersCrateId]
	local slots = Events.smugglersItems
	for i = 1, slots do
		local itemId = WeightedPick.rollCrate(crate, pickRng)
		if not itemId then
			continue
		end
		local def = Items.byId[itemId]
		local model = ItemModels.build(itemId, { visual = true })
		model.Parent = cart
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local offset = CFrame.new(-1.2 + col * 2.4, 2.3, -2.5 + row * 2.6)
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				attach(p, offset * p.CFrame)
			end
		end
		local root = model.PrimaryPart :: BasePart
		local hold = Rarities.byId[def.rarity].grabTime * Events.smugglersGuardMultiplier
		local prompt = newPrompt("smuggle", "Grab", def.name, hold, root)
		prompt:SetAttribute("ItemId", itemId)
		trackHolds(prompt)
		local taken = false
		prompt.Triggered:Connect(function(player)
			if taken or not validHold(player, prompt, hold) then
				return
			end
			if not giveItem(player, itemId, "npc") then
				return
			end
			taken = true
			model:Destroy()
			NotifyService.notify(player, "success", `You grabbed {def.name} off the cart!`)
			if Rarities.byId[def.rarity].announce then
				NotifyService.announce(
					`{player.DisplayName} grabbed {NotifyService.article(def.rarity)} {def.name} off the smuggler's cart!`,
					def.rarity
				)
			end
		end)
	end
	cart.Parent = workspace

	local from = Vector3.new(Events.cartStart[1], MapService.plazaSpawn.Position.Y - 0.2, Events.cartStart[2])
	local to = Vector3.new(Events.cartEnd[1], from.Y, Events.cartEnd[2])
	local start = os.clock()
	local conn = RunService.Heartbeat:Connect(function()
		local a = math.min(1, (os.clock() - start) / Events.smugglersSeconds)
		local base = CFrame.lookAt(from:Lerp(to, a), to)
		local list, frames = {}, {}
		for p, offset in parts do
			if p.Parent then
				table.insert(list, p)
				table.insert(frames, base * offset)
			end
		end
		workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	task.wait(Events.smugglersSeconds)
	conn:Disconnect()
	cart:Destroy()
end

local runners: { [string]: () -> () } = {
	blackout = blackout,
	patrol = patrol,
	goldenCrate = goldenCrate,
	festival = festival,
	smugglers = smugglers,
}

local durations: { [string]: number } = {
	blackout = Events.blackoutSeconds,
	patrol = Events.patrolSeconds,
	goldenCrate = Events.goldenCrateSeconds + Events.goldenCrateFallSeconds,
	festival = Events.festivalSeconds,
	smugglers = Events.smugglersSeconds,
}

-- Director ------------------------------------------------------------------------------

local last: string? = nil

local function pickEvent(): string
	local entries = {}
	for id, weight in Events.weights do
		if id ~= last then
			table.insert(entries, { key = id, weight = weight })
		end
	end
	return WeightedPick.pick(entries, pickRng) or "festival"
end

-- Runs one event now (also used by the debug panel). Never overlaps another.
function EventService.run(id: string)
	if workspace:GetAttribute("Event") ~= nil or not runners[id] then
		return
	end
	last = id
	workspace:SetAttribute("NextEvent", id)
	workspace:SetAttribute("NextEventAt", now() + Events.warningSeconds)
	NotifyService.announce(`{Events.names[id]} in {Events.warningSeconds} seconds! {Events.blurbs[id]}`, "Epic")
	task.wait(Events.warningSeconds)
	workspace:SetAttribute("NextEvent", nil)
	workspace:SetAttribute("NextEventAt", nil)
	workspace:SetAttribute("Event", id)
	workspace:SetAttribute("EventEndsAt", now() + durations[id])
	local ok, err = pcall(runners[id] :: any)
	if not ok then
		warn(`[EventService] {id} failed: {err}`)
	end
	workspace:SetAttribute("Event", nil)
	workspace:SetAttribute("EventEndsAt", nil)
end

function EventService.init()
	Players.PlayerRemoving:Connect(function(player)
		holds[player] = nil
	end)
end

function EventService.start()
	task.spawn(function()
		task.wait(Events.firstEventSeconds)
		while true do
			local startedAt = os.clock()
			EventService.run(pickEvent())
			-- 6 to 10 minutes from one start to the next
			local gap = rng:NextNumber(Events.minGapSeconds, Events.maxGapSeconds)
			task.wait(math.max(0, gap - (os.clock() - startedAt)))
		end
	end)
end

return EventService
