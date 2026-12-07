--!strict
-- Reads Config/Ui (hex colours, font names) and hands out ready-to-use values.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiConfig = require(ReplicatedStorage.Shared.Config.Ui)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Create = require(script.Parent.Create)

local Theme = {}

Theme.config = UiConfig

local colors: { [string]: Color3 } = {}
for name, value in UiConfig.colors :: any do
	if type(value) == "string" then
		colors[name] = Color3.fromHex(value)
	end
end
Theme.colors = colors
Theme.panelTransparency = UiConfig.colors.panelTransparency

Theme.titleFont = Font.fromEnum((Enum.Font :: any)[UiConfig.fonts.title])
Theme.bodyFont = Font.fromEnum((Enum.Font :: any)[UiConfig.fonts.body])
Theme.text = UiConfig.textSizes
Theme.z = UiConfig.zIndex

function Theme.hex(value: string): Color3
	return Color3.fromHex(value)
end

function Theme.rarity(rarityId: string): Color3
	local def = Rarities.byId[rarityId]
	return Color3.fromHex(if def then def.color else "#FFFFFF")
end

function Theme.corner(parent: Instance, radius: number?): UICorner
	return Create("UICorner", { CornerRadius = UDim.new(0, radius or UiConfig.cornerRadius), Parent = parent })
end

function Theme.round(parent: Instance): UICorner
	return Create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = parent })
end

function Theme.stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	return Create("UIStroke", {
		Color = color or colors.border,
		Thickness = thickness or UiConfig.borderThickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Theme.padding(parent: Instance, px: number): UIPadding
	return Create("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		Parent = parent,
	})
end

-- A lacquered-wood panel with gold trim.
function Theme.panel(props: { [string]: any }): Frame
	local frame = Create("Frame", props)
	frame.BackgroundColor3 = colors.panelSheen
	frame.BackgroundTransparency = Theme.panelTransparency
	-- Lacquer sheen: lighter at the top. Multiplies, so a recoloured panel keeps it.
	Create("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.58, 0.58, 0.58)),
		Rotation = 90,
		Parent = frame,
	})
	Theme.corner(frame)
	Theme.stroke(frame)
	return frame
end

-- An icon: the configured image, or its emoji until an image id is set.
function Theme.icon(name: string, props: { [string]: any }): GuiObject
	local def = UiConfig.icons[name]
	local icon: GuiObject
	if def.image ~= "" then
		icon = Create("ImageLabel", { BackgroundTransparency = 1, Image = def.image, ScaleType = Enum.ScaleType.Fit })
	else
		icon = Theme.label({ Text = def.emoji, TextScaled = true })
	end
	for key, value in props do
		if key ~= "Parent" then
			(icon :: any)[key] = value
		end
	end
	icon.Parent = props.Parent
	return icon
end

-- Swap an existing icon's picture (lock / unlock).
function Theme.setIcon(icon: GuiObject, name: string)
	local def = UiConfig.icons[name]
	if icon:IsA("ImageLabel") and def.image ~= "" then
		icon.Image = def.image
	elseif icon:IsA("TextLabel") then
		icon.Text = def.emoji
	end
end

-- Emoji fallback for inline text ("💰 1.2K"); image icons need their own ImageLabel.
function Theme.emoji(name: string): string
	return UiConfig.icons[name].emoji
end

function Theme.label(props: { [string]: any }): TextLabel
	local label = Create("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = colors.text,
		FontFace = Theme.bodyFont,
		TextSize = UiConfig.textSizes.body,
		TextWrapped = true,
	})
	for key, value in props do
		if key ~= "Parent" then
			(label :: any)[key] = value
		end
	end
	label.Parent = props.Parent
	return label
end

return Theme
