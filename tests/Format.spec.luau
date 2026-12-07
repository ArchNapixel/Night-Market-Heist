--!strict
local Format = require("../src/shared/Util/Format")

local function eq(actual: any, expected: any)
	if actual ~= expected then
		error(`expected {expected}, got {actual}`, 2)
	end
end

return {
	["coins below 1000 are whole numbers"] = function()
		eq(Format.coins(0), "0")
		eq(Format.coins(999), "999")
		eq(Format.coins(999.9), "999")
	end,
	["coins use K/M/B and round down to one decimal"] = function()
		eq(Format.coins(1000), "1K")
		eq(Format.coins(1250), "1.2K") -- chosen rule: round down, never 1.3K
		eq(Format.coins(3400000), "3.4M")
		eq(Format.coins(999999), "999.9K")
		eq(Format.coins(1000000), "1M")
		eq(Format.coins(5600000000), "5.6B")
	end,
	["coins handle negative and non-finite"] = function()
		eq(Format.coins(-1500), "-1.5K")
		eq(Format.coins(0 / 0), "0")
		eq(Format.coins(math.huge), "0")
	end,
	["rates keep a decimal"] = function()
		eq(Format.perSecond(1.2), "+1.2/s")
		eq(Format.perSecond(5), "+5/s")
		eq(Format.perSecond(1500), "+1.5K/s")
	end,
	["timers"] = function()
		eq(Format.timer(45), "0:45")
		eq(Format.timer(432), "7:12")
		eq(Format.timer(3723), "1:02:03")
		eq(Format.timer(-5), "0:00")
		eq(Format.timer(44.2), "0:45")
	end,
	["durations"] = function()
		eq(Format.duration(5 * 3600 + 12 * 60), "5h 12m")
		eq(Format.duration(720), "12m")
		eq(Format.duration(45), "45s")
	end,
	["percent from basis points"] = function()
		eq(Format.percent(7500), "75%")
		eq(Format.percent(450), "4.5%")
		eq(Format.percent(50), "0.5%")
	end,
}
