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
	-- Epic and above bob, sparkle and are announced.
	fancyFromSortOrder = 4,
	-- How each rarity is presented on its pedestal. `lift` raises the item above the pad.
	display = {
		Common = { kind = "crate", lift = 0.8, color = "#8B5A2B" },
		Uncommon = { kind = "glassCase", lift = 0.35, color = "#4CD964", glassTransparency = 0.75 },
		Rare = { kind = "cushion", lift = 0.45, color = "#1E3A8A", spotHeight = 5, spotBrightness = 3 },
		Epic = { kind = "floating", lift = 1.2, color = "#B36BFF" },
		Legendary = {
			kind = "golden",
			lift = 1.3,
			color = "#FFC83D",
			beamHeight = 16,
			beamWidth = 2.6,
			orbitRadius = 1.6,
			orbitSpeed = 90, -- degrees per second
			humDistance = 30, -- studs; the hum is Sounds.legendaryHum
		},
	} :: { [string]: { [string]: any } },
}
