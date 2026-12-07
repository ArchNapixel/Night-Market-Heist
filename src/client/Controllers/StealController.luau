--!strict
-- Custom ProximityPrompt UI (action, item name in rarity colour, hold ring, tap
-- support), cosmetic prompt hiding (the server still checks everything), the
-- thief carry banner with beam + off-screen arrow, the victim alert, the caught
-- overlay, and camera intruder alerts.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local ChaseConfig = require(ReplicatedStorage.Shared.Config.Chase)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local ProgressRing = require(script.Parent.Parent.Ui.Components.ProgressRing)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local NotifyController = require(script.Parent.NotifyController)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local StealController = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function rootOf(p: Player?): BasePart?
	local character = p and p.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function itemName(itemId: string): string
	local def = Items.byId[itemId]
	return if def then def.name else itemId
end

-- Prompt visibility (cosmetic) ---------------------------------------------

local prompts: { [ProximityPrompt]: boolean } = {}

local function numberAttr(inst: Instance?, name: string): number
	local value = inst and inst:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function shouldShow(prompt: ProximityPrompt): boolean
	local kind = prompt:GetAttribute("Kind")
	local myIndex = player:GetAttribute("StallIndex")
	if kind == "vendor" then
		return true
	elseif kind == "collect" or kind == "lock" then
		return prompt:GetAttribute("StallIndex") == myIndex
	elseif kind == "tackle" then
		return prompt:GetAttribute("HolderUserId") ~= player.UserId
	elseif kind == "tag" then
		return prompt:GetAttribute("ThiefUserId") ~= player.UserId -- anyone but the thief
	elseif kind == "steal" then
		local index = prompt:GetAttribute("StallIndex")
		local stall = if type(index) == "number" then State.stallModel(index) else nil
		if not stall or index == myIndex then
			return false
		end
		local t = now()
		if player:GetAttribute("CarryingItemId") ~= nil then
			return false
		end
		if t < numberAttr(player, "StealCooldownUntil") then
			return false
		end
		if stall:GetAttribute("Locked") == true or State.isFull() then
			return false
		end
		if stall:GetAttribute("IsNpc") == true then
			return t >= numberAttr(player, "NpcCooldownUntil")
		end
		if numberAttr(stall, "OwnerUserId") == 0 then
			return false
		end
		if numberAttr(stall, "ShieldSeconds") > 0 or t < numberAttr(stall, "RobbedUntil") then
			return false
		end
		return numberAttr(stall, "ItemCount") >= StealConfig.minOwnerItems
	end
	return true
end

local function track(inst: Instance)
	if inst:IsA("ProximityPrompt") and inst:GetAttribute("Kind") ~= nil then
		prompts[inst] = true
		inst.Enabled = shouldShow(inst)
	end
end

-- My grab time multiplier against a stall (comeback, revenge). The server checks the same.
local function myMultiplier(stall: Model?): number
	local m = player:GetAttribute("GrabTimeMultiplier")
	local scale = workspace:GetAttribute("GrabTimeScale")
	local multiplier = (if type(m) == "number" then m else 1) * (if type(scale) == "number" then scale else 1)
	local owner = stall and stall:GetAttribute("OwnerUserId")
	if owner and player:GetAttribute("RevengeOn") == owner and now() < numberAttr(player, "RevengeUntil") then
		multiplier *= ChaseConfig.revengeGrabMultiplier
	end
	return multiplier
end

local function refreshPrompts()
	for prompt in prompts do
		if not prompt.Parent then
			prompts[prompt] = nil
			continue
		end
		local show = shouldShow(prompt)
		if prompt.Enabled ~= show then
			prompt.Enabled = show
		end
		local base = prompt:GetAttribute("BaseHold")
		if type(base) == "number" then
			local index = prompt:GetAttribute("StallIndex")
			local hold = base * myMultiplier(if type(index) == "number" then State.stallModel(index) else nil)
			if math.abs(prompt.HoldDuration - hold) > 0.01 then
				prompt.HoldDuration = hold
			end
		end
	end
