--!strict
-- Crate prices and odds. Odds are integer basis points (7500 = 75%) and must
-- sum to 10000. Validated at server start (CrateService) and in tests.
local Types = require("../Types")

type CrateDef = Types.CrateDef

local list: { CrateDef } = {
	{
		id = "paper",
		name = "Paper Crate",
		price = 100,
		color = "#E8D8B0",
		odds = { Common = 7500, Uncommon = 2000, Rare = 450, Epic = 50, Legendary = 0 },
	},
	{
		id = "lacquer",
		name = "Lacquer Crate",
		price = 1500,
		color = "#B3202A",
		odds = { Common = 3000, Uncommon = 4500, Rare = 2000, Epic = 450, Legendary = 50 },
	},
	{
		id = "moon",
		name = "Moon Crate",
		price = 25000,
		color = "#3B3F8F",
		odds = { Common = 0, Uncommon = 3000, Rare = 5000, Epic = 1700, Legendary = 300 },
	},
}

local byId: { [string]: CrateDef } = {}
for _, crate in list do
	byId[crate.id] = crate
end

return {
	list = list,
	byId = byId,
	totalBasisPoints = 10000,
}
