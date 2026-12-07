--!strict
-- Client copy of this player's public state (from StateSync / StateDelta),
-- with change listeners. Read-only mirror: the server decides everything.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)

type PublicState = Types.PublicState
type Listener = (changed: { [string]: boolean }, previous: { [string]: any }) -> ()

local State = {}

local current: PublicState? = nil
local listeners: { Listener } = {}
local readyWaiters: { thread } = {}

function State.get(): PublicState?
	return current
end

-- Yields until the first StateSync arrived.
function State.wait(): PublicState
	if current then
		return current
	end
	table.insert(readyWaiters, coroutine.running())
	return coroutine.yield()
end

function State.onChange(listener: Listener): () -> ()
	table.insert(listeners, listener)
	return function()
		local i = table.find(listeners, listener)
		if i then
			table.remove(listeners, i)
		end
	end
end

local function emit(changed: { [string]: boolean }, previous: { [string]: any })
	for _, listener in table.clone(listeners) do
		task.spawn(listener, changed, previous)
	end
end

-- Helpers over the current state ------------------------------------------

function State.itemCount(): number
	local n = 0
	if current then
		for _ in current.items do
			n += 1
		end
	end
	return n
end

function State.isFull(): boolean
	return State.itemCount() >= EconomyConfig.itemCap
end

function State.displayCount(): number
	local n = 0
	if current then
		for _ in current.display do
			n += 1
		end
	end
	return n
end

function State.slotOf(uid: string): number?
	if current then
		for key, value in current.display do
			if value == uid then
				return tonumber(key)
			end
		end
	end
	return nil
end

function State.firstEmptySlot(): number?
	local s = current
	if not s then
		return nil
	end
	for slot = 1, s.upgrades.slots do
		if s.display[tostring(slot)] == nil then
			return slot
		end
	end
	return nil
end

-- Items not on display.
function State.backpack(): { [string]: Types.ItemInstance }
	local result = {}
	local s = current
	if s then
		local shown: { [string]: boolean } = {}
		for _, uid in s.display do
			shown[uid] = true
		end
		for uid, item in s.items do
			if not shown[uid] then
				result[uid] = item
			end
		end
	end
	return result
end

-- Stall models (tag "Stall") by index; my stall is the one whose OwnerUserId is me.
function State.stallModel(index: number): Model?
	for _, model in CollectionService:GetTagged("Stall") do
		if model:IsA("Model") and model:GetAttribute("StallIndex") == index then
			return model
		end
	end
	return nil
end

function State.myStall(): Model?
	local index = Players.LocalPlayer:GetAttribute("StallIndex")
	return if type(index) == "number" then State.stallModel(index) else nil
end

function State.start()
	Net.re("StateSync").OnClientEvent:Connect(function(full: PublicState)
		local previous: { [string]: any } = (current or {}) :: any
		current = full
		local changed = {}
		for key in full :: any do
			changed[key] = true
		end
		for _, waiter in readyWaiters do
			task.spawn(waiter, full)
		end
		table.clear(readyWaiters)
		emit(changed, previous)
	end)
	Net.re("StateDelta").OnClientEvent:Connect(function(delta: Types.StateDelta)
		local s = current
		if not s then
			return
		end
		local previous: { [string]: any } = {}
		local changed = {}
		for key, value in delta :: any do
			previous[key] = (s :: any)[key];
			(s :: any)[key] = value
			changed[key] = true
		end
		emit(changed, previous)
	end)
end

return State
