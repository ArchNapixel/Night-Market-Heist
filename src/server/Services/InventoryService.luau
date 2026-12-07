--!strict
-- Place, store and sell items. Also the shared add/remove helpers used by
-- crates and steals.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local DataService = require(script.Parent.DataService)
local StallService = require(script.Parent.StallService)
local NotifyService = require(script.Parent.NotifyService)
local Remotes = require(script.Parent.Parent.Remotes)

type PlayerData = Types.PlayerData
type ItemInstance = Types.ItemInstance

local InventoryService = {}

InventoryService.CHANGED_FIELDS = { "items", "display", "income" }

function InventoryService.slotOf(data: PlayerData, uid: string): string?
	for key, value in data.display do
		if value == uid then
			return key
		end
	end
	return nil
end

function InventoryService.firstEmptySlot(data: PlayerData): number?
	for slot = 1, data.upgrades.slots do
		if data.display[tostring(slot)] == nil then
			return slot
		end
	end
	return nil
end

function InventoryService.isFull(data: PlayerData): boolean
	return Economy.itemCount(data.items) >= EconomyConfig.itemCap
end

-- Adds an item; it goes to the first empty display slot, else the backpack.
-- Returns the slot used (or nil for backpack).
function InventoryService.addItem(data: PlayerData, uid: string, item: ItemInstance): number?
	data.items[uid] = item
	local slot = InventoryService.firstEmptySlot(data)
	if slot then
		data.display[tostring(slot)] = uid
	end
	return slot
end

-- Adds to the backpack only (crate pulls; the player chooses to place).
function InventoryService.addToBackpack(data: PlayerData, uid: string, item: ItemInstance)
	data.items[uid] = item
end

function InventoryService.removeItem(data: PlayerData, uid: string)
	local key = InventoryService.slotOf(data, uid)
	if key then
		data.display[key] = nil
	end
	data.items[uid] = nil
end

-- Re-render the owner's stall and push the inventory fields to them.
function InventoryService.changed(player: Player, extra: { string }?)
	local stall = StallService.ofPlayer(player)
	if stall then
		StallService.render(stall.index)
	end
	local fields = table.clone(InventoryService.CHANGED_FIELDS)
	if extra then
		for _, f in extra do
			table.insert(fields, f)
		end
	end
	DataService.push(player, fields)
end

local function fail(message: string): Types.Result
	return { ok = false, error = message }
end

local function place(player: Player, uid: any, slot: any): Types.Result
	if not Remotes.isId(uid) or not Remotes.isInt(slot, 1, Upgrades.maxSlots) then
		return Remotes.bad(player, "PlaceItem", "bad args") :: any
	end
	local data = DataService.get(player)
	if not data or data.items[uid] == nil then
		return Remotes.bad(player, "PlaceItem", "unknown uid") :: any
	end
	if slot > data.upgrades.slots then
		return fail("That slot is locked. Unlock it in Upgrades.")
	end
	if StallService.isInTransit(player, uid) then
		return fail("That item is being stolen!")
	end
	local targetKey = tostring(slot)
	local occupant = data.display[targetKey]
	if occupant and StallService.isInTransit(player, occupant) then
		return fail("That slot's item is being stolen!")
	end
	local fromKey = InventoryService.slotOf(data, uid)
	if fromKey == targetKey then
		return { ok = true }
	end
	data.display[targetKey] = uid
	if fromKey then
		-- moving between slots: swap (occupant may be nil)
		data.display[fromKey] = occupant :: any
	end
	-- from the backpack: the occupant (if any) goes back to the backpack
	InventoryService.changed(player)
	return { ok = true }
end

local function store(player: Player, uid: any): Types.Result
	if not Remotes.isId(uid) then
		return Remotes.bad(player, "StoreItem", "bad args") :: any
	end
	local data = DataService.get(player)
	if not data or data.items[uid] == nil then
		return Remotes.bad(player, "StoreItem", "unknown uid") :: any
	end
	if StallService.isInTransit(player, uid) then
		return fail("That item is being stolen!")
	end
	local key = InventoryService.slotOf(data, uid)
	if not key then
		return { ok = true }
	end
	data.display[key] = nil
	InventoryService.changed(player)
	return { ok = true }
end

local function sell(player: Player, uid: any): Types.Result
	if not Remotes.isId(uid) then
		return Remotes.bad(player, "SellItem", "bad args") :: any
	end
	local data = DataService.get(player)
	if not data or data.items[uid] == nil then
		return Remotes.bad(player, "SellItem", "unknown uid") :: any
	end
	if Economy.itemCount(data.items) <= 1 then
		return fail("You can't sell your last item.")
	end
	if StallService.isInTransit(player, uid) then
		return fail("That item is being stolen!")
	end
	local itemId = data.items[uid].id
	local value = Economy.sellValue(itemId)
	InventoryService.removeItem(data, uid)
	DataService.addCoins(player, value, "sell", itemId)
	InventoryService.changed(player)
	local def = Items.byId[itemId]
	NotifyService.notify(player, "success", `Sold {def.name} for {Format.coins(value)} coins`)
	return { ok = true }
end

function InventoryService.init()
	Remotes.onInvoke("PlaceItem", 2, place)
	Remotes.onInvoke("StoreItem", 1, store)
	Remotes.onInvoke("SellItem", 1, sell)
end

function InventoryService.start() end

return InventoryService
