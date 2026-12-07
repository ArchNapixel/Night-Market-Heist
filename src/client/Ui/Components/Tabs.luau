--!strict
-- Simple tab strip: buttons on top, one page visible at a time.
local Create = require(script.Parent.Parent.Create)
local Theme = require(script.Parent.Parent.Theme)
local Button = require(script.Parent.Button)

export type TabsObject = {
	pages: { [string]: Frame },
	select: (name: string) -> (),
	selected: () -> string,
	onSelect: ((name: string) -> ())?,
}

local Tabs = {}

function Tabs.new(parent: Instance, names: { string }): TabsObject
	local header = Create("Frame", {
		Name = "TabHeader",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 52),
		Parent = parent,
	})
	Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = header,
	})
	local obj: TabsObject = {
		pages = {},
		select = function(_: string) end,
		selected = function()
			return names[1]
		end,
		onSelect = nil,
	}
	local buttons: { [string]: TextButton } = {}
	local current = names[1]

	local function selectTab(name: string)
		current = name
		for tabName, page in obj.pages do
			page.Visible = tabName == name
			Button.setColor(buttons[tabName], if tabName == name then Theme.colors.accent else Theme.colors.surface)
		end
		if obj.onSelect then
			obj.onSelect(name)
		end
	end

	for i, name in names do
		buttons[name] = Button.new({
			text = name,
			size = UDim2.fromOffset(160, 48),
			layoutOrder = i,
			parent = header,
			onClick = function()
				selectTab(name)
			end,
		})
		obj.pages[name] = Create("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 60),
			Size = UDim2.new(1, 0, 1, -60),
			Visible = i == 1,
			Parent = parent,
		})
	end

	obj.select = selectTab
	obj.selected = function()
		return current
	end
	selectTab(names[1])
	return obj
end

return Tabs
