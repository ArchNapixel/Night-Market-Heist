--!strict
local WeightedPick = require("../src/shared/Util/WeightedPick")
local Crates = require("../src/shared/Config/Crates")
local Items = require("../src/shared/Config/Items")
local Rarities = require("../src/shared/Config/Rarities")

-- Minimal Random stand-in (Lune has no Roblox Random). Deterministic seed.
local function fakeRng(seed: number)
	math.randomseed(seed)
	return {
		NextInteger = function(_self: any, min: number, max: number): number
			return math.random(min, max)
		end,
	}
end

return {
	["every crate validates (sums to 100%, no empty rarity)"] = function()
		local problems = WeightedPick.validateCrates()
		if #problems > 0 then
			error(table.concat(problems, "\n"))
		end
	end,
	["30 items, rarity counts 10/8/6/4/2"] = function()
		local counts = {}
		for _, item in Items.list do
			counts[item.rarity] = (counts[item.rarity] or 0) + 1
		end
		assert(#Items.list == 30, "expected 30 items")
		assert(counts.Common == 10 and counts.Uncommon == 8 and counts.Rare == 6, "bad counts")
		assert(counts.Epic == 4 and counts.Legendary == 2, "bad counts")
	end,
	["pick respects zero weights"] = function()
		local rng = fakeRng(1)
		for _ = 1, 1000 do
			local k = WeightedPick.pick({ { key = "a", weight = 0 }, { key = "b", weight = 5 } }, rng)
			assert(k == "b", "picked a zero-weight entry")
		end
		assert(WeightedPick.pick({ { key = "a", weight = 0 } }, rng) == nil, "empty total should be nil")
	end,
	["100,000 rolls per crate are within 0.5% of configured odds"] = function()
		local rng = fakeRng(12345)
		local rolls = 100000
		for _, crate in Crates.list do
			local counts = {}
			for _ = 1, rolls do
				local itemId = WeightedPick.rollCrate(crate, rng)
				assert(itemId, "roll returned nil")
				local rarity = Items.byId[itemId].rarity
				counts[rarity] = (counts[rarity] or 0) + 1
			end
			for _, rarity in Rarities.order do
				local expected = (crate.odds[rarity] or 0) / 100 -- percent
				local actual = (counts[rarity] or 0) / rolls * 100
				if math.abs(actual - expected) > 0.5 then
					error(`{crate.id} {rarity}: expected {expected}%, got {actual}%`)
				end
				if expected == 0 then
					assert((counts[rarity] or 0) == 0, `{crate.id} rolled a 0% rarity {rarity}`)
				end
			end
		end
	end,
}
