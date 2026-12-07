--!strict
-- Pure chase maths (no Roblox APIs, tested in Lune): pursuit speed, bounties, heat, comeback.
local Chase = require("../Config/Chase")

local ChaseMath = {}

-- Hot pursuit walk-speed bonus after `elapsed` seconds of chase.
function ChaseMath.pursuitBonus(elapsed: number): number
	return math.min(Chase.pursuitMaxBonus, Chase.pursuitBonus + Chase.pursuitGrowth * math.max(0, elapsed))
end

-- Bounty on a thief with this much heat (0 below heatBountyFrom).
function ChaseMath.heatBounty(heat: number): number
	return Chase.heatBounty[math.min(heat, Chase.heatMax)] or 0
end

-- What a friend of the victim earns for a tag.
function ChaseMath.friendBounty(sellValue: number): number
	return math.max(Chase.friendBountyMin, math.floor(sellValue * Chase.friendBountyPercent))
end

-- Heat after a steal, clamped.
function ChaseMath.addHeat(heat: number, amount: number): number
	return math.clamp(heat + amount, 0, Chase.heatMax)
end

-- Comeback: the single lowest-income key (ties: none), only with 2+ players.
function ChaseMath.lowestIncome<K>(incomes: { [K]: number }): K?
	local lowest: K? = nil
	local lowestValue = math.huge
	local count = 0
	local tie = false
	for key, value in incomes do
		count += 1
		if value < lowestValue then
			lowest, lowestValue, tie = key, value, false
		elseif value == lowestValue then
			tie = true
		end
	end
	return if count >= 2 and not tie then lowest else nil
end

return ChaseMath
