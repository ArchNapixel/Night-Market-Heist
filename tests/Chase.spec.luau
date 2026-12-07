--!strict
local ChaseMath = require("../src/shared/Util/ChaseMath")
local Chase = require("../src/shared/Config/Chase")

local function eq(actual: any, expected: any)
	if actual ~= expected then
		error(`expected {expected}, got {actual}`, 2)
	end
end

return {
	["pursuit grows with the chase and caps"] = function()
		eq(ChaseMath.pursuitBonus(0), Chase.pursuitBonus)
		assert(ChaseMath.pursuitBonus(10) > ChaseMath.pursuitBonus(0), "should grow")
		eq(ChaseMath.pursuitBonus(10000), Chase.pursuitMaxBonus)
		eq(ChaseMath.pursuitBonus(-5), Chase.pursuitBonus)
	end,
	["heat bounty only from 3 flames"] = function()
		eq(ChaseMath.heatBounty(0), 0)
		eq(ChaseMath.heatBounty(2), 0)
		eq(ChaseMath.heatBounty(3), Chase.heatBounty[3])
		eq(ChaseMath.heatBounty(99), Chase.heatBounty[Chase.heatMax])
	end,
	["heat clamps to 0..max"] = function()
		eq(ChaseMath.addHeat(Chase.heatMax, 1), Chase.heatMax)
		eq(ChaseMath.addHeat(0, -1), 0)
		eq(ChaseMath.addHeat(1, 1), 2)
	end,
	["friend bounty has a floor"] = function()
		eq(ChaseMath.friendBounty(0), Chase.friendBountyMin)
		eq(ChaseMath.friendBounty(10000), math.floor(10000 * Chase.friendBountyPercent))
	end,
	["comeback picks the single lowest income"] = function()
		eq(ChaseMath.lowestIncome({ a = 5, b = 1, c = 9 }), "b")
		eq(ChaseMath.lowestIncome({ a = 5 }), nil) -- alone: no comeback
		eq(ChaseMath.lowestIncome({ a = 1, b = 1, c = 9 }), nil) -- tie: nobody
	end,
}
