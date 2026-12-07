--!strict
-- Stealing: grab prompts (server-checked hold time), carrying, delivery, tag,
-- cancel paths and every anti-grief rule. Grab, deliver and tag never go
-- through a remote: prompts are handled on the server and re-checked here.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local StallService = require(script.Parent.StallService)
local InventoryService = require(script.Parent.InventoryService)
local SecurityService = require(script.Parent.SecurityService)
local LockService = require(script.Parent.LockService)
local NotifyService = require(script.Parent.NotifyService)
local Analytics = require(script.Parent.AnalyticsService)
local RateLimiter = require(script.Parent.RateLimiter)
local ItemModels = require(script.Parent.Parent.ItemModels)

type Stall = StallService.Stall

type Carry = {
	thief: Player,
	victim: Player?, -- nil for NPC stalls
	victimUserId: number, -- 0 for NPC stalls
	stall: Stall,
	slot: number,
	uid: string,
	itemId: string,
	isNpc: boolean,
	deadline: number, -- workspace:GetServerTimeNow() based
	model: Model?,
	highlight: Highlight?,
	tagPrompt: ProximityPrompt?,
	humanoid: Humanoid?,
	walkSpeed: number,
	jumpPower: number,
	jumpHeight: number,
	connections: { RBXScriptConnection },
}

type Hold = { prompt: ProximityPrompt, time: number, ended: number? }

local StealService = {}

local carries: { [Player]: Carry } = {}
local holds: { [Player]: Hold } = {}
local cooldownUntil: { [Player]: number } = {}
local npcCooldownUntil: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

function StealService.isCarrying(player: Player): boolean
	return carries[player] ~= nil
end

local function setCooldown(player: Player, seconds: number)
	local untilTime = now() + seconds
	cooldownUntil[player] = untilTime
	if player.Parent then
		player:SetAttribute("StealCooldownUntil", untilTime)
	end
end

local function itemName(itemId: string): string
	local def = Items.byId[itemId]
	return if def then def.name else itemId
end

local function fireState(player: Player?, payload: Types.StealStatePayload)
	if player and player.Parent then
		Net.re("StealState"):FireClient(player, payload)
	end
end

-- Every rule from the design, checked on the server. Returns (ok, reason).
function StealService.canGrab(thief: Player, stall: Stall, slot: number, uid: string): (boolean, string?)
	if carries[thief] then
		return false, "You're already carrying something"
	end
	if stall.owner == thief then
		return false, nil -- own stall: silently ignore
	end
	local thiefData = DataService.get(thief)
	if not thiefData or not StallService.ofPlayer(thief) then
		return false, nil
	end
	if InventoryService.isFull(thiefData) then
		return false, "Your backpack is full"
	end
	local t = now()
	local cd = cooldownUntil[thief]
	if cd and t < cd then
		return false, string.format("Steal cooldown: %ds", math.ceil(cd - t))
	end
	if LockService.isLocked(stall) then
		return false, "This stall is locked"
	end
	if stall.inTransit[uid] then
		return false, "Someone is already carrying that"
	end
	local entry = StallService.displayed(stall)[slot]
	if not entry or entry.uid ~= uid then
		return false, nil
	end

	if stall.isNpc then
		local npcCd = npcCooldownUntil[thief]
		if npcCd and t < npcCd then
			return false, string.format("Merchants are watching you: %ds", math.ceil(npcCd - t))
		end
		return true, nil
	end

	local ownerData = StallService.ownerData(stall)
	if not ownerData then
		return false, nil
	end
	if ownerData.shieldSecondsLeft > 0 then
		return false, "This stall is protected by a new-player shield"
	end
	local robbedUntil = stall.parts.model:GetAttribute("RobbedUntil")
	if type(robbedUntil) == "number" and t < robbedUntil then
		return false, "This stall was robbed recently"
	end
	if Economy.itemCount(ownerData.items) < StealConfig.minOwnerItems then
		return false, "That's their last item. Have a heart!"
	end
	return true, nil
end

-- Shared teardown: restore the thief, clear attributes, return the pedestal.
local function finish(carry: Carry)
	if carries[carry.thief] ~= carry then
		return
	end
	carries[carry.thief] = nil
	for _, conn in carry.connections do
		conn:Disconnect()
	end
	if carry.model then
		carry.model:Destroy()
	end
	if carry.highlight then
		carry.highlight:Destroy()
	end
	if carry.tagPrompt then
		carry.tagPrompt:Destroy()
	end
	local humanoid = carry.humanoid
	if humanoid and humanoid.Parent then
		humanoid.WalkSpeed = carry.walkSpeed
		humanoid.JumpPower = carry.jumpPower
		humanoid.JumpHeight = carry.jumpHeight
	end
	local thief = carry.thief
	if thief.Parent then
		thief:SetAttribute("CarryingFrom", nil)
		thief:SetAttribute("CarryingFromStall", nil)
		thief:SetAttribute("CarryingItemId", nil)
		thief:SetAttribute("CarryDeadline", nil)
		thief:SetAttribute("CarrySpeed", nil)
	end
	carry.stall.inTransit[carry.uid] = nil
	StallService.render(carry.stall.index)
