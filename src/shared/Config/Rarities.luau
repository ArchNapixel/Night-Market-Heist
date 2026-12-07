--!strict
-- Rarity names, colours, grab times and sort order. Pure (no Roblox APIs).
local Types = require("../Types")

type RarityDef = Types.RarityDef
type RarityId = Types.RarityId

local order: { RarityId } = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

local byId: { [RarityId]: RarityDef } = {
	Common = { id = "Common", name = "Common", color = "#B0B7C3", grabTime = 2, announce = false, sortOrder = 1 },
	Uncommon = { id = "Uncommon", name = "Uncommon", color = "#4CD964", grabTime = 3, announce = false, sortOrder = 2 },
	Rare = { id = "Rare", name = "Rare", color = "#3FA9F5", grabTime = 4, announce = false, sortOrder = 3 },
	Epic = { id = "Epic", name = "Epic", color = "#B36BFF", grabTime = 6, announce = true, sortOrder = 4 },
	Legendary = {
		id = "Legendary",
		name = "Legendary",
		color = "#FFC83D",
		grabTime = 8,
		announce = true,
		sortOrder = 5,
	},
}

return {
	order = order,
	byId = byId,
	-- Rare and above get a rarity-coloured PointLight on display.
	lightFromSortOrder = 3,
	-- Epic and above bob, sparkle and are announced.
	fancyFromSortOrder = 4,
}
