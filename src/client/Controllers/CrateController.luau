--!strict
-- Crate shop panel and the crate opening overlay. The server result is known
-- before the animation starts; the animation is cosmetic and skippable.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local NotifyController = require(script.Parent.NotifyController)

type CrateDef = Types.CrateDef

local CrateController = {}

local FULL_MESSAGE = "Backpack full, sell something first"
local CARD_W, CARD_H = 270, 450

type Card = { frame: Frame, buy: TextButton, reason: TextLabel, crate: CrateDef }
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
	Theme.label({ Text = "📦", TextSize = 52, Size = UDim2.fromScale(1, 1), Parent = box })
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
		Text = "🪙 " .. Format.coins(crate.price),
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
		color = Theme.colors.border,
		textSize = Theme.text.small,
		parent = frame,
		onClick = function()
			odds.Visible = not odds.Visible
			oddsToggle.Text = if odds.Visible then "Odds ▴" else "Odds ▾"
		end,
	})
	return { frame = frame, buy = buy, reason = reason, crate = crate }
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

local function closeOverlay()
	overlay.Visible = false
	clearStage()
end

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
	TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.25) })
		:Play()

	local name = Theme.label({
		Name = "ItemName",
		Text = def.name,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.huge,
		TextColor3 = color,
		TextStrokeTransparency = 0.3,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(700, 70),
		ZIndex = Theme.z.overlay + 3,
		TextTransparency = 1,
		Parent = stage,
	})
	TweenService:Create(name, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	Theme.label({
		Name = "Income",
		Text = Format.perSecond(def.incomePerSecond),
		FontFace = Theme.titleFont,
		TextSize = Theme.text.title,
		TextColor3 = Theme.hex("#FFD93D"),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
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
		color = Theme.colors.border,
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

playOpening = function(crate: CrateDef, uid: string, itemId: string)
	skipRequested = false
	clearStage()
	overlay.Visible = true
	local color = Theme.hex(crate.color)
	local box = Create("Frame", {
		Name = "CrateBox",
		BackgroundColor3 = color,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(180, 180),
		ZIndex = Theme.z.overlay + 1,
		Parent = stage,
	})
	Theme.corner(box, 16)
	Theme.stroke(box, color:Lerp(Color3.new(1, 1, 1), 0.5), 4)
	Theme.label({
		Text = "📦",
		TextSize = 100,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Theme.z.overlay + 1,
		Parent = box,
	})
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
		local duration = Theme.config.crateShakeSeconds
		local start = os.clock()
		local nextSound = 0
		local pitch = 1
		while os.clock() - start < duration and not skipRequested do
			local t = (os.clock() - start) / duration
			box.Rotation = math.sin(os.clock() * 40) * (4 + 10 * t)
			box.Position = UDim2.new(0.5, math.random(-4, 4) * t, 0.45, math.random(-4, 4) * t)
			if os.clock() - start >= nextSound then
				SoundController.play("crateShake", pitch)
				pitch += 0.15
				nextSound += duration / 4
			end
			task.wait()
		end
		if not overlay.Visible then
			return
		end
		showResult(crate, uid, itemId)
	end)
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