end

function StealService.cancel(carry: Carry, reason: string)
	if carries[carry.thief] ~= carry then
		return
	end
	finish(carry)
	if carry.thief.Parent then
		setCooldown(carry.thief, StealConfig.cooldownAfterCancel)
	end
	local name = itemName(carry.itemId)
	fireState(carry.thief, {
		role = "thief",
		state = "cancelled",
		itemId = carry.itemId,
		otherUserId = carry.victimUserId,
	})
	fireState(carry.victim, {
		role = "victim",
		state = "cancelled",
		itemId = carry.itemId,
		otherUserId = carry.thief.UserId,
	})
	if carry.thief.Parent then
		local message = if reason == "timeout"
			then `Too slow! The {name} went back.`
			else `The {name} went back to its stall.`
		NotifyService.notify(carry.thief, "warning", message)
	end
	if carry.victim and carry.victim.Parent then
		NotifyService.notify(carry.victim, "success", `Your {name} is back on your stall!`)
	end
	Analytics.custom(carry.thief, "StealCancelled_" .. reason, 1)
end

local function deliver(carry: Carry)
	local thief = carry.thief
	local thiefData = DataService.get(thief)
	if not thiefData then
		StealService.cancel(carry, "noData")
		return
	end
	if InventoryService.isFull(thiefData) then
		StealService.cancel(carry, "full")
		return
	end

	-- Transfer in one synchronous block: no yields from here to the saves.
	local victim = carry.victim
	local victimData = if victim then DataService.get(victim) else nil
	if carry.isNpc then
		local entry = carry.stall.npcSlots[carry.slot]
		if entry and entry.uid == carry.uid then
			carry.stall.npcSlots[carry.slot] = nil
		end
	else
		if not victimData or victimData.items[carry.uid] == nil then
			StealService.cancel(carry, "victimMissing")
			return
		end
		InventoryService.removeItem(victimData, carry.uid)
		victimData.stats.timesRobbed += 1
	end

	local uid = carry.uid
	if thiefData.items[uid] then
		uid = HttpService:GenerateGUID(false) -- never overwrite an existing item
	end
	InventoryService.addItem(thiefData, uid, {
		id = carry.itemId,
		obtainedAt = os.time(),
		source = if carry.isNpc then "npc" else "steal",
	})
	thiefData.stats.steals += 1

	finish(carry)
	setCooldown(thief, StealConfig.cooldownAfterDeliver)
	if not carry.isNpc then
		carry.stall.parts.model:SetAttribute("RobbedUntil", now() + StealConfig.robbedProtectSeconds)
	end

	InventoryService.changed(thief, { "stats" })
	DataService.requestSave(thief)
	if victim and victimData then
		InventoryService.changed(victim, { "stats" })
		DataService.requestSave(victim)
	end

	local def = Items.byId[carry.itemId]
	local rarity = Rarities.byId[def.rarity]
	NotifyService.notify(thief, "success", `You stole {def.name}!`)
	if victim then
		NotifyService.notify(victim, "danger", `Your {def.name} was stolen`)
	end
	fireState(thief, { role = "thief", state = "delivered", itemId = carry.itemId, otherUserId = carry.victimUserId })
	fireState(victim, { role = "victim", state = "delivered", itemId = carry.itemId, otherUserId = thief.UserId })
	if rarity.announce then
		local from = if victim then victim.DisplayName else NotifyService.article(MapConfig.npcName)
		NotifyService.announce(
			`{thief.DisplayName} stole {NotifyService.article(rarity.name)} {def.name} from {from}!`,
			rarity.id
		)
	end
	local value = Economy.sellValue(carry.itemId)
	Analytics.economy(thief, "source", value, thiefData.coins, Analytics.Gameplay, "steal_" .. carry.itemId)
	Analytics.custom(thief, if carry.isNpc then "StealDeliveredNpc" else "StealDelivered", value)
end

