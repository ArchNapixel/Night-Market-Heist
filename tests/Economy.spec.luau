--!strict
local Economy = require("../src/shared/Util/Economy")
local EconomyConfig = require("../src/shared/Config/Economy")
local Crates = require("../src/shared/Config/Crates")
local Format = require("../src/shared/Util/Format")

local function eq(actual: any, expected: any)
	if actual ~= expected then
		error(`expected {expected}, got {actual}`, 2)
	end
end

local function near(actual: number, expected: number, tolerance: number)
	if math.abs(actual - expected) > tolerance then
		error(`expected {expected} +- {tolerance}, got {actual}`, 2)
	end
end

local function inst(id: string)
	return { id = id, obtainedAt = 0, source = "crate" :: "crate" }
end

return {
	["income sums displayed items only"] = function()
		local items = { a = inst("paper_lantern"), b = inst("spirit_mask"), c = inst("moon_rabbit_statue") }
		eq(Economy.income({ ["1"] = "a", ["2"] = "b" }, items), 21)
		eq(Economy.income({}, items), 0)
		-- a display entry pointing at a missing uid is ignored
		eq(Economy.income({ ["1"] = "missing" }, items), 0)
	end,
	["register cap is 15 minutes of income, min 100"] = function()
		eq(Economy.registerCap(0), 100)
		eq(Economy.registerCap(0.1), 100)
		eq(Economy.registerCap(1), 900)
		eq(Economy.registerCap(20), 18000)
	end,
	["register stops at cap"] = function()
		eq(Economy.tickRegister(0, 1, 1), 1)
		eq(Economy.tickRegister(899.5, 1, 1), 900)
		eq(Economy.tickRegister(900, 1, 1), 900)
		-- above cap (income dropped) stays where it is
		eq(Economy.tickRegister(5000, 1, 1), 5000)
	end,
	["offline income 25%, capped at 8h, negative elapsed earns nothing"] = function()
		local amount, secs = Economy.offlineIncome(7200, 10)
		eq(amount, math.floor(7200 * 10 * EconomyConfig.offlineRate))
		eq(secs, 7200)
		amount, secs = Economy.offlineIncome(100 * 3600, 10)
		eq(amount, math.floor(8 * 3600 * 10 * 0.25))
		eq(secs, 8 * 3600)
		amount = Economy.offlineIncome(-500, 10)
		eq(amount, 0)
	end,
	["sell value is floor(income * 15)"] = function()
		eq(Economy.sellValue("spirit_mask"), 300)
		eq(Economy.sellValue("steamed_bun"), 18)
		eq(Economy.sellValue("unknown_item"), 0)
	end,
	["payback printout matches the design numbers"] = function()
		print("        Payback / first Legendary (recomputed from config):")
		for _, crate in Crates.list do
			local payback = Economy.paybackSeconds(crate)
			local perLegendary = Economy.coinsPerLegendary(crate)
			print(
				string.format(
					"          %-14s price %-6s  E[income] %6.2f/s  payback %7.1fs (%.1f min)  first Legendary: %s",
					crate.name,
					Format.coins(crate.price),
					Economy.expectedCrateIncome(crate),
					payback,
					payback / 60,
					if perLegendary == math.huge then "never" else "~" .. Format.coins(perLegendary) .. " coins"
				)
			)
		end
		near(Economy.paybackSeconds(Crates.byId.paper), 21, 1)
		near(Economy.paybackSeconds(Crates.byId.lacquer), 80, 2)
		near(Economy.paybackSeconds(Crates.byId.moon) / 60, 7, 0.5)
		near(Economy.coinsPerLegendary(Crates.byId.moon), 833333, 1000)
	end,
}
