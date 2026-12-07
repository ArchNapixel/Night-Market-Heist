--!strict
-- Crate shop panel and the crate opening overlay. The server result is known
-- before the animation starts; the animation is cosmetic and skippable.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Button = require(script.Parent.Parent.Ui.Components.Button)
local Panel = require(script.Parent.Parent.Ui.Components.Panel)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local CameraController = require(script.Parent.CameraController)
local ItemModels = require(ReplicatedStorage.Shared.ItemModels)
local NotifyController = require(script.Parent.NotifyController)

type CrateDef = Types.CrateDef

local CrateController = {}

local FULL_MESSAGE = "Backpack full, sell something first"
local CARD_W, CARD_H = 270, 450

type Card = { frame: Frame, box: Frame, buy: TextButton, reason: TextLabel, crate: CrateDef }
local cards: { Card } = {}
local list: UIListLayout
local scroller: ScrollingFrame
local busy = false

local function canBuy(crate: CrateDef): (boolean, string?)
	local s = State.get()
	if not s then
		return false, "Loading..."
	end
	if State.isFull() then
		return false, FULL_MESSAGE
	end
	if s.coins < crate.price then
		return false, "Need " .. Format.coins(crate.price - s.coins) .. " more coins"
	end
	return true, nil
end

local function refreshCards()
	for _, card in cards do
		local ok, reason = canBuy(card.crate)
		Button.setDisabled(card.buy, not ok)
		card.reason.Text = reason or ""
	end
end

local playOpening: (crate: CrateDef, uid: string, itemId: string) -> ()

function CrateController.buy(crate: CrateDef)
	if busy then
		return
	end
	local ok, reason = canBuy(crate)
	if not ok then
		NotifyController.toast("warning", if State.isFull() then FULL_MESSAGE else "Not enough coins")
		SoundController.play("error")
		local _ = reason
		return
	end
	busy = true
	local result = Net.rf("BuyCrate"):InvokeServer(crate.id)
	busy = false
	if type(result) == "table" and result.ok and result.uid and result.itemId then
		Panel.close()
		playOpening(crate, result.uid, result.itemId)
	else
		SoundController.play("error")
		local message = if type(result) == "table" and result.error then result.error else "Couldn't buy that crate"
		NotifyController.toast("warning", message)
	end
end