local function tag(player: Player, carry: Carry)
	if carries[carry.thief] ~= carry or player ~= carry.victim then
		return
	end
	local victimRoot = SecurityService.rootOf(player)
	local thiefRoot = SecurityService.rootOf(carry.thief)
	if not victimRoot or not thiefRoot then
		return
	end
	if (victimRoot.Position - thiefRoot.Position).Magnitude > StealConfig.tagDistance + StealConfig.distanceSlack then
		Analytics.suspicious(player, "FarTag", "tag from too far")
		return
	end
	local thief = carry.thief
	finish(carry)
	SecurityService.teleport(thief, MapService.plazaSpawn.CFrame + Vector3.new(0, 3, 0))
	setCooldown(thief, StealConfig.cooldownAfterCaught)

	local victimData = DataService.get(player)
	if victimData then
		victimData.stats.catches += 1
		DataService.push(player, { "stats" })
	end
	fireState(thief, { role = "thief", state = "caught", itemId = carry.itemId, otherUserId = player.UserId })
	fireState(player, { role = "victim", state = "caught", itemId = carry.itemId, otherUserId = thief.UserId })
	NotifyService.notify(player, "success", `You caught {thief.DisplayName}!`)
	Analytics.custom(player, "ThiefCaught", 1)
end

local function startCarry(thief: Player, stall: Stall, slot: number, uid: string, itemId: string)
	local character = thief.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not character or not humanoid or not head or not head:IsA("BasePart") then
		return
	end

	local guardLevel = StallService.upgradeLevel(stall, "guard")
	local guardDef = Upgrades.byId.guard.levels[guardLevel]
	local speed = if guardDef and guardDef.carrySpeed then guardDef.carrySpeed else StealConfig.carrySpeed

	local carry: Carry = {
		thief = thief,
		victim = stall.owner,
		victimUserId = if stall.owner then stall.owner.UserId else 0,
		stall = stall,
		slot = slot,
		uid = uid,
		itemId = itemId,
		isNpc = stall.isNpc,
		deadline = now() + StealConfig.deliverySeconds,
		model = nil,
		highlight = nil,
		tagPrompt = nil,
		humanoid = humanoid,
		walkSpeed = humanoid.WalkSpeed,
		jumpPower = humanoid.JumpPower,
		jumpHeight = humanoid.JumpHeight,
		connections = {},
	}
	carries[thief] = carry
	stall.inTransit[uid] = true
	StallService.render(stall.index)

	-- Item copy above the thief's head
	local model = ItemModels.build(itemId, { carried = true })
	model.Name = "CarriedItem"
	model:PivotTo(head.CFrame * CFrame.new(0, StealConfig.carryHeight, 0))
	local weld = Instance.new("Weld")
	weld.Name = "CarryWeld"
	weld.Part0 = head
	weld.Part1 = model.PrimaryPart :: BasePart
	weld.C0 = CFrame.new(0, StealConfig.carryHeight, 0)
	weld.Parent = model
	model.Parent = character
	carry.model = model

	humanoid.WalkSpeed = speed
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0

	thief:SetAttribute("CarryingFrom", carry.victimUserId)
	thief:SetAttribute("CarryingFromStall", stall.index)
	thief:SetAttribute("CarryingItemId", itemId)
	thief:SetAttribute("CarryDeadline", carry.deadline)
	thief:SetAttribute("CarrySpeed", speed)

	local highlight = Instance.new("Highlight")
	highlight.Name = "ThiefHighlight"
	highlight.FillColor = Color3.fromRGB(255, 40, 40)
	highlight.FillTransparency = 0.6
	highlight.OutlineColor = Color3.fromRGB(255, 80, 80)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = character
	highlight.Parent = character
	carry.highlight = highlight

	-- Only the victim can tag (client hides it for others; the server checks).
	if stall.owner then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "TagThief"
			prompt.ActionText = "Tag thief"
			prompt.ObjectText = thief.DisplayName
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = StealConfig.tagDistance
			prompt.RequiresLineOfSight = false
			prompt.Style = Enum.ProximityPromptStyle.Custom
			prompt:SetAttribute("Kind", "tag")
			prompt:SetAttribute("VictimUserId", stall.owner.UserId)
			prompt.Parent = root
			carry.tagPrompt = prompt
			table.insert(
				carry.connections,
				prompt.Triggered:Connect(function(player)
					tag(player, carry)
				end)
			)
		end
	end

	table.insert(
		carry.connections,
		humanoid.Died:Connect(function()
			StealService.cancel(carry, "died")
		end)
	)
	table.insert(
		carry.connections,
		humanoid.Seated:Connect(function(active)
			if active then
				StealService.cancel(carry, "seated")
			end
		end)
	)
	table.insert(
		carry.connections,
		thief.CharacterRemoving:Connect(function()
			StealService.cancel(carry, "characterRemoved")
		end)
	)

	SecurityService.resetBaseline(thief)
	if stall.isNpc then
		npcCooldownUntil[thief] = now() + StealConfig.npcPerThiefCooldown
		thief:SetAttribute("NpcCooldownUntil", npcCooldownUntil[thief])
	end

	fireState(thief, {
		role = "thief",
		state = "started",
		itemId = itemId,
		otherUserId = carry.victimUserId,
		deadline = carry.deadline,
	})
	fireState(stall.owner, {
		role = "victim",
		state = "started",
		itemId = itemId,
		otherUserId = thief.UserId,
		deadline = carry.deadline,
	})
	Analytics.custom(thief, if stall.isNpc then "StealStartedNpc" else "StealStarted", 1)
