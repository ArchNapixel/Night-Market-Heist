--!strict
-- NPC thieves (Phase 6). Two uses:
--  * the staged heist at the end of the tutorial: a slow thief takes the new
--    player's starter item so they get a chase and a catch in their first
--    minute. It never takes anything for real.
--  * raids in quiet servers: now and then a thief raids a player's stall, so
--    solo players still get defending action. If it escapes, the item is gone.
-- The thief walks with PathfindingService, grabs (lock, guard pet and the usual
-- protections apply to raids), then runs with the item. Anyone can tag it.
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Npc = require(ReplicatedStorage.Shared.Config.NpcThieves)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local ItemModels = require(ReplicatedStorage.Shared.ItemModels)
local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local StallService = require(script.Parent.StallService)
local InventoryService = require(script.Parent.InventoryService)
local LockService = require(script.Parent.LockService)
local SecurityService = require(script.Parent.SecurityService)
local NotifyService = require(script.Parent.NotifyService)
local Analytics = require(script.Parent.AnalyticsService)

type Stall = StallService.Stall

type Raid = {
	npc: Model,
	humanoid: Humanoid,
	root: BasePart,
	stall: Stall,
	owner: Player,
	slot: number,
	uid: string,
	itemId: string,
	staged: boolean,
	taken: boolean,
	done: boolean,
	prompt: ProximityPrompt?,
}

local NpcThiefService = {}

local raids: { Raid } = {}
local folder: Folder
local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local function moment(payload: Types.MomentPayload)
	Net.re("Moment"):FireAllClients(payload)
end

local function ground(xz: { number }): Vector3
	return Vector3.new(xz[1], MapService.plazaSpawn.Position.Y + 3, xz[2])
end

local function spawnNpc(position: Vector3): (Model, Humanoid, BasePart)
	local desc = Instance.new("HumanoidDescription")
	local body = Color3.fromHex(Npc.bodyColor)
	desc.HeadColor = Color3.fromRGB(230, 190, 150)
	desc.TorsoColor = body
	desc.LeftArmColor = body
	desc.RightArmColor = body
	desc.LeftLegColor = body
	desc.RightLegColor = body
	local model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	model.Name = Npc.name
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = Npc.name
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = model:FindFirstChild("Head") :: BasePart
	local hood = Instance.new("Part")
	hood.Name = "Hood"
	hood.Shape = Enum.PartType.Ball
	hood.Size = Vector3.new(1.6, 1.7, 1.6)
	hood.Color = Color3.fromHex(Npc.hoodColor)
	hood.Material = Enum.Material.Fabric
	hood.CanCollide = false
	hood.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = head
	weld.Part1 = hood
	weld.C0 = CFrame.new(0, 0.15, 0.15)
	weld.Parent = hood
	hood.Parent = model
	model:PivotTo(CFrame.new(position))
	model.Parent = folder
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "NpcThief")
	return model, humanoid, root
end

-- Walk to a point with pathfinding (straight line if no path). False if the raid ended.
local function walkTo(raid: Raid, target: Vector3): boolean
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false })
	local ok = pcall(function()
		path:ComputeAsync(raid.root.Position, target)
	end)
	local points: { Vector3 } = {}
	if ok and path.Status == Enum.PathStatus.Success then
		for _, wp in path:GetWaypoints() do
			table.insert(points, wp.Position)
		end
	else
		table.insert(points, target)
	end
	for _, point in points do
		if raid.done then
			return false
		end
		local reached = false
		local conn = raid.humanoid.MoveToFinished:Connect(function()
			reached = true
		end)
		raid.humanoid:MoveTo(point)
		local start = os.clock()
		while not reached and not raid.done and os.clock() - start < Npc.pathTimeout do
			task.wait(0.1)
		end
		conn:Disconnect()
	end
	return not raid.done
end

local function finish(raid: Raid)
	if raid.done then
		return
	end
	raid.done = true
	local i = table.find(raids, raid)
	if i then
		table.remove(raids, i)
	end
	if raid.prompt then
		raid.prompt:Destroy()
	end
	if raid.taken then
		raid.stall.inTransit[raid.uid] = nil
		StallService.render(raid.stall.index)
	end
	if raid.owner.Parent then
		raid.owner:SetAttribute("NpcThiefPos", nil)
	end
	local npc = raid.npc
	task.delay(0.2, function()
		npc:Destroy()
	end)
end

