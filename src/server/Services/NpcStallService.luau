--!strict
-- "Wandering Merchant" stalls in every slot without a player. Items roll from
-- Paper crate odds (sometimes Lacquer). Each empty NPC slot refills
-- npcRestockSeconds after it emptied. No lock, camera or guard; can't tag back.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local WeightedPick = require(ReplicatedStorage.Shared.Util.WeightedPick)
local StallService = require(script.Parent.StallService)

local NpcStallService = {}

local rng = Random.new()
local pickRng: Types.Rng = rng :: any

local function rollItem(): string?
	local crateId = if rng:NextNumber() < EconomyConfig.npcLacquerChance
		then EconomyConfig.npcRareCrateId
		else EconomyConfig.npcCrateId
	return WeightedPick.rollCrate(Crates.byId[crateId], pickRng)
end

local function fillSlot(stall: StallService.Stall, slot: number)
	local itemId = rollItem()
	if itemId then
		stall.npcSlots[slot] = { uid = HttpService:GenerateGUID(false), itemId = itemId }
		stall.npcEmptiedAt[slot] = nil
	end
end

function NpcStallService.makeNpc(index: number)
	local stall = StallService.get(index)
	if stall.owner ~= nil or stall.isNpc then
		return
	end
	StallService.setNpc(index)
	for slot = 1, EconomyConfig.npcSlots do
		fillSlot(stall, slot)
	end
	StallService.render(index)
end

local function restock()
	local t = os.clock()
	for _, stall in StallService.all() do
		if not stall.isNpc then
			continue
		end
		local changed = false
		for slot = 1, EconomyConfig.npcSlots do
			if stall.npcSlots[slot] ~= nil then
				continue
			end
			local emptiedAt = stall.npcEmptiedAt[slot]
			if emptiedAt == nil then
				stall.npcEmptiedAt[slot] = t
			elseif t - emptiedAt >= EconomyConfig.npcRestockSeconds then
				fillSlot(stall, slot)
				changed = true
			end
		end
		if changed then
			StallService.render(stall.index)
		end
	end
end

function NpcStallService.init()
	StallService.hooks.onFreed = function(index)
		task.delay(EconomyConfig.npcReturnDelay, function()
			NpcStallService.makeNpc(index)
		end)
	end
end

function NpcStallService.start()
	for _, stall in StallService.all() do
		if stall.owner == nil then
			NpcStallService.makeNpc(stall.index)
		end
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(restock :: any)
			if not ok then
				warn("[NpcStallService] restock failed: " .. tostring(err))
			end
		end
	end)
end

return NpcStallService
