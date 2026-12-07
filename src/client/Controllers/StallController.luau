--!strict
-- "My Stall" panel (Display and Backpack tabs) plus client-side world VFX:
-- item spin/bob and the red pulse on full registers.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Button = require(script.Parent.Parent.Ui.Components.Button)
local Panel = require(script.Parent.Parent.Ui.Components.Panel)
local Tabs = require(script.Parent.Parent.Ui.Components.Tabs)
local ItemCard = require(script.Parent.Parent.Ui.Components.ItemCard)
local Modal = require(script.Parent.Parent.Ui.Components.Modal)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local NotifyController = require(script.Parent.NotifyController)

local StallController = {}

local tabs: Tabs.TabsObject
local displayGrid: ScrollingFrame
local backpackGrid: ScrollingFrame
local backpackHeader: TextLabel
local displayLayout: UIGridLayout
local backpackLayout: UIGridLayout
local pickSlot: number? = nil -- set when "+" on an empty slot opens the backpack picker

local function invoke(remote: string, ...: any)
	local result = Net.rf(remote):InvokeServer(...)
	if type(result) == "table" and not result.ok then
		SoundController.play("error")
		NotifyController.toast("warning", result.error or "That didn't work")
	end
	return result
end

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function slotCard(slot: number, order: number): Frame
	local card = Create("Frame", {
		Name = "Slot" .. slot,
		BackgroundColor3 = Theme.colors.border,
		BackgroundTransparency = 0.5,
		LayoutOrder = order,
	})
	Theme.corner(card, 8)
	Theme.stroke(card)
	return card
end

local function renderDisplay()
	clear(displayGrid)
	local s = State.get()
	if not s then
		return
	end
	for slot = 1, Upgrades.maxSlots do
		local uid = s.display[tostring(slot)]
		local item = uid and s.items[uid]
		if slot > s.upgrades.slots then
			-- Locked slot: padlock + unlock price. Only the next one can be bought.
			local card = slotCard(slot, slot)
			card.Parent = displayGrid
			local level = Upgrades.byId.slots.levels[slot]
			Theme.label({
				Text = "🔒",
				TextSize = 32,
				Position = UDim2.fromOffset(0, 10),
				Size = UDim2.new(1, 0, 0, 40),
				Parent = card,
			})
			Theme.label({
				Text = "💰 " .. Format.coins(level and level.cost or 0),
				FontFace = Theme.titleFont,
				TextColor3 = Theme.hex("#FFD93D"),
				TextSize = Theme.text.small,
				Position = UDim2.fromOffset(0, 54),
				Size = UDim2.new(1, 0, 0, 22),
				Parent = card,
			})
			local isNext = slot == s.upgrades.slots + 1
			local buy = Button.new({
				text = if isNext then "Buy" else "Locked",
				size = UDim2.new(1, -12, 0, 48),
				position = UDim2.new(0.5, 0, 1, -6),
				anchor = Vector2.new(0.5, 1),
				textSize = Theme.text.small,
				parent = card,
				onClick = function()
					local result = invoke("BuyUpgrade", "slots")
					if type(result) == "table" and result.ok then
						SoundController.play("purchase")
					end
				end,
				onDisabledClick = function()
					if isNext then
						NotifyController.toast("warning", "Not enough coins")
					else
						NotifyController.toast("info", "Unlock slot " .. (s.upgrades.slots + 1) .. " first")
					end
				end,
			})
			Button.setDisabled(buy, not isNext or (level ~= nil and s.coins < level.cost))
		elseif item then
			local def = Items.byId[item.id]
			local card = ItemCard.new(item.id, {
				{
					text = "Store",
					color = Theme.colors.border,
					onClick = function()
						invoke("StoreItem", uid)
					end,
				},
			}, slot)
			card.Parent = displayGrid
			local _ = def
		else
			local card = slotCard(slot, slot)
			card.Parent = displayGrid
			Theme.label({
				Text = "Slot " .. slot,
				TextColor3 = Theme.colors.subtext,
				TextSize = Theme.text.small,
				Position = UDim2.fromOffset(0, 8),
				Size = UDim2.new(1, 0, 0, 22),
				Parent = card,
			})
			Button.new({
				text = "+",
				size = UDim2.new(1, -12, 1, -42),
				position = UDim2.new(0.5, 0, 1, -6),
				anchor = Vector2.new(0.5, 1),
				color = Theme.colors.border,
				textSize = 40,
				parent = card,
				onClick = function()
					if next(State.backpack()) == nil then
						NotifyController.toast("info", "Your backpack is empty. Open a crate!")
						return
					end
					pickSlot = slot
					tabs.select("Backpack")
				end,
			})
		end
	end
end

local function sortedBackpack(): { { uid: string, id: string } }
	local list = {}
	for uid, item in State.backpack() do
		table.insert(list, { uid = uid, id = item.id })
	end
	table.sort(list, function(a, b)
		local da, db = Items.byId[a.id], Items.byId[b.id]
		local ra, rb = Rarities.byId[da.rarity].sortOrder, Rarities.byId[db.rarity].sortOrder
		if ra ~= rb then
			return ra > rb
		end
		if da.incomePerSecond ~= db.incomePerSecond then
			return da.incomePerSecond > db.incomePerSecond
		end
		return a.uid < b.uid
	end)
	return list
end