end

-- Custom prompt UI ---------------------------------------------------------

type PromptUi = { gui: BillboardGui, ring: ProgressRing.Ring, holding: boolean, holdStart: number }
local promptUis: { [ProximityPrompt]: PromptUi } = {}

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return string.gsub(prompt.GamepadKeyCode.Name, "Button", "")
	end
	return prompt.KeyboardKeyCode.Name
end

local function showPrompt(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	local old = promptUis[prompt]
	if old then
		old.gui:Destroy()
	end
	local adornee = prompt.Parent
	if not adornee then
		return
	end
	local kind = prompt:GetAttribute("Kind")
	local gui = Create("BillboardGui", {
		Name = "PromptUi",
		AlwaysOnTop = true,
		Active = true,
		Size = UDim2.fromOffset(250, 72),
		StudsOffsetWorldSpace = Vector3.new(0, if kind == "steal" then 2.5 else 1.5, 0),
		LightInfluence = 0,
		ResetOnSpawn = false,
		Adornee = adornee,
		Parent = playerGui,
	})
	local button = Create("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.colors.panel,
		BackgroundTransparency = Theme.panelTransparency,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	Theme.corner(button)
	Theme.stroke(button, if kind == "steal" or kind == "tag" then Theme.colors.danger else Theme.colors.surface)

	local keyHolder = Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(60, 60),
		Parent = button,
	})
	local ring = ProgressRing.new(Theme.colors.accent, Theme.colors.panel, 0.25)
	ring.frame.Parent = keyHolder
	Create("Frame", {
		Name = "Track",
		BackgroundColor3 = Theme.colors.surface,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		Parent = keyHolder,
	}, { Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	Theme.label({
		Text = keyText(prompt, inputType),
		FontFace = Theme.titleFont,
		TextSize = if inputType == Enum.ProximityPromptInputType.Touch then 15 else 22,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Parent = keyHolder,
	})

	local action = prompt.ActionText
	local object = prompt.ObjectText
	local objectColor = Theme.colors.subtext
	if kind == "steal" then
		local itemId = prompt:GetAttribute("ItemId")
		action = "Steal"
		if type(itemId) == "string" then
			object = itemName(itemId)
			local def = Items.byId[itemId]
			if def then
				objectColor = Theme.rarity(def.rarity)
			end
		end
	end
	Theme.label({
		Text = action,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.body,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(74, 8),
		Size = UDim2.new(1, -80, 0, 26),
		Parent = button,
	})
	Theme.label({
		Text = object,
		FontFace = Theme.titleFont,
		TextColor3 = objectColor,
		TextSize = Theme.text.small,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(74, 36),
		Size = UDim2.new(1, -80, 0, 26),
		Parent = button,
	})

	-- Touch / click support for the custom prompt
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			prompt:InputHoldBegin()
		end
	end)
	button.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			prompt:InputHoldEnd()
		end
	end)

	promptUis[prompt] = { gui = gui, ring = ring, holding = false, holdStart = 0 }
end

local function hidePrompt(prompt: ProximityPrompt)
	local ui = promptUis[prompt]
	if ui then
		ui.gui:Destroy()
		promptUis[prompt] = nil
	end
end

-- Beams, banners, arrow ----------------------------------------------------

local alertRoot: Frame
local carryBanner: Frame
local carryText: TextLabel
local carryBar: Frame
local victimBanner: Frame
local victimText: TextLabel
local arrow: TextLabel
local caughtOverlay: Frame

type Guide = { beam: Beam, a0: Attachment, a1: Attachment }
local carryGuide: Guide? = nil
local victimGuide: Guide? = nil

type CarryInfo = { itemId: string, deadline: number }
type VictimInfo = { itemId: string, thiefUserId: number }
local carrying: CarryInfo? = nil
local victimOf: VictimInfo? = nil

