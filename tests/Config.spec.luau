--!strict
-- Shape checks for the data-heavy configs (animations, chase tools, events).
local Anims = require("../src/shared/Config/Animations")
local Chase = require("../src/shared/Config/Chase")
local Events = require("../src/shared/Config/Events")
local Items = require("../src/shared/Config/Items")
local Rarities = require("../src/shared/Config/Rarities")

local JOINTS = {
	Root = true,
	RootOffset = true,
	Waist = true,
	Neck = true,
	LeftShoulder = true,
	RightShoulder = true,
	LeftElbow = true,
	RightElbow = true,
	LeftHip = true,
	RightHip = true,
	LeftKnee = true,
	RightKnee = true,
}

return {
	["animations: keys in time order, known joints, xyz triples"] = function()
		for name, def in Anims.animations do
			assert(#def.keys >= 1, name .. " has no keys")
			assert(def.keys[1].t == 0, name .. " must start at t = 0")
			for i, key in def.keys do
				if i > 1 then
					assert(key.t > def.keys[i - 1].t, `{name}: key {i} is not after key {i - 1}`)
				end
				for joint, v in key.pose do
					assert(JOINTS[joint], `{name}: unknown joint {joint}`)
					assert(#v == 3, `{name}: {joint} needs 3 numbers`)
				end
			end
		end
	end,
	["animations: every name the code plays exists"] = function()
		for _, name in Anims.celebrations do
			assert(Anims.animations[name], "missing celebration " .. name)
		end
		for rarity, loop in Anims.grabLoop do
			assert(Rarities.byId[rarity], "unknown rarity " .. rarity)
			assert(Anims.animations[loop.name], "missing grab loop " .. loop.name)
		end
		for itemId, size in Anims.carrySize do
			assert(Items.byId[itemId], "carrySize: unknown item " .. itemId)
			assert(Anims.carryOffset[size], "carrySize: unknown size " .. size)
		end
	end,
	["chase: every tool is in toolOrder exactly once"] = function()
		local seen = {}
		for _, id in Chase.toolOrder do
			assert(Chase.tools[id], "toolOrder: unknown tool " .. id)
			assert(not seen[id], "toolOrder: duplicate " .. id)
			seen[id] = true
		end
		for id, def in Chase.tools do
			assert(seen[id], "tool missing from toolOrder: " .. id)
			assert(def.side == "thief" or def.side == "owner", id .. ": side must be thief or owner")
			assert(def.price > 0, id .. ": price must be positive")
		end
		assert(#Chase.toolOrder <= 8, "only 8 tool keys (1-8)")
	end,
	["events: weights, names and blurbs line up; golden odds sum to 100%"] = function()
		for id, weight in Events.weights do
			assert(weight > 0, id .. ": weight must be positive")
			assert(Events.names[id] and Events.blurbs[id], id .. ": needs a name and a blurb")
		end
		local total = 0
		for rarity, bp in Events.goldenCrateOdds do
			assert(Rarities.byId[rarity], "golden odds: unknown rarity " .. rarity)
			total += bp
		end
		assert(total == 10000, `golden odds sum to {total}, not 10000`)
		assert(Events.minGapSeconds <= Events.maxGapSeconds, "event gap range is backwards")
	end,
}