local function buildCard(crate: CrateDef, order: number): Card
	local color = Theme.hex(crate.color)
	local frame = Theme.panel({
		Name = crate.id,
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		LayoutOrder = order,
		Parent = scroller,
	})
	frame.BackgroundColor3 = Theme.colors.panel:Lerp(color, 0.12)
	local box = Create("Frame", {
		Name = "Crate",
		BackgroundColor3 = color,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(96, 96),
		Parent = frame,
	})
	Theme.corner(box, 12)
	Theme.stroke(box, color:Lerp(Color3.new(1, 1, 1), 0.4), 3)
	Theme.icon("crate", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.75, 0.75),
		Parent = box,
	})
	Theme.label({
		Name = "Name",
		Text = crate.name,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.big,
		Position = UDim2.fromOffset(0, 114),
		Size = UDim2.new(1, 0, 0, 32),
		Parent = frame,
	})
	Theme.label({
		Name = "Price",
		Text = Theme.emoji("coin") .. " " .. Format.coins(crate.price),
		FontFace = Theme.titleFont,
		TextSize = Theme.text.body,
		TextColor3 = Theme.hex("#FFD93D"),
		Position = UDim2.fromOffset(0, 146),
		Size = UDim2.new(1, 0, 0, 26),
		Parent = frame,
	})
	local buy = Button.new({
		name = "Buy",
		text = "Buy & Open",
		size = UDim2.new(1, -24, 0, 54),
		position = UDim2.new(0.5, 0, 0, 178),
		anchor = Vector2.new(0.5, 0),
		parent = frame,
		onClick = function()
			CrateController.buy(crate)
		end,
		onDisabledClick = function()
			NotifyController.toast("warning", if State.isFull() then FULL_MESSAGE else "Not enough coins")
		end,
	})
	local reason = Theme.label({
		Name = "Reason",
		Text = "",
		TextColor3 = Theme.colors.danger,
		TextSize = Theme.text.small,
		Position = UDim2.fromOffset(8, 234),
		Size = UDim2.new(1, -16, 0, 22),
		Parent = frame,
	})

	local odds = Create("Frame", {
		Name = "Odds",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 316),
		Size = UDim2.new(1, -32, 0, 125),
		Visible = false,
		Parent = frame,
	})
	Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = odds })
	for i, rarityId in Rarities.order do
		local bp = crate.odds[rarityId] or 0
		local line = Create("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 24),
			LayoutOrder = i,
			Parent = odds,
		})
		Theme.label({
			Text = rarityId,
			TextColor3 = Theme.rarity(rarityId),
			FontFace = Theme.titleFont,
			TextSize = Theme.text.small,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.6, 1),
			TextTransparency = if bp == 0 then 0.6 else 0,
			Parent = line,
		})
		Theme.label({
			Text = Format.percent(bp),
			TextColor3 = Theme.rarity(rarityId),
			TextSize = Theme.text.small,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromScale(0.6, 0),
			Size = UDim2.fromScale(0.4, 1),
			TextTransparency = if bp == 0 then 0.6 else 0,
			Parent = line,
		})
	end
	local oddsToggle: TextButton
	oddsToggle = Button.new({
		name = "OddsToggle",
		text = "Odds ▾",
		size = UDim2.new(1, -24, 0, 48),
		position = UDim2.new(0.5, 0, 0, 260),
		anchor = Vector2.new(0.5, 0),
		color = Theme.colors.surface,
		textSize = Theme.text.small,
		parent = frame,
		onClick = function()
			odds.Visible = not odds.Visible
			oddsToggle.Text = if odds.Visible then "Odds ▴" else "Odds ▾"
		end,
	})
	return { frame = frame, box = box, buy = buy, reason = reason, crate = crate }
end

-- Opening overlay ----------------------------------------------------------

local overlay: TextButton
local stage: Frame
local skipRequested = false

local function clearStage()
	for _, child in stage:GetChildren() do
		child:Destroy()
	end
end

local function burst(color: Color3, count: number, size: number)
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + math.random() * 0.3
		local distance = 180 + math.random() * 160
		local p = Create("Frame", {
			BackgroundColor3 = color,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(size, size),
			ZIndex = Theme.z.overlay + 2,
			Parent = stage,
		})
		Theme.round(p)
		local tween = TweenService:Create(p, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(angle) * distance, 0.45, math.sin(angle) * distance),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(size * 0.3, size * 0.3),
		})
		tween.Completed:Once(function()
			p:Destroy()
		end)
		tween:Play()
	end
end

