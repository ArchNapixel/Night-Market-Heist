--!strict
-- Centered panels with a title and close (X) button. Only one panel is open at
-- a time; Escape (keyboard) or B (gamepad) closes it. Opening a panel never
-- freezes the character. Controllers register panels by name so the HUD can
-- toggle them without requiring every controller.
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Create = require(script.Parent.Parent.Create)
local Theme = require(script.Parent.Parent.Theme)
local Button = require(script.Parent.Button)
local MobileLayout = require(script.Parent.Parent.Parent.Controllers.MobileLayout)

export type PanelObject = {
	name: string,
	frame: Frame,
	content: Frame,
	title: TextLabel,
	onOpen: (() -> ())?,
	onClose: (() -> ())?,
}

local Panel = {}

local registry: { [string]: PanelObject } = {}
local current: PanelObject? = nil
local openListeners: { (name: string?) -> () } = {}

local POP = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- desktopSize is in reference px. On phones panels take 92% width and most of the height.
function Panel.new(name: string, title: string, desktopSize: Vector2): PanelObject
	local root = MobileLayout.root("PanelsGui", 10)
	local frame = Theme.panel({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Visible = false,
		ZIndex = Theme.z.panel,
		Parent = root,
	})
	-- Paper-lantern header: red with a warm glow in the middle and a gold underline
	local header = Create("Frame", {
		Name = "Header",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(1, 0, 0, Theme.config.headerHeight),
		Parent = frame,
	})
	Theme.corner(header)
	Create("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.colors.header),
			ColorSequenceKeypoint.new(0.5, Theme.colors.headerGlow),
			ColorSequenceKeypoint.new(1, Theme.colors.header),
		}),
		Parent = header,
	})
	Create("Frame", {
		Name = "Trim",
		BackgroundColor3 = Theme.colors.border,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -2),
		Size = UDim2.new(1, 0, 0, 2),
		Parent = header,
	})
	local titleLabel = Theme.label({
		Name = "Title",
		Text = title,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -90, 0, 40),
		Parent = frame,
	})
	local content = Create("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 1, -70),
		Parent = frame,
	})
	local panel: PanelObject = {
		name = name,
		frame = frame,
		content = content,
		title = titleLabel,
		onOpen = nil,
		onClose = nil,
	}
	Button.new({
		name = "Close",
		text = "X",
		size = UDim2.fromOffset(52, 52),
		position = UDim2.new(1, -8, 0, 6),
		anchor = Vector2.new(1, 0),
		color = Theme.colors.surface,
		textSize = Theme.text.big,
		parent = frame,
		onClick = function()
			Panel.close()
		end,
	})
	Create("UIScale", { Name = "PopScale", Parent = frame })

	MobileLayout.onChanged(function()
		if MobileLayout.isCompact() then
			frame.Size = UDim2.fromScale(Theme.config.panelWidthCompact, 0.86)
			frame.Position = UDim2.fromScale(0.5, 0.53)
		else
			frame.Size = UDim2.fromOffset(desktopSize.X, desktopSize.Y)
			frame.Position = UDim2.fromScale(0.5, 0.52)
		end
	end)

	registry[name] = panel
	return panel
end

function Panel.isOpen(name: string): boolean
	return current ~= nil and current.name == name
end

function Panel.currentName(): string?
	return if current then current.name else nil
end

function Panel.close()
	local panel = current
	if not panel then
		return
	end
	current = nil
	panel.frame.Visible = false
	if panel.onClose then
		panel.onClose()
	end
	for _, listener in openListeners do
		task.spawn(listener, nil)
	end
end

function Panel.open(name: string)
	local panel = registry[name]
	if not panel then
		return
	end
	if current == panel then
		return
	end
	Panel.close()
	current = panel
	panel.frame.Visible = true
	local pop = panel.frame:FindFirstChild("PopScale") :: UIScale
	pop.Scale = 0.92
	TweenService:Create(pop, POP, { Scale = 1 }):Play()
	if panel.onOpen then
		panel.onOpen()
	end
	for _, listener in openListeners do
		task.spawn(listener, name)
	end
end

function Panel.toggle(name: string)
	if Panel.isOpen(name) then
		Panel.close()
	else
		Panel.open(name)
	end
end

function Panel.onOpenChanged(listener: (name: string?) -> ())
	table.insert(openListeners, listener)
end

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
		Panel.close()
	end
end)

return Panel
