--!strict
-- End-of-night summary (Phase 6): every 15 minutes, the best thief (most
-- deliveries), best defender (most catches) and biggest steal (highest sell
-- value) since the last one, sent to everyone for the podium. In-session only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.Ui)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local StealService = require(script.Parent.StealService)

local SummaryService = {}

type Tally = { name: string, count: number }

local deliveries: { [number]: Tally } = {}
local catches: { [number]: Tally } = {}
local biggest: { userId: number, name: string, itemId: string, value: number }? = nil

local function bump(map: { [number]: Tally }, player: Player)
	local tally = map[player.UserId] or { name = player.DisplayName, count = 0 }
	tally.count += 1
	map[player.UserId] = tally
end

local function best(map: { [number]: Tally }): Types.SummaryEntry?
	local top: Types.SummaryEntry? = nil
	for userId, tally in map do
		if not top or tally.count > (top.count or 0) then
			top = { userId = userId, name = tally.name, count = tally.count }
		end
	end
	return top
end

function SummaryService.init()
	StealService.onDelivered(function(carry)
		bump(deliveries, carry.thief)
		local value = Economy.sellValue(carry.itemId)
		if not biggest or value > biggest.value then
			biggest =
				{ userId = carry.thief.UserId, name = carry.thief.DisplayName, itemId = carry.itemId, value = value }
		end
	end)
	StealService.onCaught(function(_carry, catcher)
		bump(catches, catcher)
	end)
end

function SummaryService.start()
	task.spawn(function()
		while true do
			task.wait(UiConfig.summaryEverySeconds)
			local b = biggest
			local payload: Types.SummaryPayload = {
				bestThief = best(deliveries),
				bestDefender = best(catches),
				biggestSteal = if b then { userId = b.userId, name = b.name, itemId = b.itemId } else nil,
			}
			if payload.bestThief or payload.bestDefender or payload.biggestSteal then
				Net.re("Summary"):FireAllClients(payload)
			end
			table.clear(deliveries)
			table.clear(catches)
			biggest = nil
		end
	end)
end

return SummaryService