local function makeGuide(fromPart: BasePart, toPart: BasePart, color: Color3): Guide
	local a0 = Instance.new("Attachment")
	a0.Name = "GuideFrom"
	a0.Parent = fromPart
	local a1 = Instance.new("Attachment")
	a1.Name = "GuideTo"
	a1.Parent = toPart
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(color)
	beam.Width0 = Theme.config.worldBeamWidth
	beam.Width1 = Theme.config.worldBeamWidth
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.2)
	beam.Segments = 10
	beam.Parent = fromPart
	return { beam = beam, a0 = a0, a1 = a1 }
end

local function dropGuide(guide: Guide?)
	if guide then
		guide.beam:Destroy()
		guide.a0:Destroy()
		guide.a1:Destroy()
	end
end

local function endCarry()
	carrying = nil
	carryBanner.Visible = false
	arrow.Visible = false
	dropGuide(carryGuide)
	carryGuide = nil
end

local function endVictim()
	victimOf = nil
	victimBanner.Visible = false
	dropGuide(victimGuide)
	victimGuide = nil
	SoundController.stopLoop("alarm")
end

local function myDropZone(): BasePart?
	local stall = State.myStall()
	local zone = stall and stall:FindFirstChild("DropZone", true)
	return if zone and zone:IsA("BasePart") then zone else nil
end

local function showCaught()
	SoundController.play("caught")
	caughtOverlay.Visible = true
	caughtOverlay.BackgroundTransparency = 0.3
	local tween = TweenService:Create(
		caughtOverlay,
		TweenInfo.new(Theme.config.caughtSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ BackgroundTransparency = 1 }
	)
	tween:Play()
	task.delay(Theme.config.caughtSeconds, function()
		caughtOverlay.Visible = false
	end)
end

local function onStealState(payload: Types.StealStatePayload)
	local name = itemName(payload.itemId)
	if payload.role == "thief" then
		if payload.state == "started" then
			SoundController.play("stealGrab")
			carrying = { itemId = payload.itemId, deadline = payload.deadline or (now() + StealConfig.deliverySeconds) }
			carryBanner.Visible = true
			dropGuide(carryGuide)
			local root = rootOf(player)
			local zone = myDropZone()
			if root and zone then
				carryGuide = makeGuide(root, zone, Theme.hex("#FFD93D"))
			end
		else
			endCarry()
			if payload.state == "caught" then
				showCaught()
			elseif payload.state == "delivered" then
				SoundController.play("deliver")
			end
		end
	else
		local thief = Players:GetPlayerByUserId(payload.otherUserId)
		local thiefName = if thief then thief.DisplayName else "Someone"
		if payload.state == "grabbing" then
			SoundController.play("intruder")
			NotifyController.toast("danger", `{thiefName} is grabbing your {name}!`, Theme.emoji("camera"))
		elseif payload.state == "started" then
			victimOf = { itemId = payload.itemId, thiefUserId = payload.otherUserId }
			victimText.Text = `{name} was stolen by {thiefName}! Tag them!`
			victimBanner.Visible = true
			SoundController.startLoop("alarm")
			dropGuide(victimGuide)
			local myRoot = rootOf(player)
			local thiefRoot = rootOf(thief)
			if myRoot and thiefRoot then
				victimGuide = makeGuide(myRoot, thiefRoot, Theme.colors.danger)
			end
		else
			endVictim()
		end
	end
end

local intruderHighlights: { [Player]: { highlight: Highlight, guide: Guide?, token: number } } = {}

