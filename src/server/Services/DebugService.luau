--!strict
-- Studio-only cheats. The Debug remote is only created when RunService:IsStudio()
-- is true, and every request re-checks IsStudio() on the server.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local WeightedPick = require(ReplicatedStorage.Shared.Util.WeightedPick)
local DataService = require(script.Parent.DataService)
local StallService = require(script.Parent.StallService)
local InventoryService = require(script.Parent.InventoryService)
local IncomeService = require(script.Parent.IncomeService)
local LockService = require(script.Parent.LockService)
local NotifyService = require(script.Parent.NotifyService)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)
local ChaseConfig = require(ReplicatedStorage.Shared.Config.Chase)
local ChaseService = require(script.Parent.ChaseService)
local EventService = require(script.Parent.EventService)

local DebugService = {}

local rng = Random.new()
local FAKE_OFFLINE_SECONDS = 2 * 3600

local function giveItem(player: Player, itemId: string, toDisplay: boolean): boolean
	local data = DataService.get(player)
	if not data or InventoryService.isFull(data) then
		NotifyService.notify(player, "warning", "Backpack full, sell something first")
		return false
	end
	local item = { id = itemId, obtainedAt = os.time(), source = "crate" :: "crate" }
	local uid = HttpService:GenerateGUID(false)
	if toDisplay then
		InventoryService.addItem(data, uid, item)
	else
		InventoryService.addToBackpack(data, uid, item)
	end
	return true
end

local actions: { [string]: (Player, string?) -> () } = {
	coins10k = function(player)
		DataService.addCoins(player, 10000, "debug")
	end,
	coins1m = function(player)
		DataService.addCoins(player, 1000000, "debug")
	end,
	giveItem = function(player, rarity)
		if rarity == nil or Rarities.byId[rarity :: any] == nil then
			return
		end
		local pool = WeightedPick.itemsOfRarity(rarity :: any)
		if giveItem(player, pool[rng:NextInteger(1, #pool)], false) then
			InventoryService.changed(player)
		end
	end,
	clearShield = function(player)
		local data = DataService.get(player)
		if data then
			data.shieldSecondsLeft = 0
			DataService.push(player, { "shieldSecondsLeft" })
		end
	end,
	skipLockCooldown = function(player)
		LockService.skipCooldown(player)
	end,
	fakeOffline = function(player)
		local data = DataService.get(player)
		if data then
			IncomeService.applyOffline(player, data, os.time() - FAKE_OFFLINE_SECONDS)
		end
	end,
	-- For the performance check: unlock all 10 slots and fill them with random items.
	fillSlots = function(player)
		local data = DataService.get(player)
		if not data then
			return
		end
		data.upgrades.slots = Upgrades.maxSlots
		for slot = 1, Upgrades.maxSlots do
			if data.display[tostring(slot)] == nil then
				if not giveItem(player, Items.list[rng:NextInteger(1, #Items.list)].id, true) then
					break
				end
			end
		end
		InventoryService.changed(player, { "upgrades" })
		local stall = StallService.ofPlayer(player)
		if stall then
			StallService.render(stall.index, true)
		end
	end,
	resetData = function(player)
		DataService.resetForDebug(player)
	end,
	startEvent = function(_player, id)
		if id then
			task.spawn(EventService.run, id)
		end
	end,
	allTools = function(player)
		local data = DataService.get(player)
		if data then
			for id in ChaseConfig.tools do
				data.tools[id] = ChaseConfig.toolMax
			end
			DataService.push(player, { "tools" })
		end
	end,
	mostWanted = function(player)
		ChaseService.setHeat(player, ChaseConfig.heatMax)
	end,
}

function DebugService.init()
	if not RunService:IsStudio() then
		return
	end
	local rf = Net.createDebug()
	rf.OnServerInvoke = function(player: Player, action: any, arg: any)
		if not RunService:IsStudio() then
			return { ok = false }
		end
		if not RateLimiter.allow(player, "Debug") then
			return { ok = false }
		end
		if not Remotes.isId(action) or actions[action] == nil then
			return { ok = false }
		end
		if arg ~= nil and not Remotes.isId(arg) then
			return { ok = false }
		end
		local ok, err = pcall(actions[action] :: any, player, arg)
		if not ok then
			warn("[DebugService] " .. tostring(err))
		end
		return { ok = ok }
	end
	print("[DebugService] Studio debug tools enabled")
end

function DebugService.start() end

return DebugService
