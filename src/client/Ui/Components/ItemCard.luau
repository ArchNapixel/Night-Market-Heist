--!strict
-- Item card: rarity-coloured edge, name in rarity colour, +X/s, and a row of
-- action buttons supplied by the caller.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Config.Items)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Create = require(script.Parent.Parent.Create)
local Theme = require(script.Parent.Parent.Theme)
local Button = require(script.Parent.Button)

export type CardAction = {
	text: string,
	color: Color3?,
	onClick: () -> (),
	disabled: boolean?,
	onDisabledClick: (() -> ())?,
}

local ItemCard = {}

function ItemCard.new(itemId: string, actions: { CardAction }, layoutOrder: number?): Frame
	local def = Items.byId[itemId]
	local rarityColor = Theme.rarity(def.rarity)
	local card = Create("Frame", {
		Name = def.id,
		BackgroundColor3 = Theme.colors.surface,
		BackgroundTransparency = 0.2,
		LayoutOrder = layoutOrder or 0,
	})
	Theme.corner(card, 8)
	Theme.stroke(card, rarityColor, 3)
	Create("Frame", {
		Name = "Edge",
		BackgroundColor3 = rarityColor,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 6),
		Parent = card,
	})
	Theme.label({
		Name = "ItemName",
		Text = def.name,
		TextColor3 = rarityColor,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.body,
		Position = UDim2.fromOffset(8, 10),
		Size = UDim2.new(1, -16, 0, 44),
		Parent = card,
	})
	Theme.label({
		Name = "Rarity",
		Text = def.rarity,
		TextColor3 = Theme.colors.subtext,
		TextSize = Theme.text.small,
		Position = UDim2.fromOffset(8, 52),
		Size = UDim2.new(1, -16, 0, 20),
		Parent = card,
	})
	Theme.label({
		Name = "Income",
		Text = Format.perSecond(def.incomePerSecond),
		TextColor3 = Theme.hex("#FFD93D"),
		FontFace = Theme.titleFont,
		TextSize = Theme.text.body,
		Position = UDim2.fromOffset(8, 72),
		Size = UDim2.new(1, -16, 0, 24),
		Parent = card,
	})
	local row = Create("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, -6),
		Size = UDim2.new(1, -12, 0, 48),
		Parent = card,
	})
	Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	local count = math.max(#actions, 1)
	for i, action in actions do
		local button = Button.new({
			text = action.text,
			size = UDim2.new(1 / count, -6 * (count - 1) / count, 1, 0),
			color = action.color,
			textSize = Theme.text.small,
			layoutOrder = i,
			parent = row,
			onClick = action.onClick,
			onDisabledClick = action.onDisabledClick,
		})
		if action.disabled then
			Button.setDisabled(button, true)
		end
	end
	return card
end

return ItemCard
