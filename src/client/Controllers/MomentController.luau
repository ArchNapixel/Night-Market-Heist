--!strict
-- World effects for the big moments (cosmetic, every client):
--  * grab escalation by rarity: Epic+ items shake and spark; a Legendary's beam
--    turns red, a vault hum builds, the thief's screen edges darken, the owner
--    hears a rising alarm, and the beam shatters when the grab succeeds
--  * delivery: coin burst, shockwave ring, the item flying onto its pedestal,
--    confetti for Epic+, and for a Legendary a flash for everyone and a firework
--  * catch: motion lines, the item arcing home, the poof, dizzy stars, slow-mo
--  * a Legendary crate pull: a gold beam over the vendor booth for everyone
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Anims = require(ReplicatedStorage.Shared.Config.Animations)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local ItemModels = require(ReplicatedStorage.Shared.ItemModels)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local CameraController = require(script.Parent.CameraController)
local AnimationController = require(script.Parent.AnimationController)
local WorldController = require(script.Parent.WorldController)

local MomentController = {}

local localPlayer = Players.LocalPlayer

local function now(): number
	return workspace:GetServerTimeNow()
end

local function anchoredPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = workspace
	return p
end

-- A one-off particle burst at a position.
local function burst(position: Vector3, color: Color3, count: number, props: { [string]: any }?)
	local holder = anchoredPart({ Name = "Burst", Transparency = 1, Size = Vector3.one, Position = position })
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new(0.4, 0)
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Acceleration = Vector3.new(0, -25, 0)
	e.Enabled = false
	if props then
		for key, value in props do
			(e :: any)[key] = value
		end
	end
	e.Parent = holder
	e:Emit(count)
	task.delay(2, function()
		holder:Destroy()
	end)
end

-- Full-screen flash (white by default).
local flashFrame: Frame
local function flash(seconds: number, color: Color3?)
	flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flashFrame.BackgroundTransparency = 0
	flashFrame.Visible = true
	local tween = TweenService:Create(flashFrame, TweenInfo.new(seconds), { BackgroundTransparency = 1 })
	tween.Completed:Once(function()
		flashFrame.Visible = false
	end)
	tween:Play()
end

local function stallModel(index: number?): Model?
	return if index then State.stallModel(index) else nil
end

local function pad(stall: Model, slot: number?): BasePart?
	local name = if slot then "Slot_" .. slot else "DropZone"
	local p = stall:FindFirstChild(name, true)
	return if p and p:IsA("BasePart") then p else nil
end

-- A visual copy of an item travelling along an arc, then gone (the real one is already there).
local function flyItem(itemId: string, from: Vector3, to: Vector3, seconds: number, height: number)
	if not Items.byId[itemId] then
		return
	end
	local model = ItemModels.build(itemId, { visual = true })
	model.Name = "FlyingItem"
	model:PivotTo(CFrame.new(from))
	model.Parent = workspace
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.min((os.clock() - start) / seconds, 1)
		local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * height, 0)
		model:PivotTo(CFrame.new(p) * CFrame.Angles(0, a * math.pi * 4, 0))
		if a >= 1 then
			conn:Disconnect()
			model:Destroy()
		end
	end)
end

-- Grab escalation ---------------------------------------------------------------

type GrabFx = {
	player: Player,
	rarity: string,
	item: Model?,
	sparks: ParticleEmitter?,
	beam: Beam?,
	beamColor: ColorSequence?,
	hum: Sound?,
	alarm: Sound?,
}

local grabFx: { [Player]: GrabFx } = {}
local vignette: Frame

local function itemModel(player: Player): Model?
	local stall = stallModel(player:GetAttribute("GrabStall") :: number?)
	local slot = player:GetAttribute("GrabSlot")
	local folder = stall and stall:FindFirstChild("Items")
	if not folder then
		return nil
	end
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Slot") == slot then
			return child
		end
	end
	return nil
end

local function progress(player: Player): number
	local started = player:GetAttribute("GrabStartedAt")
	local seconds = player:GetAttribute("GrabSeconds")
	if type(started) ~= "number" or type(seconds) ~= "number" or seconds <= 0 then
		return 0
	end
	return math.clamp((now() - started) / seconds, 0, 1)
end