-- Can this thief still take that item? Raids follow the same protections as players.
local function stillValid(raid: Raid): boolean
	local stall = raid.stall
	-- the staged tutorial heist ignores the lock: the new player should get their chase
	if stall.owner ~= raid.owner or (LockService.isLocked(stall) and not raid.staged) then
		return false
	end
	local entry = StallService.displayed(stall)[raid.slot]
	if not entry or entry.uid ~= raid.uid or (stall.inTransit[raid.uid] and not raid.taken) then
		return false
	end
	if raid.staged then
		return true
	end
	local data = DataService.get(raid.owner)
	local robbedUntil = stall.parts.model:GetAttribute("RobbedUntil")
	return data ~= nil
		and data.shieldSecondsLeft <= 0
		and not (type(robbedUntil) == "number" and now() < robbedUntil)
		and Economy.itemCount(data.items) >= StealConfig.minOwnerItems
end

local function caught(raid: Raid, catcher: Player)
	local root = SecurityService.rootOf(catcher)
	if raid.done or not root then
		return
	end
	if (root.Position - raid.root.Position).Magnitude > StealConfig.tagDistance + StealConfig.distanceSlack then
		return
	end
	local position = raid.root.Position
	finish(raid)
	local data = DataService.get(catcher)
	if data then
		data.stats.catches += 1
		DataService.push(catcher, { "stats" })
	end
	if not raid.staged and Npc.raidBounty > 0 then
		DataService.addCoins(catcher, Npc.raidBounty, "bounty")
	end
	moment({
		kind = "npcCaught",
		userId = catcher.UserId,
		otherUserId = raid.owner.UserId,
		itemId = raid.itemId,
		position = position,
	})
	NotifyService.notify(
		catcher,
		"success",
		if raid.staged then "You caught your first thief! That's how it's done." else `You caught the {Npc.name}!`
	)
	Analytics.custom(catcher, if raid.staged then "TutorialThiefCaught" else "NpcThiefCaught", 1)
end

local function escape(raid: Raid)
	local owner = raid.owner
	local data = DataService.get(owner)
	if not raid.staged and data and data.items[raid.uid] and stillValid(raid) then
		InventoryService.removeItem(data, raid.uid)
		data.stats.timesRobbed += 1
		InventoryService.changed(owner, { "stats" })
		DataService.requestSave(owner)
		raid.stall.parts.model:SetAttribute("RobbedUntil", now() + StealConfig.robbedProtectSeconds)
		local def = Items.byId[raid.itemId]
		NotifyService.notify(owner, "danger", `The {Npc.name} got away with your {def.name}!`)
		moment({ kind = "npcEscape", userId = 0, otherUserId = owner.UserId, itemId = raid.itemId })
		if Rarities.byId[def.rarity].announce then
			NotifyService.announce(`A {Npc.name} got away with {owner.DisplayName}'s {def.name}!`, def.rarity)
		end
	elseif raid.staged then
		NotifyService.notify(owner, "info", "The thief dropped your item and ran. Next time, tag them!")
	end
	finish(raid)
end

