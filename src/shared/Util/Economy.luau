--!strict
-- Pure economy math. No Roblox APIs, so Lune can test it.
local Types = require("../Types")
local Items = require("../Config/Items")
local Rarities = require("../Config/Rarities")
local EconomyConfig = require("../Config/Economy")

type PlayerData = Types.PlayerData
type ItemInstance = Types.ItemInstance
type CrateDef = Types.CrateDef

local Economy = {}

function Economy.itemIncome(itemId: string): number
	local def = Items.byId[itemId]
	return if def then def.incomePerSecond else 0
end

-- Sum of incomePerSecond of displayed items. Backpack items earn nothing.
function Economy.income(display: { [string]: string }, items: { [string]: ItemInstance }): number
	local total = 0
	for _, uid in display do
		local item = items[uid]
		if item then
			total += Economy.itemIncome(item.id)
		end
	end
	return total
end

function Economy.registerCap(incomePerSecond: number): number
	return math.max(EconomyConfig.registerCapMin, math.floor(incomePerSecond * EconomyConfig.registerCapSeconds))
end

-- Adds one tick of income; returns the new register value (never above cap).
function Economy.tickRegister(register: number, incomePerSecond: number, seconds: number): number
	local cap = Economy.registerCap(incomePerSecond)
	if register >= cap then
		return register
	end
	return math.min(cap, register + incomePerSecond * seconds)
end

-- elapsed is clamped to [0, cap]; negative elapsed (clock skew) earns nothing.
function Economy.offlineIncome(elapsedSeconds: number, incomePerSecond: number): (number, number)
	local elapsed = math.clamp(elapsedSeconds, 0, EconomyConfig.offlineCapSeconds)
	return math.floor(elapsed * incomePerSecond * EconomyConfig.offlineRate), elapsed
end

function Economy.sellValue(itemId: string): number
	return math.floor(Economy.itemIncome(itemId) * EconomyConfig.sellSeconds)
end

function Economy.itemCount(items: { [string]: ItemInstance }): number
	local n = 0
	for _ in items do
		n += 1
	end
	return n
end

-- Expected incomePerSecond of one item from this crate.
function Economy.expectedCrateIncome(crate: CrateDef): number
	local expected = 0
	for _, rarity in Rarities.order do
		local bp = crate.odds[rarity] or 0
		if bp > 0 then
			local sum, count = 0, 0
			for _, item in Items.list do
				if item.rarity == rarity then
					sum += item.incomePerSecond
					count += 1
				end
			end
			if count > 0 then
				expected += (bp / 10000) * (sum / count)
			end
		end
	end
	return expected
end

-- Seconds of income for one crate's item to pay back the crate price.
function Economy.paybackSeconds(crate: CrateDef): number
	return crate.price / Economy.expectedCrateIncome(crate)
end

-- Expected coins spent on this crate before the first Legendary (inf if none).
function Economy.coinsPerLegendary(crate: CrateDef): number
	local bp = crate.odds.Legendary or 0
	if bp <= 0 then
		return math.huge
	end
	return crate.price * 10000 / bp
end

return Economy