local function flash()
	local white = Create("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1),
		ZIndex = Theme.z.overlay + 5,
		Parent = overlay,
	})
	local tween = TweenService:Create(white, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
	tween.Completed:Once(function()
		white:Destroy()
	end)
	tween:Play()
end

local closeOverlay: () -> ()

local function showResult(crate: CrateDef, uid: string, itemId: string)
	clearStage()
	local def = Items.byId[itemId]
	local rarity = Rarities.byId[def.rarity]
	local color = Theme.rarity(def.rarity)
	local fancy = rarity.sortOrder >= Rarities.fancyFromSortOrder

	if def.rarity == "Legendary" then
		-- Legendary column of light
		local column = Create("Frame", {
			Name = "Column",
			BackgroundColor3 = color,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.new(0, 220, 1.2, 0),
			ZIndex = Theme.z.overlay,
			Parent = stage,
		})
		Create("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = column,
		})
		flash()
		SoundController.play("revealLegendary")
	elseif def.rarity == "Epic" then
		SoundController.play("revealEpic")
	else
		SoundController.play("crateReveal")
	end
	burst(color, if fancy then 28 else 14, if fancy then 26 else 16)

	local banner = Create("Frame", {
		Name = "RarityBanner",
		BackgroundColor3 = color,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, -0.2),
		Size = UDim2.fromOffset(420, 56),
		ZIndex = Theme.z.overlay + 3,
		Parent = stage,
	})
	Theme.corner(banner)
	Theme.label({
		Text = string.upper(def.rarity),
		FontFace = Theme.titleFont,
		TextSize = Theme.text.title,
		TextColor3 = Color3.new(0.08, 0.08, 0.15),
		Size = UDim2.fromScale(1, 1),
		ZIndex = Theme.z.overlay + 3,
		Parent = banner,
	})
	TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.1) })
		:Play()

	local name = Theme.label({
		Name = "ItemName",
		Text = def.name,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.huge,
		TextColor3 = color,
		TextStrokeTransparency = 0.3,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.66),
		Size = UDim2.fromOffset(700, 70),
		ZIndex = Theme.z.overlay + 3,
		Parent = stage,
	})
	-- the name stamps onto the screen
	local stamp = Create("UIScale", { Scale = 2.6, Parent = name })
	TweenService:Create(
		stamp,
		TweenInfo.new(Theme.config.crateCinematic.stampSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
	Theme.label({
		Name = "Income",
		Text = Format.perSecond(def.incomePerSecond),
		FontFace = Theme.titleFont,
		TextSize = Theme.text.title,
		TextColor3 = Theme.hex("#FFD93D"),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.74),
		Size = UDim2.fromOffset(400, 40),
		ZIndex = Theme.z.overlay + 3,
		Parent = stage,
	})

	local row = Create("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -40),
		Size = UDim2.fromOffset(720, 60),
		ZIndex = Theme.z.overlay + 3,
		Parent = stage,
	})
	Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	local slot = State.firstEmptySlot()
	if slot then
		Button.new({
			text = "Place on stall",
			size = UDim2.fromOffset(220, 58),
			layoutOrder = 1,
			parent = row,
			onClick = function()
				closeOverlay()
				local target = State.firstEmptySlot() or slot
				local result = Net.rf("PlaceItem"):InvokeServer(uid, target)
				if type(result) == "table" and not result.ok then
					NotifyController.toast("warning", result.error or "Couldn't place that item")
				end
			end,
		})
	end
	Button.new({
		text = "Keep in backpack",
		size = UDim2.fromOffset(220, 58),
		color = Theme.colors.surface,
		layoutOrder = 2,
		parent = row,
		onClick = closeOverlay,
	})
	local again = Button.new({
		text = "Open another",
		size = UDim2.fromOffset(220, 58),
		color = Theme.colors.info,
		layoutOrder = 3,
		parent = row,
		onClick = function()
			closeOverlay()
			CrateController.buy(crate)
		end,
		onDisabledClick = function()
			NotifyController.toast("warning", if State.isFull() then FULL_MESSAGE else "Not enough coins")
		end,
	})
	local s = State.get()
	-- The coin delta may still be in flight; check against the price paid.
	if s and (s.coins < crate.price or State.isFull()) then
		Button.setDisabled(again, true)
	end
	if MobileLayout.isCompact() then
		row.Size = UDim2.new(1, -20, 0, 58)
		for _, child in row:GetChildren() do
			if child:IsA("TextButton") then
				child.Size = UDim2.new(1 / 3, -10, 0, 58)
				child.TextSize = Theme.text.small
			end
		end
	end
end

