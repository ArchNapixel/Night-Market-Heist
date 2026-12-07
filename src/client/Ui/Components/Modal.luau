--!strict
-- Small confirm modal over a dimmed screen. One at a time.
local Create = require(script.Parent.Parent.Create)
local Theme = require(script.Parent.Parent.Theme)
local Button = require(script.Parent.Button)
local MobileLayout = require(script.Parent.Parent.Parent.Controllers.MobileLayout)

local Modal = {}

local open: Frame? = nil

function Modal.close()
	if open then
		open:Destroy()
		open = nil
	end
end

-- Buttons: confirm (accent) and cancel (grey). Either closes the modal.
function Modal.confirm(title: string, text: string, confirmText: string, cancelText: string, onConfirm: () -> ())
	Modal.close()
	local root = MobileLayout.root("ModalGui", 20, true)
	local dim = Create("TextButton", {
		Name = "Modal",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.colors.dim,
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Theme.z.modal,
		Parent = root,
	})
	open = dim
	local box = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 230),
		ZIndex = Theme.z.modal,
		Parent = dim,
	})
	Theme.label({
		Text = title,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.big,
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.new(1, -32, 0, 34),
		Parent = box,
	})
	Theme.label({
		Text = text,
		TextColor3 = Theme.colors.subtext,
		Position = UDim2.fromOffset(16, 54),
		Size = UDim2.new(1, -32, 0, 80),
		Parent = box,
	})
	Button.new({
		text = confirmText,
		size = UDim2.new(0.5, -22, 0, 54),
		position = UDim2.new(0, 16, 1, -16),
		anchor = Vector2.new(0, 1),
		color = Theme.colors.danger,
		parent = box,
		onClick = function()
			Modal.close()
			onConfirm()
		end,
	})
	Button.new({
		text = cancelText,
		size = UDim2.new(0.5, -22, 0, 54),
		position = UDim2.new(1, -16, 1, -16),
		anchor = Vector2.new(1, 1),
		color = Theme.colors.surface,
		parent = box,
		onClick = Modal.close,
	})
end

-- Info popup with one button (welcome back).
function Modal.info(title: string, text: string, buttonText: string, onClose: (() -> ())?)
	Modal.close()
	local root = MobileLayout.root("ModalGui", 20, true)
	local dim = Create("Frame", {
		Name = "Modal",
		BackgroundColor3 = Theme.colors.dim,
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Theme.z.modal,
		Active = true,
		Parent = root,
	})
	open = dim
	local box = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(460, 250),
		ZIndex = Theme.z.modal,
		Parent = dim,
	})
	Theme.label({
		Text = title,
		FontFace = Theme.titleFont,
		TextSize = Theme.text.title,
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.new(1, -32, 0, 40),
		Parent = box,
	})
	Theme.label({
		Text = text,
		TextColor3 = Theme.colors.subtext,
		TextSize = Theme.text.body,
		Position = UDim2.fromOffset(16, 60),
		Size = UDim2.new(1, -32, 0, 90),
		Parent = box,
	})
	Button.new({
		text = buttonText,
		size = UDim2.new(1, -32, 0, 56),
		position = UDim2.new(0.5, 0, 1, -16),
		anchor = Vector2.new(0.5, 1),
		parent = box,
		onClick = function()
			Modal.close()
			if onClose then
				onClose()
			end
		end,
	})
end

return Modal