local function endGrabFx(fx: GrabFx)
	grabFx[fx.player] = nil
	if fx.item and fx.item.Parent then
		fx.item:SetAttribute("Shake", nil)
	end
	if fx.sparks then
		fx.sparks:Destroy()
	end
	if fx.beam and fx.beamColor then
		fx.beam.Color = fx.beamColor
	end
	if fx.hum then
		fx.hum:Destroy()
	end
	if fx.alarm then
		fx.alarm:Destroy()
	end
	if fx.player == localPlayer then
		vignette.Visible = false
	end
end

local function characterRoot(player: Player?): BasePart?
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Non-verbal voice reaction from a character, heard where they are.
local function voice(player: Player?, key: string)
	local root = characterRoot(player)
	if root then
		SoundController.playAt(key, root)
	end
end

local function startGrabFx(player: Player, rarity: string)
	local old = grabFx[player]
	if old then
		endGrabFx(old)
	end
	voice(player, "voiceGrunt")
	local fx: GrabFx = { player = player, rarity = rarity }
	grabFx[player] = fx
	local sort = Rarities.byId[rarity] and Rarities.byId[rarity].sortOrder or 1
	local item = itemModel(player)
	fx.item = item
	local root = item and item.PrimaryPart
	if not item or not root then
		return
	end
	if sort >= Rarities.fancyFromSortOrder then
		-- The item fights back: shakes (WorldController) and sparks
		item:SetAttribute("Shake", 0.05)
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "GrabSparks"
		sparks.Color = ColorSequence.new(Theme.rarity(rarity))
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.2, 0)
		sparks.Speed = NumberRange.new(6, 12)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Lifetime = NumberRange.new(0.2, 0.4)
		sparks.Rate = 25
		sparks.Parent = root
		fx.sparks = sparks
	end
	if rarity == "Legendary" then
		local beam = root:FindFirstChild("LightBeam")
		if beam and beam:IsA("Beam") then
			fx.beam = beam
			fx.beamColor = beam.Color
			beam.Color = ColorSequence.new(Theme.colors.danger)
		end
		fx.hum = SoundController.loopAt("vaultHum", root)
		-- The owner hears a rising alarm if they're online and in range
		local stall = item.Parent and item.Parent.Parent
		local ownerId = stall and stall:GetAttribute("OwnerUserId")
		local myRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if
			ownerId == localPlayer.UserId
			and myRoot
			and myRoot:IsA("BasePart")
			and (myRoot.Position - root.Position).Magnitude <= Anims.legendaryAlarmRange
		then
			fx.alarm = SoundController.loopAt("risingAlarm", myRoot)
		end
	end
end

local function updateGrabFx()
	for player, fx in grabFx do
		local p = progress(player)
		if fx.item and fx.item.Parent and Rarities.byId[fx.rarity].sortOrder >= Rarities.fancyFromSortOrder then
			fx.item:SetAttribute("Shake", 0.03 + 0.12 * p)
		end
		if fx.hum then
			fx.hum.PlaybackSpeed = 0.7 + 0.8 * p
			fx.hum.Volume = 0.2 + 0.6 * p
		end
		if fx.alarm then
			fx.alarm.PlaybackSpeed = 0.8 + 0.7 * p
		end
		if player == localPlayer and fx.rarity == "Legendary" then
			vignette.Visible = true
			vignette.BackgroundTransparency = 1 - Anims.legendaryVignette * p
		end
	end
end

local function onGrabChanged(player: Player)
	local rarity = player:GetAttribute("GrabRarity")
	local fx = grabFx[player]
	if type(rarity) == "string" and type(player:GetAttribute("GrabStartedAt")) == "number" then
		if not fx or fx.rarity ~= rarity then
			startGrabFx(player, rarity)
		end
		return
	end
	if not fx then
		return
	end
	local item = fx.item
	endGrabFx(fx)
	task.delay(Anims.grabResultWindow, function()
		if player:GetAttribute("CarryingItemId") == nil then
			return
		end
		if player == localPlayer then
			SoundController.play("stealGrab")
			SoundController.play("stingerGrab")
		end
		-- At 100% a Legendary's beam shatters with a flash
		local root = item and item.PrimaryPart
		if fx.rarity == "Legendary" and root then
			burst(root.Position + Vector3.new(0, 3, 0), Theme.rarity("Legendary"), 60, {
				Size = NumberSequence.new(0.5, 0),
				Speed = NumberRange.new(15, 30),
			})
			SoundController.playAt("beamShatter", root.Position)
			if player == localPlayer then
				flash(0.4)
			end
		end
	end)
