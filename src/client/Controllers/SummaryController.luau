--!strict
-- End-of-night summary: three podium blocks rise (best thief, best defender,
-- biggest steal) with names on top, then it closes by itself (or on tap).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)

local SummaryController = {}

local overlay: TextButton
local token = 0

local function column(parent: Instance, index: number, title: string, entry: Types.SummaryEntry?, detail: string)
	local height = Theme.config.podiumHeights[index]
	local slot = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1 / 3, -16, 1, 0),
		LayoutOrder = index,
		Parent = parent,
	})
	local block = Theme.panel({
		Name = "Block",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(1, 0),
		Parent = slot,
	})
	Theme.label({
		Text = tostring(index),
		FontFace = Theme.titleFont,
		TextSize = Theme.text.huge,
		TextColor3 = Theme.colors.border,
		Size = UDim2.fromScale(1, 1),
		Parent = block,
	})
	local name = Theme.label({
		Text = if entry then entry.name else "Nobody",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.big,
		TextTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -height - 34),
		Size = UDim2.new(1, 0, 0, 32),
		Parent = slot,
	})
	local sub = Theme.label({
		RichText = true,
		Text = `{title}<br/>{detail}`,
		TextSize = Theme.text.small,
		TextColor3 = Theme.colors.subtext,
		TextTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -height - 2),
		Size = UDim2.new(1, 0, 0, 34),
		Parent = slot,
	})
	task.delay(0.25 * index, function()
		TweenService:Create(block, TweenInfo.new(0.6, Enum.EasingStyle.Back), { Size = UDim2.new(1, 0, 0, height) })
			:Play()
		TweenService:Create(name, TweenInfo.new(0.6), { TextTransparency = 0 }):Play()
		TweenService:Create(sub, TweenInfo.new(0.6), { TextTransparency = 0 }):Play()
	end)
end

local function show(payload: Types.SummaryPayload)
	token += 1
	local mine = token
	for _, child in overlay:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	overlay.Visible = true
	Theme.label({
		Text = "END OF THE NIGHT",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.huge,
		TextColor3 = Theme.colors.warning,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(700, 60),
		Parent = overlay,
	})
	local stage = Create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -60),
		Size = UDim2.fromOffset(720, 340),
		Parent = overlay,
	})
	Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, 16),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = stage,
	})
	local thief, defender, steal = payload.bestThief, payload.bestDefender, payload.biggestSteal
	column(stage, 1, "Best Thief", thief, if thief then `{thief.count} steals` else "")
	column(stage, 2, "Best Defender", defender, if defender then `{defender.count} catches` else "")
	local item = steal and steal.itemId and Items.byId[steal.itemId]
	column(
		stage,
		3,
		"Biggest Steal",
		steal,
		if item then `<font color="#{Theme.rarity(item.rarity):ToHex()}">{item.name}</font>` else ""
	)
	SoundController.play("stingerDeliver")
	task.delay(Theme.config.summaryShowSeconds, function()
		if token == mine then
			overlay.Visible = false
		end
	end)
end

function SummaryController.start()
	local root = MobileLayout.root("SummaryGui", 36, true)
	overlay = Create("TextButton", {
		Name = "Summary",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = root,
	})
	overlay.Activated:Connect(function()
		overlay.Visible = false
	end)
	Net.re("Summary").OnClientEvent:Connect(show)
end

return SummaryController
