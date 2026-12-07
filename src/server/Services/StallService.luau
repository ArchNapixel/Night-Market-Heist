--!strict
-- Stall assignment ("claiming"), display models on pedestals, locked slot pads,
-- guard pet / camera models, the stall sign and register world UI.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local ItemModels = require(ReplicatedStorage.Shared.ItemModels)

type PlayerData = Types.PlayerData
type StallParts = MapService.StallParts

export type NpcSlot = { uid: string, itemId: string }
export type Displayed = { uid: string, itemId: string }

type SlotVisual = { key: string, model: Model }

export type Stall = {
	index: number,
	parts: StallParts,
	owner: Player?,
	isNpc: boolean,
	npcSlots: { [number]: NpcSlot },
	npcEmptiedAt: { [number]: number },
	inTransit: { [string]: boolean }, -- uids currently carried away by a thief
	decoys: { [number]: Displayed }, -- owner's Decoy Item tool: fake items by slot (never saved)
	visuals: { [number]: SlotVisual },
	itemsFolder: Folder,
	decorKey: string,
	collectPrompt: ProximityPrompt,
	lockPrompt: ProximityPrompt,
	characterConn: RBXScriptConnection?,
}

local StallService = {}

StallService.hooks = {
	-- StealService: attach a steal prompt to a freshly built display model.
	onItemModel = nil :: ((stall: Stall, slot: number, uid: string, itemId: string, model: Model) -> ())?,
	-- NpcStallService: a stall became free.
	onFreed = nil :: ((index: number) -> ())?,
}

local stalls: { Stall } = {}

function StallService.get(index: number): Stall
	return stalls[index]
end

function StallService.all(): { Stall }
	return stalls
end

function StallService.ofPlayer(player: Player): Stall?
	for _, stall in stalls do
		if stall.owner == player then
			return stall
		end
	end
	return nil
end

function StallService.ownerData(stall: Stall): PlayerData?
	return if stall.owner then DataService.get(stall.owner) else nil
end

function StallService.upgradeLevel(stall: Stall, id: Types.UpgradeId): number
	local data = StallService.ownerData(stall)
	return if data then data.upgrades[id] else 0
end

function StallService.unlockedSlots(stall: Stall): number
	if stall.isNpc then
		return EconomyConfig.npcSlots
	end
	local data = StallService.ownerData(stall)
	return if data then data.upgrades.slots else 0
end

-- What is on each pedestal right now: slot -> { uid, itemId }
function StallService.displayed(stall: Stall): { [number]: Displayed }
	local result: { [number]: Displayed } = {}
	if stall.isNpc then
		for slot, entry in stall.npcSlots do
			result[slot] = { uid = entry.uid, itemId = entry.itemId }
		end
		return result
	end
	local data = StallService.ownerData(stall)
	if data then
		for key, uid in data.display do
			local item = data.items[uid]
			local slot = tonumber(key)
			if item and slot then
				result[slot] = { uid = uid, itemId = item.id }
			end
		end
	end
	for slot, decoy in stall.decoys do
		if result[slot] == nil then
			result[slot] = decoy
		end
	end
	return result
end

local DECOY_PREFIX = "decoy:"