end

-- Delivery ----------------------------------------------------------------------

local function shockwave(position: Vector3, color: Color3)
	local ring = anchoredPart({
		Name = "Shockwave",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 2, 2),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = 0.2,
	})
	local tween = TweenService:Create(
		ring,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.2, 18, 18), Transparency = 1 }
	)
	tween.Completed:Once(function()
		ring:Destroy()
	end)
	tween:Play()
end

local function onDeliver(m: Types.MomentPayload)
	local stall = stallModel(m.stallIndex)
	local itemId = m.itemId
	local def = itemId and Items.byId[itemId]
	if not stall or not itemId or not def then
		return
	end
	local zone = pad(stall, nil)
	local ground = if zone then zone.Position else (m.position or Vector3.zero)
	local color = Theme.rarity(def.rarity)
	local thief = Players:GetPlayerByUserId(m.userId)
	local involved = thief == localPlayer or m.otherUserId == localPlayer.UserId
	if involved then
		SoundController.play("stingerDeliver")
	end
	task.delay(Anims.slamSeconds * 0.65, function()
		-- the slam lands
		burst(ground + Vector3.new(0, 1, 0), Theme.hex("#FFD93D"), 40)
		shockwave(ground + Vector3.new(0, 0.3, 0), color)
		SoundController.playAt("slam", ground)
		if involved then
			CameraController.shake("slam")
		end
		local target = pad(stall, m.slot)
		local to = if target then target.Position + Vector3.new(0, target.Size.Y / 2, 0) else ground
		flyItem(itemId, ground + Vector3.new(0, 2, 0), to, 0.5, 4)
		if Rarities.byId[def.rarity].sortOrder >= Rarities.fancyFromSortOrder then
			SoundController.playAt("confetti", ground)
			for _, hex in { "#FF3CAC", "#2EC5FF", "#FFD93D", "#39FF14" } do
				burst(ground + Vector3.new(0, 4, 0), Theme.hex(hex), 20, {
					Size = NumberSequence.new(0.3),
					Acceleration = Vector3.new(0, -8, 0),
					RotSpeed = NumberRange.new(-300, 300),
					Lifetime = NumberRange.new(1.5, 2.5),
				})
			end
		end
		if def.rarity == "Legendary" then
			flash(0.6) -- server-wide camera flash
			CameraController.shake("legendary")
			WorldController.launchFirework(stall:GetPivot().Position, color)
		end
	end)
end

-- Catch ---------------------------------------------------------------------------