local function onIntruder(payload: Types.IntruderPayload)
	local intruder = Players:GetPlayerByUserId(payload.userId)
	if not intruder then
		return
	end
	SoundController.play("intruder")
	NotifyController.toast("warning", `{intruder.DisplayName} entered your stall`, Theme.emoji("camera"))
	local s = State.get()
	if not s or s.upgrades.camera < 2 then
		return
	end
	local character = intruder.Character
	if not character then
		return
	end
	local existing = intruderHighlights[intruder]
	if existing then
		existing.highlight:Destroy()
		dropGuide(existing.guide)
	end
	local highlight = Instance.new("Highlight")
	highlight.FillColor = Theme.colors.warning
	highlight.OutlineColor = Theme.colors.warning
	highlight.FillTransparency = 0.7
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = character
	highlight.Parent = character
	local myRoot, theirRoot = rootOf(player), rootOf(intruder)
	local guide = if myRoot and theirRoot then makeGuide(myRoot, theirRoot, Theme.colors.warning) else nil
	local token = (if existing then existing.token else 0) + 1
	intruderHighlights[intruder] = { highlight = highlight, guide = guide, token = token }
	task.delay(Upgrades.cameraHighlightSeconds, function()
		local entry = intruderHighlights[intruder]
		if entry and entry.token == token then
			entry.highlight:Destroy()
			dropGuide(entry.guide)
			intruderHighlights[intruder] = nil
		end
	end)
end

local function banner(name: string, color: Color3, y: number): (Frame, TextLabel)
	local frame = Create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.fromOffset(600, 64),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = alertRoot,
	})
	Theme.corner(frame)
	Theme.stroke(frame, color:Lerp(Color3.new(1, 1, 1), 0.4))
	local text = Theme.label({
		Name = "Text",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.body,
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -24, 0, 40),
		Parent = frame,
	})
	return frame, text
end

local function buildUi()
	alertRoot = MobileLayout.root("AlertGui", 25)
	carryBanner, carryText = banner("CarryBanner", Theme.hex("#B3202A"), 92)
	local barBack = Create("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
		Position = UDim2.new(0, 12, 1, -16),
		Size = UDim2.new(1, -24, 0, 8),
		Parent = carryBanner,
	})
	carryBar = Create("Frame", {
		BackgroundColor3 = Theme.hex("#FFD93D"),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = barBack,
	})
	victimBanner, victimText = banner("VictimBanner", Theme.colors.danger, 92)
	arrow = Theme.label({
		Name = "OffscreenArrow",
		Text = "➤",
		TextSize = 48,
		TextColor3 = Theme.hex("#FFD93D"),
		TextStrokeTransparency = 0.2,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(60, 60),
		Visible = false,
		Parent = alertRoot,
	})

	local overlayRoot = MobileLayout.root("CaughtGui", 35, true)
	caughtOverlay = Create("Frame", {
		Name = "Caught",
		BackgroundColor3 = Theme.colors.danger,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = overlayRoot,
	})
	-- Red vignette: a transparent centre fading to red edges
	Create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.7),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(0.7, 0.7),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = caughtOverlay,
	})
	Theme.label({
		Text = "Caught! Back to the plaza",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.huge,
		TextStrokeTransparency = 0.2,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(800, 80),
		Parent = caughtOverlay,
	})

	MobileLayout.onChanged(function()
		local w = if MobileLayout.isCompact() then 560 else 600
		carryBanner.Size = UDim2.fromOffset(w, 64)
		victimBanner.Size = UDim2.fromOffset(w, 64)
	end)
end

local function updateArrow(target: BasePart?)
	local camera = workspace.CurrentCamera
	if not target or not camera then
		arrow.Visible = false
		return
	end
	-- WorldToScreenPoint accounts for the top-bar inset, matching this ScreenGui.
	local screen, onScreen = camera:WorldToScreenPoint(target.Position)
	if onScreen then
		arrow.Visible = false
		return
	end
	local gui = alertRoot.Parent :: ScreenGui
	local center = gui.AbsoluteSize / 2
	local dir = Vector2.new(screen.X, screen.Y) - center
	if screen.Z < 0 then
		dir = -dir -- behind the camera
	end
	if dir.Magnitude < 1 then
		dir = Vector2.new(0, -1)
	end
	dir = dir.Unit
	local margin = 60
	local halfW, halfH = center.X - margin, center.Y - margin
	local t =
		math.min(math.abs(halfW / math.max(math.abs(dir.X), 1e-3)), math.abs(halfH / math.max(math.abs(dir.Y), 1e-3)))
	local pos = center + dir * t
	-- convert screen px to root reference px
	local scale = alertRoot.AbsoluteSize.X / math.max(alertRoot.Size.X.Offset, 1)
	arrow.Position = UDim2.fromOffset(pos.X / scale, pos.Y / scale)
	arrow.Rotation = math.deg(math.atan2(dir.Y, dir.X))
	arrow.Visible = true