function StallService.isDecoy(stall: Stall, uid: string): boolean
	return string.sub(uid, 1, #DECOY_PREFIX) == DECOY_PREFIX and next(stall.decoys) ~= nil
end

-- Owner tool: a fake item on the first free unlocked pedestal. One per stall.
function StallService.addDecoy(stall: Stall, itemId: string): boolean
	if next(stall.decoys) ~= nil then
		return false
	end
	local shown = StallService.displayed(stall)
	for slot = 1, StallService.unlockedSlots(stall) do
		if shown[slot] == nil then
			stall.decoys[slot] = { uid = DECOY_PREFIX .. HttpService:GenerateGUID(false), itemId = itemId }
			StallService.render(stall.index)
			return true
		end
	end
	return false
end

function StallService.removeDecoy(stall: Stall, slot: number)
	stall.decoys[slot] = nil
	StallService.render(stall.index)
end

function StallService.isInTransit(player: Player, uid: string): boolean
	local stall = StallService.ofPlayer(player)
	return stall ~= nil and stall.inTransit[uid] == true
end

-- Grab hold time multiplier from the owner's guard pet (none while a firecracker distracts it).
function StallService.guardMultiplier(stall: Stall): number
	local distracted = stall.parts.model:GetAttribute("DistractedUntil")
	if type(distracted) == "number" and workspace:GetServerTimeNow() < distracted then
		return 1
	end
	local level = StallService.upgradeLevel(stall, "guard")
	local def = Upgrades.byId.guard.levels[level]
	return if def and def.grabMultiplier then def.grabMultiplier else 1
end

-- Lion-dog guard. Level 2 is bigger with golden armour. It sits facing the
-- entrance; all its motion (sleep, alert, chase, happy) runs on the client.
local function buildGuardPet(stall: Stall, level: number): Model
	local spot = stall.parts.guardSpot
	local base = spot.CFrame * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, math.pi, 0)
	local scale = if level >= 2 then Upgrades.guardLevel2Scale else 1
	local model = Instance.new("Model")
	model.Name = "GuardPet"
	local function add(
		name: string,
		size: Vector3,
		offset: Vector3,
		color: string,
		material: Enum.Material?,
		shape: Enum.PartType?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * scale
		p.CFrame = base * CFrame.new(offset * scale)
		p.Color = Color3.fromHex(color)
		p.Material = material or Enum.Material.SmoothPlastic
		p.Shape = shape or Enum.PartType.Block
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = model
		return p
	end
	local body = add("Body", Vector3.new(1.4, 1.2, 2.2), Vector3.new(0, 0.9, 0), "#E8B04B")
	add("Head", Vector3.new(1.3, 1.3, 1.3), Vector3.new(0, 1.9, 1.1), "#E8B04B")
	add("Mane", Vector3.new(1.8, 1.8, 0.4), Vector3.new(0, 1.9, 0.6), "#C1440E", Enum.Material.Fabric)
	add("EarL", Vector3.new(0.3, 0.4, 0.3), Vector3.new(-0.45, 2.7, 1.1), "#C1440E")
	add("EarR", Vector3.new(0.3, 0.4, 0.3), Vector3.new(0.45, 2.7, 1.1), "#C1440E")
	add("EyeL", Vector3.new(0.2, 0.2, 0.1), Vector3.new(-0.3, 2.05, 1.76), "#111111", Enum.Material.Neon)
	add("EyeR", Vector3.new(0.2, 0.2, 0.1), Vector3.new(0.3, 2.05, 1.76), "#111111", Enum.Material.Neon)
	add("Tail", Vector3.new(0.3, 0.3, 0.9), Vector3.new(0, 1.4, -1.4), "#C1440E")
	if level >= 2 then
		add("Collar", Vector3.new(1.5, 0.25, 0.4), Vector3.new(0, 1.35, 0.55), "#FFC83D", Enum.Material.Neon)
		add("Armour", Vector3.new(1.6, 0.5, 2), Vector3.new(0, 1.55, -0.1), "#FFC83D", Enum.Material.Metal)
		add("Helm", Vector3.new(1.4, 0.35, 1.4), Vector3.new(0, 2.65, 1.1), "#FFC83D", Enum.Material.Metal)
	end
	model:SetAttribute("Level", level)
	model.PrimaryPart = body
	local sound = Sounds.guardBark
	if sound.id ~= 0 then
		local s = Instance.new("Sound")
		s.Name = "Bark"
		s.SoundId = "rbxassetid://" .. sound.id
		s.Volume = sound.volume
		s.Parent = body
	end
	model.Parent = stall.parts.model
	return model
end

local function buildCamera(stall: Stall, level: number): Model
	local mount = stall.parts.cameraMount.CFrame
	local model = Instance.new("Model")
	model.Name = "SecurityCamera"
	local function add(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: string,
		material: Enum.Material?,
		shape: Enum.PartType?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = Color3.fromHex(color)
		p.Material = material or Enum.Material.Metal
		p.Shape = shape or Enum.PartType.Block
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = model
	end
	-- Looks back into the stall (+Z local). It sweeps, tracks and blinks on the client.
	local look = mount * CFrame.Angles(math.rad(-25), math.pi, 0)
	add("Body", Vector3.new(0.9, 0.7, 1.4), look, "#D9D9E3")
	add(
		"Lens",
		Vector3.new(0.3, 0.6, 0.6),
		look * CFrame.new(0, 0, -0.8) * CFrame.Angles(0, math.rad(90), 0),
		"#222222",
		nil,
		Enum.PartType.Cylinder
	)
	add(
		"RecLight",
		Vector3.new(0.15, 0.15, 0.15),
		look * CFrame.new(0.3, 0.3, -0.5),
		"#FF2E2E",
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	model:SetAttribute("Level", level)
	model.Parent = stall.parts.model
	return model
end

local function renderDecor(stall: Stall)
	local guard = StallService.upgradeLevel(stall, "guard")
	local camera = StallService.upgradeLevel(stall, "camera")
	local key = guard .. ":" .. camera
	if key == stall.decorKey then
		return
	end
	stall.decorKey = key
	for _, name in { "GuardPet", "SecurityCamera" } do
		local old = stall.parts.model:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	if guard > 0 then
		buildGuardPet(stall, guard)
	end
	if camera > 0 then
		buildCamera(stall, camera)
	end
end

-- The guard pet barks during a grab (its jumping and tugging run on the client).
function StallService.guardBark(stall: Stall)
	local pet = stall.parts.model:FindFirstChild("GuardPet")
	local body = if pet and pet:IsA("Model") then pet.PrimaryPart else nil
	local bark = body and body:FindFirstChild("Bark")
	if bark and bark:IsA("Sound") then
		bark:Play()
	end
end

local function renderPads(stall: Stall)
	local unlocked = StallService.unlockedSlots(stall)
	for slot, pad in stall.parts.slots do
		local isUnlocked = slot <= unlocked
		pad.Color = Color3.fromHex(if isUnlocked then MapConfig.pedestalColor else MapConfig.lockedPadColor)
		pad.Transparency = if isUnlocked then 0 else 0.4
		local gui = pad:FindFirstChild("LockedGui")
		local level = Upgrades.byId.slots.levels[slot]
		local showPrice = not isUnlocked and stall.owner ~= nil and level ~= nil
		if showPrice and level then
			if not gui then
				local billboard = Instance.new("BillboardGui")
				billboard.Name = "LockedGui"
				billboard.Size = UDim2.fromScale(3.5, 1.2)
				billboard.StudsOffset = Vector3.new(0, 1.6, 0)
				billboard.MaxDistance = 40
				billboard.LightInfluence = 0
				local text = Instance.new("TextLabel")
				text.Name = "Text"
				text.BackgroundTransparency = 1
				text.Size = UDim2.fromScale(1, 1)
				text.TextScaled = true
				text.FontFace = Font.fromEnum(Enum.Font.GothamBold)
				text.TextColor3 = Color3.fromHex("#C9CCE8")
				text.TextStrokeTransparency = 0.5
				text.Parent = billboard
				billboard.Parent = pad
				gui = billboard
			end
			local text = (gui :: Instance):FindFirstChild("Text") :: TextLabel
			text.Text = "🔒 " .. Format.coins(level.cost)
		elseif gui then
			gui:Destroy()
		end
	end
end

-- Rebuild pedestal models that changed (or all of them with force).
function StallService.render(index: number, force: boolean?)
	local stall = stalls[index]
	local displayed = StallService.displayed(stall)
	for slot, pad in stall.parts.slots do
		local entry = displayed[slot]
		local transit = entry ~= nil and stall.inTransit[entry.uid] == true
		local key = if entry then entry.uid .. (if transit then ":ghost" else "") else ""
		local visual: SlotVisual? = stall.visuals[slot]
		if visual and (force or visual.key ~= key) then
			visual.model:Destroy()
			stall.visuals[slot] = nil
			visual = nil
		end
		if entry and not visual then
			local model = if transit then ItemModels.ghost(entry.itemId) else ItemModels.build(entry.itemId)
			model:PivotTo(pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0))
			model:SetAttribute("Uid", entry.uid)
			model:SetAttribute("StallIndex", index)
			model:SetAttribute("Slot", slot)
			model.Parent = stall.itemsFolder
			stall.visuals[slot] = { key = key, model = model }
			local hook = StallService.hooks.onItemModel
			if not transit and hook then
				hook(stall, slot, entry.uid, entry.itemId, model)
			end
		end
	end
	renderPads(stall)
	renderDecor(stall)
	StallService.updateWorldUi(index)
end

function StallService.renderAll(force: boolean?)
	for i in stalls do
		StallService.render(i, force)
	end
end

-- Sign, status bubble, register billboard and public stall attributes.
function StallService.updateWorldUi(index: number)
	local stall = stalls[index]
	local parts = stall.parts
	local model = parts.model
	local data = StallService.ownerData(stall)

	local income = 0
	if data then
		income = Economy.income(data.display, data.items)
	elseif stall.isNpc then
		for _, entry in stall.npcSlots do
			income += Economy.itemIncome(entry.itemId)
		end
	end

	parts.ownerLabel.Text = if stall.owner
		then stall.owner.DisplayName
		elseif stall.isNpc then MapConfig.npcName
		else "For rent"
	parts.incomeLabel.Text = Format.perSecond(income)

	local now = workspace:GetServerTimeNow()
	local locked = model:GetAttribute("Locked") == true
	local lockEnds = model:GetAttribute("LockEndsAt")
	if locked and type(lockEnds) == "number" then
		parts.statusLabel.Text = "🔒 LOCKED " .. Format.timer(lockEnds - now)
		parts.statusLabel.TextColor3 = Color3.fromHex("#FF5A5A")
	else
		parts.statusLabel.Text = ""
	end

	local shield = if data then data.shieldSecondsLeft else 0
	parts.shieldGui.Enabled = shield > 0
	model:SetAttribute("ShieldSeconds", shield)
	model:SetAttribute("IncomePerSecond", income)
	model:SetAttribute("ItemCount", if data then Economy.itemCount(data.items) else 0)

	local register = if data then data.register else 0
	local cap = Economy.registerCap(if data then Economy.income(data.display, data.items) else 0)
	local full = data ~= nil and register >= cap
	model:SetAttribute("RegisterFull", full)
	parts.registerAmount.Text = "💰 " .. Format.coins(register)
	parts.registerFill.Size = UDim2.fromScale(math.clamp(register / cap, 0, 1), 1)
	parts.registerFill.BackgroundColor3 = Color3.fromHex(if full then "#E5484D" else "#FFD93D")
	parts.registerFull.Visible = full
	local gui = parts.register:FindFirstChild("RegisterGui")
	if gui and gui:IsA("BillboardGui") then
		gui.Enabled = data ~= nil
	end
end

-- Floor, cloth canopy and trims (every "StallTint" part) take the owner's colour.
local function setFloorColor(stall: Stall, color: Color3)
	stall.parts.floor.Color = color
	stall.parts.model:SetAttribute("TintColor", color)
	for _, inst in stall.parts.model:GetDescendants() do
		if inst:IsA("BasePart") and CollectionService:HasTag(inst, "StallTint") then
			inst.Color = color
		end
	end
end

function StallService.teleportHome(player: Player)
	local stall = StallService.ofPlayer(player)
	local character = player.Character
	if not stall or not character then
		return
	end
	local spawn = stall.parts.ownerSpawn
	character:PivotTo(spawn.WorldCFrame)
end

-- NPC merchant takes the stall (NpcStallService fills its items).
function StallService.setNpc(index: number)
	local stall = stalls[index]
	assert(stall.owner == nil, "stall has an owner")
	stall.isNpc = true
	stall.npcSlots = {}
	stall.npcEmptiedAt = {}
	stall.inTransit = {}
	local model = stall.parts.model
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("OwnerName", MapConfig.npcName)
	model:SetAttribute("IsNpc", true)
	setFloorColor(stall, Color3.fromHex(MapConfig.npcFloorColor))
	StallService.render(index, true)
end

local rng = Random.new()

function StallService.assign(player: Player)
	if StallService.ofPlayer(player) then
		return
	end
	local chosen: Stall? = nil
	for _, stall in stalls do
		if stall.owner == nil then
			chosen = stall
			break
		end
	end
	assert(chosen, "no free stall (max players must not exceed the stall count)")
	local stall = chosen :: Stall

	-- Evict the NPC instantly. A thief already carrying one of its items keeps going.
	stall.isNpc = false
	stall.npcSlots = {}
	stall.npcEmptiedAt = {}
	stall.inTransit = {}
	stall.owner = player
	stall.decorKey = ""

	local model = stall.parts.model
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("OwnerName", player.DisplayName)
	model:SetAttribute("IsNpc", false)
	model:SetAttribute("RobbedUntil", 0)
	player:SetAttribute("StallIndex", stall.index)
	MapService.dressStall(model, rng)
	MapService.colorSign(model, stall.parts.ownerLabel)
	local palette = MapConfig.ownerPalette
	setFloorColor(stall, Color3.fromHex(palette[rng:NextInteger(1, #palette)]))

	StallService.render(stall.index, true)

	stall.characterConn = player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait()
		if stall.owner == player then
			StallService.teleportHome(player)
		end
	end)
	if player.Character then
		StallService.teleportHome(player)
	end
end

function StallService.release(player: Player)
	local stall = StallService.ofPlayer(player)
	if not stall then
		return
	end
	if stall.characterConn then
		stall.characterConn:Disconnect()
		stall.characterConn = nil
	end
	stall.owner = nil
	stall.inTransit = {}
	stall.decoys = {}
	stall.decorKey = ""
	local model = stall.parts.model
	model:SetAttribute("OwnerUserId", nil)
	model:SetAttribute("OwnerName", nil)
	model:SetAttribute("IsNpc", false)
	model:SetAttribute("RobbedUntil", nil)
	setFloorColor(stall, Color3.fromHex(MapConfig.npcFloorColor))
	StallService.render(stall.index, true)
	local hook = StallService.hooks.onFreed
	if hook then
		hook(stall.index)
	end
end

local function makePrompt(
	name: string,
	kind: string,
	action: string,
	parent: Instance,
	distance: number,
	index: number
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("Kind", kind)
	prompt:SetAttribute("StallIndex", index)
	prompt.Parent = parent
	return prompt
end

function StallService.init()
	for i, parts in MapService.stalls do
		local folder = Instance.new("Folder")
		folder.Name = "Items"
		folder.Parent = parts.model
		stalls[i] = {
			index = i,
			parts = parts,
			owner = nil,
			isNpc = false,
			npcSlots = {},
			npcEmptiedAt = {},
			inTransit = {},
			decoys = {},
			visuals = {},
			itemsFolder = folder,
			decorKey = "",
			collectPrompt = makePrompt(
				"Collect",
				"collect",
				"Collect",
				parts.collectPoint,
				StealConfig.collectDistance,
				i
			),
			lockPrompt = makePrompt("Lock", "lock", "Lock Stall", parts.lockPoint, StealConfig.lockPromptDistance, i),
			characterConn = nil,
		}
		parts.model:SetAttribute("StallIndex", i)
	end

	DataService.onLoaded(function(player)
		StallService.assign(player)
	end)
	DataService.onReleasing(function(player)
		player:SetAttribute("StallIndex", nil)
		StallService.release(player)
	end)
end

function StallService.start()
	StallService.renderAll(true)
end

return StallService