-- 3D stage: a crate in a ViewportFrame, the camera swoops in, the crate shakes
-- while its glow teases rarity colours, then the lid flies off and the item rises.
local function crateModel(color: Color3): (Model, Part, Part, Part)
	local model = Instance.new("Model")
	local function block(name: string, size: Vector3, cf: CFrame, c: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = c
		p.Material = material
		p.Parent = model
		return p
	end
	local body = block("Body", Vector3.new(4, 3, 4), CFrame.new(0, 1.5, 0), color, Enum.Material.WoodPlanks)
	local lid = block(
		"Lid",
		Vector3.new(4.3, 0.6, 4.3),
		CFrame.new(0, 3.3, 0),
		color:Lerp(Color3.new(0, 0, 0), 0.25),
		Enum.Material.Wood
	)
	local glow =
		block("Glow", Vector3.new(4.5, 3.9, 4.5), CFrame.new(0, 1.95, 0), Color3.new(1, 1, 1), Enum.Material.Neon)
	glow.Transparency = 1
	return model, body, lid, glow
end

local viewport: ViewportFrame? = nil

local function tweenWait(inst: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local tween = TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal)
	tween:Play()
	if not skipRequested then
		task.wait(seconds)
	end
end

closeOverlay = function()
	overlay.Visible = false
	clearStage()
	CameraController.cinematic(false)
	if viewport then
		viewport:Destroy()
		viewport = nil
	end
end

playOpening = function(crate: CrateDef, uid: string, itemId: string)
	skipRequested = false
	clearStage()
	overlay.Visible = true
	CameraController.cinematic(true)
	local cfg = Theme.config.crateCinematic
	local def = Items.byId[itemId]
	local rarityColor = Theme.rarity(def.rarity)
	local legendary = def.rarity == "Legendary"

	if viewport then
		viewport:Destroy()
	end
	local vp = Create("ViewportFrame", {
		Name = "CrateStage",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.7, 0.75),
		Ambient = Color3.fromRGB(120, 110, 150),
		LightColor = Color3.fromRGB(255, 220, 180),
		LightDirection = Vector3.new(-1, -2, -1),
		ZIndex = Theme.z.overlay + 1,
		Parent = overlay,
	})
	viewport = vp
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = vp
	vp.CurrentCamera = camera
	local model, body, lid, glow = crateModel(Theme.hex(crate.color))
	model.Parent = vp
	Theme.label({
		Name = "Hint",
		Text = "Tap to skip",
		TextColor3 = Theme.colors.subtext,
		TextSize = Theme.text.small,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(300, 24),
		ZIndex = Theme.z.overlay + 1,
		Parent = stage,
	})

	task.spawn(function()
		local focus = Vector3.new(0, 1.8, 0)
		-- 1. camera swoops from high and wide to a close-up
		camera.CFrame = CFrame.lookAt(Vector3.new(14, 14, 18), focus)
		tweenWait(camera, cfg.swoopSeconds, { CFrame = CFrame.lookAt(Vector3.new(4, 4, 9), focus) })

		-- 2. shake builds while the glow teases rarity colours, pausing longer on the real one
		local teases: { Color3 } = { Color3.new(1, 1, 1) }
		for i = 1, cfg.teaseSteps do
			table.insert(teases, Theme.rarity(Rarities.order[(i - 1) % #Rarities.order + 1]))
		end
		local sort = Rarities.byId[def.rarity].sortOrder
		if sort < Rarities.fancyFromSortOrder and math.random() < cfg.nearMissChance then
			table.insert(teases, Theme.rarity("Epic")) -- near miss (cosmetic only)
			table.insert(teases, Theme.rarity(if math.random() < 0.5 then "Legendary" else "Epic"))
		end
		table.insert(teases, rarityColor)
		local start = os.clock()
		local total = Theme.config.crateShakeSeconds + cfg.finalPause
		local step = 0
		local nextSound = 0
		local pitch = 1
		while os.clock() - start < total and not skipRequested do
			local t = (os.clock() - start) / total
			local index = math.min(#teases, 1 + math.floor((t ^ 0.7) * #teases))
			if index ~= step then
				step = index
				glow.Color = teases[index]
			end
			glow.Transparency = 0.85 - 0.45 * t
			local wobble = math.sin(os.clock() * 45) * (2 + 10 * t)
			body.CFrame = CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(wobble))
			lid.CFrame = body.CFrame * CFrame.new(0, 1.8, 0)
			glow.CFrame = body.CFrame * CFrame.new(0, 0.45, 0)
			if os.clock() - start >= nextSound then
				SoundController.play("crateShake", pitch)
				pitch += 0.15
				nextSound += total / 5
			end
			task.wait()
		end
		if not overlay.Visible then
			return
		end

		-- 3. Legendary: the screen goes dark, a heartbeat, then a golden explosion
		if legendary and not skipRequested then
			local dark = Create("Frame", {
				BackgroundColor3 = Color3.new(0, 0, 0),
				Size = UDim2.fromScale(1, 1),
				ZIndex = Theme.z.overlay + 6,
				Parent = overlay,
			})
			SoundController.play("heartbeat")
			task.wait(cfg.darkSeconds)
			dark:Destroy()
		end

		-- 4. burst: lid flies off, the item rises in a beam of its rarity colour and spins
		SoundController.play("lidPop")
		glow.Transparency = 1
		TweenService:Create(lid, TweenInfo.new(cfg.lidSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(3, 9, -4) * CFrame.Angles(math.rad(120), math.rad(40), 0),
			Transparency = 1,
		}):Play()
		local beam = Instance.new("Part")
		beam.Anchored = true
		beam.Shape = Enum.PartType.Cylinder
		beam.Material = Enum.Material.Neon
		beam.Color = rarityColor
		beam.Transparency = 0.5
		beam.Size = Vector3.new(20, 2.6, 2.6)
		beam.CFrame = CFrame.new(0, 12, 0) * CFrame.Angles(0, 0, math.rad(90))
		beam.Parent = vp
		local item = ItemModels.build(itemId, { visual = true })
		item.Parent = vp
		local rise = 0
		local spinStart = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function(dt: number)
			if not item.Parent then
				conn:Disconnect()
				return
			end
			rise = math.min(1, rise + dt / cfg.riseSeconds)
			local spin = (os.clock() - spinStart) * math.rad(90)
			item:PivotTo(CFrame.new(0, 2.5 + 2.5 * rise, 0) * CFrame.Angles(0, spin, 0))
			if legendary then
				-- the camera orbits the item
				local a = math.rad(cfg.orbitSpeed) * (os.clock() - spinStart)
				camera.CFrame = CFrame.lookAt(Vector3.new(math.sin(a) * 9, 6, math.cos(a) * 9), Vector3.new(0, 5, 0))
			end
		end)
		if not legendary then
			TweenService:Create(camera, TweenInfo.new(cfg.riseSeconds), {
				CFrame = CFrame.lookAt(Vector3.new(4, 6, 10), Vector3.new(0, 4.5, 0)),
			}):Play()
		end
		showResult(crate, uid, itemId)
	end)
end

-- Affordable crate cards rattle now and then while the shop is open.
local function rattleCards()
	local cfg = Theme.config
	local t = os.clock() % cfg.crateRattleEvery
	local shaking = t < cfg.crateRattleSeconds
	for i, card in cards do
		local ok = Panel.isOpen("CrateShop") and canBuy(card.crate)
		card.box.Rotation = if ok and shaking then math.sin(os.clock() * 50 + i) * cfg.crateRattleDegrees else 0
	end
end

function CrateController.isOpening(): boolean
	return overlay.Visible
end

function CrateController.start()
	local panel = Panel.new("CrateShop", "Crate Shop", Vector2.new(3 * CARD_W + 4 * 16, CARD_H + 100))
	scroller = Create("ScrollingFrame", {
		Name = "Cards",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.XY,
		ScrollBarThickness = 6,
		Parent = panel.content,
	})
	list = Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 16),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroller,
	})
	Create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = scroller })
	for i, crate in Crates.list do
		table.insert(cards, buildCard(crate, i))
	end
	MobileLayout.onChanged(function()
		local compact = MobileLayout.isCompact()
		list.FillDirection = if compact then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		for _, card in cards do
			card.frame.Size = if compact then UDim2.new(1, -12, 0, CARD_H) else UDim2.fromOffset(CARD_W, CARD_H)
		end
	end)
	panel.onOpen = refreshCards
	State.onChange(refreshCards)
	RunService.Heartbeat:Connect(rattleCards)

	local root = MobileLayout.root("OverlayGui", 30, true)
	overlay = Create("TextButton", {
		Name = "CrateOverlay",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.colors.dim,
		BackgroundTransparency = 0.25,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = Theme.z.overlay,
		Parent = root,
	})
	stage = Create("Frame", {
		Name = "Stage",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Theme.z.overlay,
		Parent = overlay,
	})
	overlay.Activated:Connect(function()
		skipRequested = true
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("Kind") == "vendor" then
			Panel.open("CrateShop")
		end
	end)
end

return CrateController