end

local function update()
	if carrying then
		local left = math.max(0, carrying.deadline - now())
		carryText.Text = `Carrying {itemName(carrying.itemId)}. Get it to your stall! {Format.timer(left)}`
		carryBar.Size = UDim2.fromScale(left / StealConfig.deliverySeconds, 1)
		updateArrow(myDropZone())
		-- Re-attach the beam after a respawn
		if carryGuide and not carryGuide.a0.Parent then
			endCarry()
		end
	end
	if victimOf then
		local thief = Players:GetPlayerByUserId(victimOf.thiefUserId)
		local myRoot, thiefRoot = rootOf(player), rootOf(thief)
		local distance = if myRoot and thiefRoot then (myRoot.Position - thiefRoot.Position).Magnitude else 0
		local thiefName = if thief then thief.DisplayName else "Someone"
		victimText.Text =
			`{itemName(victimOf.itemId)} was stolen by {thiefName}! Tag them! ({math.floor(distance)} studs)`
		-- smoke hides the thief, a decoy sack fools the beam
		local hidden = thief ~= nil
			and (now() < numberAttr(thief, "SmokedUntil") or now() < numberAttr(thief, "DecoyUntil"))
		if victimGuide then
			victimGuide.beam.Enabled = not hidden
		end
		victimBanner.BackgroundTransparency = if math.floor(os.clock() * 3) % 2 == 0 then 0.05 else 0.4
		if myRoot and thiefRoot and (not victimGuide or not victimGuide.a0.Parent or not victimGuide.a1.Parent) then
			dropGuide(victimGuide)
			victimGuide = makeGuide(myRoot, thiefRoot, Theme.colors.danger)
		end
	end
	for prompt, ui in promptUis do
		if ui.holding and prompt.HoldDuration > 0 then
			ui.ring.set((os.clock() - ui.holdStart) / prompt.HoldDuration)
		end
	end
end

function StealController.start()
	buildUi()

	for _, inst in workspace:GetDescendants() do
		track(inst)
	end
	workspace.DescendantAdded:Connect(function(inst)
		if inst:IsA("ProximityPrompt") then
			-- attributes are set before parenting on the server, but be safe
			task.defer(track, inst)
		end
	end)

	ProximityPromptService.PromptShown:Connect(showPrompt)
	ProximityPromptService.PromptHidden:Connect(hidePrompt)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		local ui = promptUis[prompt]
		if ui then
			ui.holding = true
			ui.holdStart = os.clock()
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		local ui = promptUis[prompt]
		if ui then
			ui.holding = false
			ui.ring.set(0)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local ui = promptUis[prompt]
		if ui then
			ui.holding = false
			ui.ring.set(0)
		end
		if prompt:GetAttribute("Kind") == "collect" then
			SoundController.play("coinCollect")
		end
	end)

	Net.re("StealState").OnClientEvent:Connect(onStealState)
	Net.re("IntruderAlert").OnClientEvent:Connect(onIntruder)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		update()
		elapsed += dt
		if elapsed >= 0.25 then
			elapsed = 0
			refreshPrompts()
		end
	end)

	-- Respawn while carrying: the server cancels; drop stale guides.
	player.CharacterAdded:Connect(function()
		endCarry()
		if victimOf then
			dropGuide(victimGuide)
			victimGuide = nil
		end
	end)
end

return StealController
