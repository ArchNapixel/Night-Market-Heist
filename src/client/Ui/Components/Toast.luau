--!strict
-- One toast frame, coloured by kind. NotifyController handles the stack.
local Create = require(script.Parent.Parent.Create)
local Theme = require(script.Parent.Parent.Theme)

local Toast = {}

local KIND_COLORS: { [string]: string } = {
	info = "info",
	success = "success",
	warning = "warning",
	danger = "danger",
}

function Toast.new(kind: string, text: string, icon: string?): Frame
	local color = Theme.colors[KIND_COLORS[kind] or "info"]
	local frame = Theme.panel({
		Name = "Toast",
		Size = UDim2.fromOffset(340, 56),
		ZIndex = Theme.z.toast,
	})
	Create("Frame", {
		Name = "Bar",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 6, 1, 0),
		ZIndex = Theme.z.toast,
		Parent = frame,
	})
	Theme.label({
		Name = "Text",
		Text = if icon then icon .. "  " .. text else text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = Theme.text.small,
		FontFace = Theme.titleFont,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -24, 1, 0),
		ZIndex = Theme.z.toast,
		Parent = frame,
	})
	return frame
end

return Toast
