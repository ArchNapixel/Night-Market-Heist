--!strict
-- Kill-feed style ticker in the top-left corner: "Player2 stole a Rare Spirit
-- Mask", "Player1 caught Player3". Built from the Moment broadcasts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Npc = require(ReplicatedStorage.Shared.Config.NpcThieves)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local MobileLayout = require(script.Parent.MobileLayout)

local FeedController = {}

local list: Frame
local order = 0

local function nameOf(userId: number?): string
	if not userId or userId == 0 then
		return "a Wandering Merchant"
	end
	local p = Players:GetPlayerByUserId(userId)
	return if p then p.DisplayName else "Someone"
end

-- "a Rare <font color=...>Spirit Mask</font>"
local function itemText(itemId: string?): string
	local def = itemId and Items.byId[itemId]
	if not def then
		return "something"
	end
	local first = string.lower(string.sub(def.rarity, 1, 1))
	local article = if string.find("aeiou", first, 1, true) then "an" else "a"
	return `{article} <font color="#{Theme.rarity(def.rarity):ToHex()}">{def.rarity} {def.name}</font>`
end

local function push(text: string)
	order += 1
	local line = Theme.label({
		Name = "Line",
		RichText = true,
		Text = text,
		TextSize = Theme.text.small,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.4,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = order,
		Parent = list,
	})
	local lines = {}
	for _, child in list:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	table.sort(lines, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #lines - Theme.config.feedMaxLines do
		lines[i]:Destroy()
	end
	task.delay(Theme.config.feedLineSeconds, function()
		if line.Parent then
			local fade =
				TweenService:Create(line, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
			fade.Completed:Once(function()
				line:Destroy()
			end)
			fade:Play()
		end
	end)
end

local function onMoment(m: Types.MomentPayload)
	if m.kind == "deliver" then
		push(`{nameOf(m.userId)} stole {itemText(m.itemId)} from {nameOf(m.otherUserId)}`)
	elseif m.kind == "catch" then
		push(`{nameOf(m.otherUserId)} caught {nameOf(m.userId)}`)
	elseif m.kind == "npcSteal" then
		push(`A {Npc.name} grabbed {nameOf(m.otherUserId)}'s {itemText(m.itemId)}`)
	elseif m.kind == "npcCaught" then
		push(`{nameOf(m.userId)} caught the {Npc.name}`)
	elseif m.kind == "npcEscape" then
		push(`A {Npc.name} got away with {itemText(m.itemId)}`)
	elseif m.kind == "legendaryPull" then
		push(`{nameOf(m.userId)} pulled {itemText(m.itemId)}!`)
	elseif m.kind == "revenge" then
		push(`{nameOf(m.userId)} is getting REVENGE on {nameOf(m.otherUserId)}`)
	end
end

function FeedController.start()
	local root = MobileLayout.root("FeedGui", 3)
	list = Create("Frame", {
		Name = "Feed",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 100),
		Size = UDim2.fromOffset(380, 5 * 24),
		Parent = root,
	})
	Create("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = list,
	})
	MobileLayout.onChanged(function()
		list.Size = UDim2.fromOffset(if MobileLayout.isCompact() then 300 else 380, 5 * 24)
	end)
	Net.re("Moment").OnClientEvent:Connect(onMoment)
end

return FeedController