local function renderBackpack()
	clear(backpackGrid)
	local s = State.get()
	if not s then
		return
	end
	local count = State.itemCount()
	backpackHeader.Text = `Items {count}/{EconomyConfig.itemCap}`
		.. (if pickSlot then `   •   Pick an item for slot {pickSlot}` else "")
	backpackHeader.TextColor3 = if count >= EconomyConfig.itemCap then Theme.colors.danger else Theme.colors.subtext
	local list = sortedBackpack()
	if #list == 0 then
		Theme.label({
			Name = "Empty",
			Text = "Your backpack is empty. Open a crate to get items!",
			TextColor3 = Theme.colors.subtext,
			Size = UDim2.new(1, 0, 0, 60),
			Parent = backpackGrid,
		})
		return
	end
	for i, entry in list do
		local def = Items.byId[entry.id]
		local value = Economy.sellValue(entry.id)
		local rare = Rarities.byId[def.rarity].sortOrder >= 3
		local card = ItemCard.new(entry.id, {
			{
				text = "Place",
				onClick = function()
					local target = pickSlot or State.firstEmptySlot()
					if not target then
						NotifyController.toast("warning", "No empty display slot. Store or sell something first.")
						SoundController.play("error")
						return
					end
					local result = invoke("PlaceItem", entry.uid, target)
					if type(result) == "table" and result.ok then
						pickSlot = nil
						if MobileLayout.isCompact() then
							tabs.select("Display")
						end
					end
				end,
			},
			{
				text = "Sell " .. Format.coins(value),
				color = Theme.colors.danger,
				onClick = function()
					if rare then
						Modal.confirm(
							"Sell item?",
							`Sell {def.name} for {Format.coins(value)} coins?`,
							"Sell",
							"Keep",
							function()
								invoke("SellItem", entry.uid)
							end
						)
					else
						invoke("SellItem", entry.uid)
					end
				end,
			},
		}, i)
		card.Parent = backpackGrid
	end
end

local function render()
	if not Panel.isOpen("MyStall") then
		return
	end
	if tabs.selected() == "Display" then
		renderDisplay()
	else
		renderBackpack()
	end
end

local function grid(parent: Instance): (ScrollingFrame, UIGridLayout)
	local scroller = Create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = parent,
	})
	local layout = Create("UIGridLayout", {
		CellSize = UDim2.fromOffset(160, 160),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroller,
	})
	Create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), Parent = scroller })
	return scroller, layout
end

local function relayout()
	local compact = MobileLayout.isCompact()
	-- Desktop: 5 x 2 display grid. Phones: a single scrolling column.
	local cell = if compact then UDim2.new(1, -12, 0, 150) else UDim2.fromOffset(160, 160)
	displayLayout.CellSize = cell
	backpackLayout.CellSize = cell
end

-- World VFX --------------------------------------------------------------

local spinBases: { [Model]: CFrame } = {}

local function startWorldVfx()
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for _, model in CollectionService:GetTagged("ItemSpin") do
			if not model:IsA("Model") or not model.Parent then
				continue
			end
			local base = spinBases[model]
			if not base then
				base = model:GetPivot()
				spinBases[model] = base
			end
			local spin = model:GetAttribute("Spin")
			local bob = model:GetAttribute("Bob") == true
			local angle = if type(spin) == "number" then math.rad(spin) * t else 0
			local lift = if bob then 0.25 + math.sin(t * 2) * 0.25 else 0
			model:PivotTo((base :: CFrame) * CFrame.new(0, lift, 0) * CFrame.Angles(0, angle, 0))
		end
		-- Red pulse on full registers
		for _, stall in CollectionService:GetTagged("Stall") do
			local register = stall:FindFirstChild("Register", true)
			if register and register:IsA("BasePart") then
				local full = stall:GetAttribute("RegisterFull") == true
				local glow = register:FindFirstChild("FullGlow")
				if full and not glow then
					local light = Instance.new("PointLight")
					light.Name = "FullGlow"
					light.Color = Theme.colors.danger
					light.Range = 10
					light.Parent = register
					glow = light
				elseif not full and glow then
					glow:Destroy()
					glow = nil
				end
				if glow and glow:IsA("PointLight") then
					glow.Brightness = 1.5 + math.sin(t * 6) * 1.5
				end
			end
		end
	end)
	CollectionService:GetInstanceRemovedSignal("ItemSpin"):Connect(function(model)
		spinBases[model :: Model] = nil
	end)
end

function StallController.start()
	local panel = Panel.new("MyStall", "My Stall", Vector2.new(900, 560))
	tabs = Tabs.new(panel.content, { "Display", "Backpack" })
	displayGrid, displayLayout = grid(tabs.pages.Display)
	backpackHeader = Theme.label({
		Name = "Count",
		Text = "",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.body,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = tabs.pages.Backpack,
	})
	local backpackArea = Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 1, -34),
		Parent = tabs.pages.Backpack,
	})
	backpackGrid, backpackLayout = grid(backpackArea)
	tabs.onSelect = function(name)
		if name == "Display" then
			pickSlot = nil
		end
		render()
	end
	panel.onOpen = render
	panel.onClose = function()
		pickSlot = nil
		Modal.close()
	end
	State.onChange(function(changed)
		if changed.items or changed.display or changed.upgrades or changed.coins then
			render()
		end
	end)
	MobileLayout.onChanged(relayout)
	startWorldVfx()
end

return StallController