end

local function onTriggered(
	player: Player,
	prompt: ProximityPrompt,
	stall: Stall,
	slot: number,
	uid: string,
	itemId: string
)
	-- Server-side hold time: the hold must have begun on this prompt long enough ago.
	local hold = holds[player]
	holds[player] = nil
	local required = prompt.HoldDuration
	if required > 0 then
		local held = if hold and hold.prompt == prompt then (hold.ended or os.clock()) - hold.time else -1
		if held < required - StealConfig.holdTolerance then
			Analytics.suspicious(player, "EarlyGrab", string.format("held %.2fs of %.2fs", held, required))
			return
		end
	end
	local root = SecurityService.rootOf(player)
	local anchor = prompt.Parent
	if not root or not anchor or not anchor:IsA("BasePart") then
		return
	end
	if (root.Position - anchor.Position).Magnitude > prompt.MaxActivationDistance + StealConfig.distanceSlack then
		Analytics.suspicious(player, "FarGrab", "grab from too far")
		return
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local ok, reason = StealService.canGrab(player, stall, slot, uid)
	if not ok then
		if reason then
			NotifyService.notify(player, "warning", reason)
		end
		return
	end
	startCarry(player, stall, slot, uid, itemId)
end

local function attachPrompt(stall: Stall, slot: number, uid: string, itemId: string, model: Model)
	local root = model.PrimaryPart
	local def = Items.byId[itemId]
	if not root or not def then
		return
	end
	local rarity = Rarities.byId[def.rarity]
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StealPrompt"
	prompt.ActionText = "Steal " .. def.name
	prompt.ObjectText = rarity.name
	prompt.HoldDuration = rarity.grabTime * StallService.guardMultiplier(stall)
	prompt.MaxActivationDistance = StealConfig.grabDistance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("Kind", "steal")
	prompt:SetAttribute("StallIndex", stall.index)
	prompt:SetAttribute("Slot", slot)
	prompt:SetAttribute("Uid", uid)
	prompt:SetAttribute("ItemId", itemId)
	prompt:SetAttribute("Rarity", def.rarity)
	prompt.Parent = root

	prompt.PromptButtonHoldBegan:Connect(function(player)
		holds[player] = { prompt = prompt, time = os.clock() }
		-- Warn the owner (camera >= 1) and bark (guard >= 1), only for grabs that could succeed.
		if not RateLimiter.allow(player, "grabAlert", 1, 2) then
			return
		end
		if not StealService.canGrab(player, stall, slot, uid) then
			return
		end
		if StallService.upgradeLevel(stall, "guard") >= 1 then
			StallService.guardBark(stall)
		end
		if stall.owner and StallService.upgradeLevel(stall, "camera") >= 1 then
			fireState(stall.owner, {
				role = "victim",
				state = "grabbing",
				itemId = itemId,
				otherUserId = player.UserId,
			})
		end
	end)
	-- Roblox fires HoldEnded just BEFORE Triggered when a hold completes, so keep
	-- the record and stamp the end time; an early release simply never triggers.
	prompt.PromptButtonHoldEnded:Connect(function(player)
		local hold = holds[player]
		if hold and hold.prompt == prompt and hold.ended == nil then
			hold.ended = os.clock()
		end
	end)
	prompt.Triggered:Connect(function(player)
		onTriggered(player, prompt, stall, slot, uid, itemId)
	end)
end

local function loop()
	local t = now()
	for thief, carry in carries do
		if t >= carry.deadline then
			StealService.cancel(carry, "timeout")
			continue
		end
		local own = StallService.ofPlayer(thief)
		local root = SecurityService.rootOf(thief)
		if own and root and MapService.inDropZone(own.parts, root.Position) then
			deliver(carry)
		end
	end
end

function StealService.init()
	StallService.hooks.onItemModel = attachPrompt
	SecurityService.hooks.onCarryViolation = function(player)
		local carry = carries[player]
		if carry then
			StealService.cancel(carry, "speed")
		end
	end
	-- Registered last, so it runs first when a player leaves.
	DataService.onReleasing(function(player)
		for thief, carry in carries do
			if thief == player or carry.victim == player then
				StealService.cancel(carry, "left")
			end
		end
		holds[player] = nil
		cooldownUntil[player] = nil
		npcCooldownUntil[player] = nil
	end)
end

function StealService.start()
	task.spawn(function()
		while true do
			task.wait(StealConfig.loopInterval)
			local ok, err = pcall(loop :: any)
			if not ok then
				warn("[StealService] loop failed: " .. tostring(err))
			end
		end
	end)
end

return StealService