local function motionLines(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local lines: { Instance } = {}
	for _, y in { -1, 0, 1 } do
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(-0.6, y, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0.6, y, 0)
		a1.Parent = root
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Lifetime = 0.25
		trail.WidthScale = NumberSequence.new(0.3, 0)
		trail.Parent = root
		table.insert(lines, a0)
		table.insert(lines, a1)
		table.insert(lines, trail)
	end
	task.delay(Anims.tackleSeconds + 0.3, function()
		for _, inst in lines do
			inst:Destroy()
		end
	end)
end

local function dizzyStars(player: Player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "DizzyStars"
	gui.Size = UDim2.fromScale(3, 1)
	gui.StudsOffset = Vector3.new(0, 1.6, 0)
	gui.LightInfluence = 0
	gui.Parent = head
	local label = Theme.label({ Text = "⭐ ✨ ⭐", TextScaled = true, Size = UDim2.fromScale(1, 1), Parent = gui })
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		label.Rotation = math.sin((os.clock() - start) * 8) * 20
	end)
	task.delay(Anims.dizzySeconds, function()
		conn:Disconnect()
		gui:Destroy()
	end)
end

local function onCatch(m: Types.MomentPayload)
	local thief = Players:GetPlayerByUserId(m.userId)
	local catcher = if m.otherUserId then Players:GetPlayerByUserId(m.otherUserId) else nil
	local involved = thief == localPlayer or catcher == localPlayer
	voice(catcher, "voiceHey")
	voice(thief, "voiceGasp")
	if involved then
		SoundController.play("stingerCatch")
	end
	if catcher and catcher.Character then
		motionLines(catcher.Character)
		local root = catcher.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			SoundController.playAt("whoosh", root)
		end
	end
	if involved then
		-- slow-mo feel for the two of them: FOV pulls in, sound pitches down, white flash
		CameraController.shake("tackle")
		CameraController.slowMo(Anims.slowMoSeconds)
		SoundController.setTimeScale(0.6)
		flash(0.35)
		task.delay(Anims.slowMoSeconds, function()
			SoundController.setTimeScale(1)
		end)
	end
	-- The item pops out and arcs back to its pedestal
	local stall = stallModel(m.stallIndex)
	local from = m.position
	if stall and from and m.itemId then
		local target = pad(stall, m.slot)
		if target then
			flyItem(
				m.itemId,
				from + Vector3.new(0, 4, 0),
				target.Position + Vector3.new(0, 1, 0),
				Anims.itemFlySeconds,
				12
			)
		end
	end
	-- Poof, then the thief reappears at the plaza, dizzy
	task.delay(StealConfig.caughtFreezeSeconds, function()
		if from then
			burst(from + Vector3.new(0, 2, 0), Color3.fromRGB(200, 200, 210), 40, {
				Size = NumberSequence.new(1.5, 3),
				Speed = NumberRange.new(2, 5),
				Transparency = NumberSequence.new(0.2, 1),
				Acceleration = Vector3.new(0, 2, 0),
				LightEmission = 0,
				Lifetime = NumberRange.new(Anims.poofSeconds),
			})
			SoundController.playAt("poof", from)
		end
		if thief then
			task.wait(0.1)
			dizzyStars(thief)
			AnimationController.dizzy(thief)
		end
	end)
end

-- Legendary crate pull: a gold beam over the vendor booth -----------------------

local function onLegendaryPull()
	SoundController.play("stingerLegendary")
	local vendor = CollectionService:GetTagged("CrateVendor")[1]
	if not vendor or not vendor:IsA("BasePart") then
		return
	end
	local color = Theme.rarity("Legendary")
	local beam = anchoredPart({
		Name = "LegendaryBeam",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(300, 3, 3),
		CFrame = CFrame.new(vendor.Position + Vector3.new(0, 150, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = 0.3,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 40
	light.Brightness = 3
	light.Parent = beam
	local tween = TweenService:Create(beam, TweenInfo.new(6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Size = Vector3.new(300, 0.5, 0.5),
	})
	tween.Completed:Once(function()
		beam:Destroy()
	end)
	tween:Play()
end

local function onMoment(m: Types.MomentPayload)
	if m.kind == "deliver" then
		onDeliver(m)
	elseif m.kind == "catch" then
		onCatch(m)
	elseif m.kind == "legendaryPull" then
		onLegendaryPull()
	elseif m.kind == "npcCaught" and m.position then
		burst(m.position + Vector3.new(0, 2, 0), Color3.fromRGB(200, 200, 210), 40, {
			Size = NumberSequence.new(1.5, 3),
			Speed = NumberRange.new(2, 5),
			Transparency = NumberSequence.new(0.2, 1),
			Acceleration = Vector3.new(0, 2, 0),
			LightEmission = 0,
			Lifetime = NumberRange.new(Anims.poofSeconds),
		})
		SoundController.playAt("poof", m.position)
		if m.userId == localPlayer.UserId then
			SoundController.play("stingerCatch")
			CameraController.shake("tackle")
		end
	end
end

local function watchPlayer(player: Player)
	for _, attr in { "GrabRarity", "GrabStartedAt" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			onGrabChanged(player)
		end)
	end
end

function MomentController.start()
	local root = MobileLayout.root("MomentGui", 34, true)
	flashFrame = Create("Frame", {
		Name = "Flash",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = root,
	})
	vignette = Create("Frame", {
		Name = "Vignette",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = root,
	})
	Create("UIGradient", { -- dark edges, clear centre
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 0.8),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(0.75, 0.8),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = vignette,
	})
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		local fx = grabFx[player]
		if fx then
			endGrabFx(fx)
		end
	end)
	Net.re("Moment").OnClientEvent:Connect(onMoment)
	RunService.Heartbeat:Connect(updateGrabFx)
end

return MomentController
