--!strict
-- Toast stack (top-right; top-centre under the top bar on phones), server-wide
-- announcement banner, and the welcome-back popup.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Toast = require(script.Parent.Parent.Ui.Components.Toast)
local Modal = require(script.Parent.Parent.Ui.Components.Modal)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)

local NotifyController = {}

local SLIDE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TOAST_W, TOAST_H = 340, 56

local stack: Frame
local announceFrame: Frame
local announceLabel: TextLabel
local announceToken = 0
local toasts: { Frame } = {}
local toastCounter = 0

local function removeToast(wrapper: Frame)
	local i = table.find(toasts, wrapper)
	if not i then
		return
	end
	table.remove(toasts, i)
	local inner = wrapper:FindFirstChild("Toast") :: Frame?
	if inner then
		local tween = TweenService:Create(inner, SLIDE, { Position = UDim2.fromOffset(TOAST_W + 40, 0) })
		tween.Completed:Once(function()
			wrapper:Destroy()
		end)
		tween:Play()
	else
		wrapper:Destroy()
	end
end

function NotifyController.toast(kind: string, text: string, icon: string?)
	while #toasts >= Theme.config.maxToasts do
		local oldest = toasts[1]
		table.remove(toasts, 1)
		oldest:Destroy()
	end
	toastCounter += 1
	local wrapper = Create("Frame", {
		Name = "ToastSlot",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(TOAST_W, TOAST_H),
		LayoutOrder = toastCounter,
		Parent = stack,
	})
	local toast = Toast.new(kind, text, icon)
	toast.Position = UDim2.fromOffset(TOAST_W + 40, 0)
	toast.Parent = wrapper
	TweenService:Create(toast, SLIDE, { Position = UDim2.fromOffset(0, 0) }):Play()
	table.insert(toasts, wrapper)
	task.delay(Theme.config.toastSeconds, removeToast, wrapper)
end

function NotifyController.announce(text: string, rarity: string)
	announceToken += 1
	local token = announceToken
	local color = Theme.rarity(rarity)
	announceLabel.Text = text
	announceFrame.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.55)
	local stroke = announceFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color
	end
	announceLabel.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.4)
	announceFrame.Visible = true
	if rarity == "Legendary" then
		SoundController.play("revealLegendary")
	elseif rarity == "Epic" then
		SoundController.play("revealEpic")
	end
	task.delay(Theme.config.announceSeconds, function()
		if announceToken == token then
			announceFrame.Visible = false
		end
	end)
end

local function layoutStack()
	if MobileLayout.isCompact() then
		stack.AnchorPoint = Vector2.new(0.5, 0)
		stack.Position = UDim2.new(0.5, 0, 0, 96)
		local list = stack:FindFirstChildOfClass("UIListLayout")
		if list then
			list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		end
	else
		stack.AnchorPoint = Vector2.new(1, 0)
		stack.Position = UDim2.new(1, -16, 0, 16)
		local list = stack:FindFirstChildOfClass("UIListLayout")
		if list then
			list.HorizontalAlignment = Enum.HorizontalAlignment.Right
		end
	end
end

function NotifyController.start()
	local root = MobileLayout.root("ToastGui", 40)
	stack = Create("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(TOAST_W + 40, (TOAST_H + 8) * Theme.config.maxToasts),
		ClipsDescendants = true,
		Parent = root,
	})
	Create("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = stack,
	})
	MobileLayout.onChanged(layoutStack)

	announceFrame = Theme.panel({
		Name = "Announcement",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(620, 56),
		Visible = false,
		ZIndex = Theme.z.toast,
		Parent = root,
	})
	announceLabel = Theme.label({
		Name = "Text",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.body,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Theme.z.toast,
		Parent = announceFrame,
	})

	Net.re("Notify").OnClientEvent:Connect(function(payload: Types.NotifyPayload)
		if payload.kind == "danger" or payload.kind == "warning" then
			SoundController.play("error")
		end
		NotifyController.toast(payload.kind, payload.text)
	end)
	Net.re("Announce").OnClientEvent:Connect(function(payload: Types.AnnouncePayload)
		NotifyController.announce(payload.text, payload.rarity)
	end)
	Net.re("OfflineEarnings").OnClientEvent:Connect(function(payload: Types.OfflinePayload)
		Modal.info(
			"Welcome back!",
			`While you were away ({Format.duration(payload.seconds)}) your stall earned {Format.coins(payload.amount)} coins.`,
			"Collect",
			function()
				SoundController.play("coinCollect")
			end
		)
	end)
end

return NotifyController
