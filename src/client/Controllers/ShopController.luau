--!strict
-- Upgrades panel: one row per upgrade with icon, level, what the next level
-- does in plain words, price and an Upgrade button (or "Max level"), then the
-- thief and owner tools with a Buy button each.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Chase = require(ReplicatedStorage.Shared.Config.Chase)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Button = require(script.Parent.Parent.Ui.Components.Button)
local Panel = require(script.Parent.Parent.Ui.Components.Panel)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local NotifyController = require(script.Parent.NotifyController)

local ShopController = {}

type Row = { level: TextLabel, nextText: TextLabel, price: TextLabel, button: TextButton }
local rows: { [string]: Row } = {}
local toolRows: { [string]: Row } = {}
local busy = false

local function levelText(id: string, level: number): string
	if id == "slots" then
		return `{level}/{Upgrades.maxSlots} slots`
	end
	if level == 0 then
		return "Not owned"
	end
	return "Level " .. level
end

local function refresh()
	local s = State.get()
	if not s then
		return
	end
	for id, row in toolRows do
		local def = Chase.tools[id]
		local count = s.tools[id] or 0
		row.level.Text = `Carrying {count}/{Chase.toolMax}`
		row.nextText.Text = def.text .. (if def.side == "thief" then "  (thief tool)" else "  (owner tool)")
		row.price.Text = Theme.emoji("coin") .. " " .. Format.coins(def.price)
		Button.setDisabled(row.button, count >= Chase.toolMax or s.coins < def.price)
	end
	for _, id in Upgrades.order do
		local row = rows[id]
		local def = Upgrades.byId[id]
		local current = s.upgrades[id]
		local nextDef = def.levels[current + 1]
		row.level.Text = levelText(id, current)
		if current >= def.maxLevel or not nextDef then
			row.nextText.Text = "Fully upgraded"
			row.price.Text = ""
			row.button.Text = "Max level"
			Button.setDisabled(row.button, true)
		else
			row.nextText.Text = "Next: " .. nextDef.text
			row.price.Text = Theme.emoji("coin") .. " " .. Format.coins(nextDef.cost)
			row.button.Text = "Upgrade"
			Button.setDisabled(row.button, s.coins < nextDef.cost)
		end
	end
end

local function buy(id: string)
	if busy then
		return
	end
	busy = true
	local result = Net.rf("BuyUpgrade"):InvokeServer(id)
	busy = false
	if type(result) == "table" and result.ok then
		SoundController.play("purchase")
	else
		SoundController.play("error")
		NotifyController.toast(
			"warning",
			if type(result) == "table" and result.error then result.error else "Couldn't upgrade"
		)
	end
end

local function buyTool(id: string)
	if busy then
		return
	end
	busy = true
	local result = Net.rf("BuyTool"):InvokeServer(id)
	busy = false
	if type(result) == "table" and result.ok then
		SoundController.play("purchase")
	else
		SoundController.play("error")
		NotifyController.toast(
			"warning",
			if type(result) == "table" and result.error then result.error else "Couldn't buy that"
		)
	end
end

function ShopController.start()
	local panel = Panel.new("Upgrades", "Upgrades", Vector2.new(820, 520))
	local scroller = Create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = panel.content,
	})
	Create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroller })

	local function newRow(
		order: number,
		title: string,
		makeIcon: (Frame) -> (),
		buttonText: string,
		onClick: () -> (),
		onDisabledClick: () -> ()
	): Row
		local frame = Create("Frame", {
			Name = title,
			BackgroundColor3 = Theme.colors.surface,
			BackgroundTransparency = 0.4,
			Size = UDim2.new(1, -8, 0, 96),
			LayoutOrder = order,
			Parent = scroller,
		})
		Theme.corner(frame, 8)
		makeIcon(frame)
		Theme.label({
			Text = title,
			FontFace = Theme.titleFont,
			TextSize = Theme.text.big,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(76, 8),
			Size = UDim2.new(0.4, 0, 0, 30),
			Parent = frame,
		})
		local level = Theme.label({
			Text = "",
			TextColor3 = Theme.colors.accent,
			FontFace = Theme.titleFont,
			TextSize = Theme.text.small,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.new(0.4, 80, 0, 12),
			Size = UDim2.new(0.25, 0, 0, 24),
			Parent = frame,
		})
		local nextText = Theme.label({
			Text = "",
			TextColor3 = Theme.colors.subtext,
			TextSize = Theme.text.small,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(76, 42),
			Size = UDim2.new(1, -290, 0, 48),
			Parent = frame,
		})
		local price = Theme.label({
			Text = "",
			TextColor3 = Theme.hex("#FFD93D"),
			FontFace = Theme.titleFont,
			TextSize = Theme.text.body,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 6),
			Size = UDim2.fromOffset(190, 26),
			Parent = frame,
		})
		local button = Button.new({
			text = buttonText,
			size = UDim2.fromOffset(190, 52),
			position = UDim2.new(1, -12, 1, -8),
			anchor = Vector2.new(1, 1),
			parent = frame,
			onClick = onClick,
			onDisabledClick = onDisabledClick,
		})
		return { level = level, nextText = nextText, price = price, button = button }
	end

	for i, id in Upgrades.order do
		local def = Upgrades.byId[id]
		rows[id] = newRow(
			i,
			def.name,
			function(frame)
				Theme.icon(def.icon, {
					Position = UDim2.fromOffset(14, 22),
					Size = UDim2.fromOffset(48, 52),
					Parent = frame,
				})
			end,
			"Upgrade",
			function()
				buy(id)
			end,
			function()
				local s = State.get()
				if s and s.upgrades[id] >= def.maxLevel then
					NotifyController.toast("info", def.name .. " is at max level")
				else
					NotifyController.toast("warning", "Not enough coins")
				end
			end
		)
	end

	-- Thief and owner tools (single use, saved)
	Theme.label({
		Text = "Tools",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -8, 0, 36),
		LayoutOrder = 100,
		Parent = scroller,
	})
	for i, id in Chase.toolOrder do
		local def = Chase.tools[id]
		toolRows[id] = newRow(
			100 + i,
			def.name,
			function(frame)
				Theme.label({
					Text = def.icon,
					TextScaled = true,
					Position = UDim2.fromOffset(14, 22),
					Size = UDim2.fromOffset(48, 52),
					Parent = frame,
				})
			end,
			"Buy",
			function()
				buyTool(id)
			end,
			function()
				local s = State.get()
				if s and (s.tools[id] or 0) >= Chase.toolMax then
					NotifyController.toast("info", `You can carry {Chase.toolMax} at most`)
				else
					NotifyController.toast("warning", "Not enough coins")
				end
			end
		)
	end

	MobileLayout.onChanged(function()
		local compact = MobileLayout.isCompact()
		local function fit(row: Row)
			row.button.Size = UDim2.fromOffset(if compact then 150 else 190, 52)
			row.price.Size = UDim2.fromOffset(if compact then 150 else 190, 26)
			row.nextText.Size = UDim2.new(1, if compact then -240 else -290, 0, 48)
		end
		for _, row in rows do
			fit(row)
		end
		for _, row in toolRows do
			fit(row)
		end
	end)
	panel.onOpen = refresh
	State.onChange(function(changed)
		if changed.coins or changed.upgrades or changed.tools then
			refresh()
		end
	end)
	refresh()
end

return ShopController
