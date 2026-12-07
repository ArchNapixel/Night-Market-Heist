--!strict
-- Standard button: rounded, pressed state (scale 0.95 tween), desktop hover,
-- click sound. "Disabled" buttons still react to clicks so they can explain why.
local TweenService = game:GetService("TweenService")

local Create = require(script.Parent.Parent.Create)
local Theme = require(script.Parent.Parent.Theme)
local SoundController = require(script.Parent.Parent.Parent.Controllers.SoundController)

export type ButtonProps = {
	text: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	textColor: Color3?,
	textSize: number?,
	layoutOrder: number?,
	parent: Instance?,
	name: string?,
	onClick: () -> (),
	onDisabledClick: (() -> ())?, -- e.g. show "Not enough coins"
}

local Button = {}

local TWEEN = TweenInfo.new(Theme.config.tweenTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function baseColor(button: TextButton): Color3
	if button:GetAttribute("Disabled") then
		return Theme.colors.disabled
	end
	local stored = button:GetAttribute("BaseColor")
	return if typeof(stored) == "Color3" then stored else Theme.colors.accent
end

function Button.new(props: ButtonProps): TextButton
	local color = props.color or Theme.colors.accent
	local button = Create("TextButton", {
		Name = props.name or props.text,
		Text = props.text,
		Size = props.size,
		Position = props.position or UDim2.new(),
		AnchorPoint = props.anchor or Vector2.zero,
		BackgroundColor3 = color,
		TextColor3 = props.textColor or Theme.colors.text,
		FontFace = Theme.titleFont,
		TextSize = props.textSize or Theme.text.body,
		TextWrapped = true,
		AutoButtonColor = false,
		LayoutOrder = props.layoutOrder or 0,
	})
	button:SetAttribute("BaseColor", color)
	Theme.corner(button)
	local scale = Create("UIScale", { Parent = button })

	local function press(down: boolean)
		TweenService:Create(scale, TWEEN, { Scale = if down then Theme.config.pressScale else 1 }):Play()
	end
	button.MouseButton1Down:Connect(function()
		press(true)
	end)
	button.MouseButton1Up:Connect(function()
		press(false)
	end)
	button.MouseLeave:Connect(function()
		press(false)
		button.BackgroundColor3 = baseColor(button)
	end)
	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = baseColor(button):Lerp(Color3.new(1, 1, 1), 0.15)
	end)
	button.Activated:Connect(function()
		if button:GetAttribute("Disabled") then
			SoundController.play("error")
			if props.onDisabledClick then
				props.onDisabledClick()
			end
			return
		end
		SoundController.play("uiClick")
		props.onClick()
	end)

	if props.parent then
		button.Parent = props.parent
	end
	return button
end

function Button.setDisabled(button: TextButton, disabled: boolean)
	button:SetAttribute("Disabled", disabled)
	button.BackgroundColor3 = baseColor(button)
	button.TextTransparency = if disabled then 0.35 else 0
end

function Button.setColor(button: TextButton, color: Color3)
	button:SetAttribute("BaseColor", color)
	button.BackgroundColor3 = baseColor(button)
end

return Button
