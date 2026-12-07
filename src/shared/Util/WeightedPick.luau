--!strict
-- Weighted random picking and crate rolls. Pure: takes a Random-like object,
-- never seeds anything itself. The server passes Random.new().
local Types = require("../Types")
local Items = require("../Config/Items")
local Rarities = require("../Config/Rarities")
local Crates = require("../Config/Crates")

type Rng = Types.Rng
type RarityId = Types.RarityId
type CrateDef = Types.CrateDef

local WeightedPick = {}

-- entries: array of { key, weight } with non-negative integer weights.
function WeightedPick.pick<K>(entries: { { key: K, weight: number } }, rng: Rng): K?
	local total = 0
	for _, entry in entries do
		total += entry.weight
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextInteger(1, total)
	for _, entry in entries do
		if entry.weight > 0 then
			roll -= entry.weight
			if roll <= 0 then
				return entry.key
			end
		end
	end
	return nil
end

local itemsByRarity: { [RarityId]: { string } } = {}
for _, rarity in Rarities.order do
	itemsByRarity[rarity] = {}
end
for _, item in Items.list do
	table.insert(itemsByRarity[item.rarity], item.id)
end

function WeightedPick.itemsOfRarity(rarity: RarityId): { string }
	return itemsByRarity[rarity]
end

function WeightedPick.rollRarity(crate: CrateDef, rng: Rng): RarityId?
	local entries: { { key: RarityId, weight: number } } = {}
	for _, rarity in Rarities.order do
		table.insert(entries, { key = rarity, weight = crate.odds[rarity] or 0 })
	end
	return WeightedPick.pick(entries, rng)
end

-- Roll the rarity first, then pick uniformly among items of that rarity.
function WeightedPick.rollCrate(crate: CrateDef, rng: Rng): string?
	local rarity = WeightedPick.rollRarity(crate, rng)
	if rarity == nil then
		return nil
	end
	local pool = itemsByRarity[rarity]
	if #pool == 0 then
		return nil
	end
	return pool[rng:NextInteger(1, #pool)]
end

-- Returns a list of problems; empty means valid.
function WeightedPick.validateCrates(): { string }
	local problems = {}
	for _, crate in Crates.list do
		local sum = 0
		for rarity, bp in crate.odds do
			if Rarities.byId[rarity] == nil then
				table.insert(problems, `{crate.id}: unknown rarity {rarity}`)
			end
			if bp < 0 or bp % 1 ~= 0 then
				table.insert(problems, `{crate.id}: odds for {rarity} must be a non-negative integer`)
			end
			sum += bp
			if bp > 0 and itemsByRarity[rarity] and #itemsByRarity[rarity] == 0 then
				table.insert(problems, `{crate.id}: rarity {rarity} has odds but no items`)
			end
		end
		if sum ~= Crates.totalBasisPoints then
			table.insert(problems, `{crate.id}: odds sum to {sum}, expected {Crates.totalBasisPoints}`)
		end
	end
	return problems
end

return WeightedPick