local function run(raid: Raid)
	local stall = raid.stall
	raid.humanoid.WalkSpeed = if raid.staged then Npc.tutorialWalkSpeed else Npc.raidWalkSpeed
	-- Walk in through the entrance to the pedestal
	local entrance = MapService.outsideEntrance(stall.parts).Position
	local pad = stall.parts.slots[raid.slot]
	local toward = ((entrance - pad.Position) * Vector3.new(1, 0, 1)).Unit
	local reach = pad.Position + toward * 2
	if not walkTo(raid, entrance) or not walkTo(raid, reach) or not stillValid(raid) then
		finish(raid)
		return
	end
	-- The grab: guard pet slows raids, the lock stops them
	local def = Items.byId[raid.itemId]
	local seconds = Rarities.byId[def.rarity].grabTime
		* (if raid.staged then 1 else StallService.guardMultiplier(stall))
	raid.npc:SetAttribute("Grabbing", def.rarity)
	if StallService.upgradeLevel(stall, "guard") >= 1 then
		StallService.guardBark(stall)
	end
	local start = os.clock()
	while os.clock() - start < seconds do
		task.wait(0.2)
		if raid.done or not stillValid(raid) then
			raid.npc:SetAttribute("Grabbing", nil)
			finish(raid)
			return
		end
	end
	raid.npc:SetAttribute("Grabbing", nil)

	-- Take it and run
	raid.taken = true
	stall.inTransit[raid.uid] = true
	StallService.render(stall.index)
	local head = raid.npc:FindFirstChild("Head") :: BasePart
	local carried = ItemModels.build(raid.itemId, { carried = true })
	carried.Name = "CarriedItem"
	local weld = Instance.new("Weld")
	weld.Name = "CarryWeld"
	weld.Part0 = head
	weld.Part1 = carried.PrimaryPart :: BasePart
	weld.C0 = CFrame.new(0, StealConfig.carryHeight, 0)
	weld.Parent = carried
	carried.Parent = raid.npc
	raid.npc:SetAttribute("CarryingItemId", raid.itemId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TagThief"
	prompt.ActionText = "Tag thief"
	prompt.ObjectText = Npc.name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = StealConfig.tagDistance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("Kind", "tag")
	prompt:SetAttribute("ThiefUserId", 0)
	prompt.Parent = raid.root
	raid.prompt = prompt
	prompt.Triggered:Connect(function(player)
		caught(raid, player)
	end)
	moment({ kind = "npcSteal", userId = 0, otherUserId = raid.owner.UserId, itemId = raid.itemId })
	NotifyService.notify(raid.owner, "danger", `A {Npc.name} grabbed your {def.name}! Tag them!`)
	raid.humanoid.WalkSpeed = if raid.staged then Npc.tutorialCarrySpeed else Npc.raidCarrySpeed

	if raid.staged then
		-- Easy mode: wander up and down the lane until caught (or give up)
		local giveUp = os.clock() + Npc.tutorialGiveUpSeconds
		local lane = { ground({ 0, 70 }), ground({ 0, 150 }) }
		local leg = 1
		while not raid.done and os.clock() < giveUp do
			walkTo(raid, lane[leg])
			leg = 3 - leg
		end
		if not raid.done then
			escape(raid)
		end
		return
	end
	local best = Npc.escapePoints[1]
	for _, point in Npc.escapePoints do
		if (ground(point) - raid.root.Position).Magnitude < (ground(best) - raid.root.Position).Magnitude then
			best = point
		end
	end
	if walkTo(raid, ground(best)) then
		escape(raid)
	end
end

local function startRaid(owner: Player, staged: boolean): boolean
	local stall = StallService.ofPlayer(owner)
	local data = DataService.get(owner)
	if not stall or not data then
		return false
	end
	-- Staged: the starter item if it's on display. Raids: any displayed item.
	local choices: { { slot: number, uid: string, itemId: string } } = {}
	for slot, entry in StallService.displayed(stall) do
		local item = data.items[entry.uid]
		if item and not stall.inTransit[entry.uid] and (not staged or item.source == "starter") then
			table.insert(choices, { slot = slot, uid = entry.uid, itemId = entry.itemId })
		end
	end
	if #choices == 0 and staged then
		for slot, entry in StallService.displayed(stall) do
			if data.items[entry.uid] then
				table.insert(choices, { slot = slot, uid = entry.uid, itemId = entry.itemId })
			end
		end
	end
	if #choices == 0 then
		return false
	end
	local pick = choices[rng:NextInteger(1, #choices)]
	local spawnAt = ground(Npc.spawnPoints[rng:NextInteger(1, #Npc.spawnPoints)])
	local npc, humanoid, root = spawnNpc(spawnAt)
	local raid: Raid = {
		npc = npc,
		humanoid = humanoid,
		root = root,
		stall = stall,
		owner = owner,
		slot = pick.slot,
		uid = pick.uid,
		itemId = pick.itemId,
		staged = staged,
		taken = false,
		done = false,
		prompt = nil,
	}
	if not stillValid(raid) then
		npc:Destroy()
		return false
	end
	table.insert(raids, raid)
	task.spawn(function()
		local ok, err = pcall(run :: any, raid)
		if not ok then
			warn("[NpcThiefService] raid failed: " .. tostring(err))
			finish(raid)
		end
	end)
	-- Keep the owner's arrow on the thief
	task.spawn(function()
		while not raid.done do
			if raid.taken and owner.Parent then
				owner:SetAttribute("NpcThiefPos", raid.root.Position)
			end
			task.wait(Npc.positionUpdateSeconds)
		end
	end)
	return true
end

function NpcThiefService.stage(player: Player)
	startRaid(player, true)
end

local function quietRaids()
	while true do
		task.wait(Npc.raidCheckSeconds)
		local players = DataService.loadedPlayers()
		if #players == 0 or #players > Npc.quietMaxPlayers or #raids > 0 or rng:NextNumber() > Npc.raidChance then
			continue
		end
		local target = players[rng:NextInteger(1, #players)]
		local data = DataService.get(target)
		if data and data.tutorialDone then
			startRaid(target, false)
		end
	end
end

function NpcThiefService.init()
	folder = Instance.new("Folder")
	folder.Name = "NpcThieves"
	folder.Parent = workspace
	DataService.onTutorialDone(function(player)
		task.wait(Npc.tutorialDelay)
		if player.Parent then
			NpcThiefService.stage(player)
		end
	end)
	DataService.onReleasing(function(player)
		for _, raid in table.clone(raids) do
			if raid.owner == player then
				finish(raid)
			end
		end
	end)
end

function NpcThiefService.start()
	task.spawn(quietRaids)
end

return NpcThiefService
