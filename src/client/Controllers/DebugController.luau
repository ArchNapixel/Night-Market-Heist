--!strict
-- Studio-only debug panel. Does nothing unless the server created the Debug remote
-- (it only does in Studio).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Button = require(script.Parent.Parent.Ui.Components.Button)
local MobileLayout = require(script.Parent.MobileLayout)
local NotifyController = require(script.Parent.NotifyController)
local QualityController = require(script.Parent.QualityController)

local DebugController = {}

function DebugController.start()
	if not RunService:IsStudio() then
		return
	end
	local remote = Net.findDebug(10)
	if not remote then
		return
	end
	local root = MobileLayout.root("DebugGui", 50)
	local panel = Theme.panel({
		Name = "Debug",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(12, 100),
		Size = UDim2.fromOffset(230, 520),
		Visible = false,
		ZIndex = Theme.z.debug,
		Parent = root,
	})
	local list = Create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -16),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 4,
		Parent = panel,
	})
	Create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local order = 0
	local function add(text: string, action: string, arg: string?)
		order += 1
		Button.new({
			text = text,
			size = UDim2.new(1, -6, 0, 38),
			color = Theme.colors.surface,
			textSize = Theme.text.small,
			layoutOrder = order,
			parent = list,
			onClick = function()
				local result = remote:InvokeServer(action, arg)
				if type(result) == "table" and not result.ok then
					NotifyController.toast("danger", "Debug action failed: " .. action)
				end
			end,
		})
	end
	add("+10K coins", "coins10k")
	add("+1M coins", "coins1m")
	for _, rarity in Rarities.order do
		add("Give random " .. rarity, "giveItem", rarity)
	end
	add("Clear shield", "clearShield")
	add("Skip lock cooldown", "skipLockCooldown")
	add("Fake lastOnline 2h ago", "fakeOffline")
	add("Fill all 10 slots", "fillSlots")
	add("Reset my data", "resetData")
	add("All tools (max)", "allTools")
	add("Heat 5 (Most Wanted)", "mostWanted")
	for _, id in { "blackout", "patrol", "goldenCrate", "festival", "smugglers" } do
		add("Event: " .. id, "startEvent", id)
	end
	-- Client-only: force a quality level for the performance pass
	for _, name in { "high", "medium", "low" } do
		order += 1
		Button.new({
			text = "Quality: " .. name,
			size = UDim2.new(1, -6, 0, 38),
			color = Theme.colors.surface,
			textSize = Theme.text.small,
			layoutOrder = order,
			parent = list,
			onClick = function()
				QualityController.set(name)
				NotifyController.toast("info", "Quality: " .. QualityController.get())
			end,
		})
	end

	Button.new({
		text = "DEBUG",
		size = UDim2.fromOffset(90, 40),
		position = UDim2.fromOffset(12, 52),
		color = Theme.colors.danger,
		textSize = Theme.text.small,
		parent = root,
		onClick = function()
			panel.Visible = not panel.Visible
		end,
	})
end

return DebugController
