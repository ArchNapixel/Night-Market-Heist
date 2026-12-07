--!strict
-- Buying and rolling crates. Rolls use a server Random.new() only.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local WeightedPick = require(ReplicatedStorage.Shared.Util.WeightedPick)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)
local Analytics = require(script.Parent.AnalyticsService)
local Remotes = require(script.Parent.Parent.Remotes)

local CrateService = {}

local rng: Types.Rng = Random.new() :: any -- server-only Random; never client-seeded

local FULL_MESSAGE = "Backpack full, sell something first"

local function buyCrate(player: Player, crateId: any): Types.BuyCrateResult
	if not Remotes.isId(crateId) or Crates.byId[crateId] == nil then
		return Remotes.bad(player, "BuyCrate", "bad crate id") :: any
	end
	local crate = Crates.byId[crateId]
	local data = DataService.get(player)
	if not data then
		return { ok = false, error = "Still loading, try again" }
	end

	-- A thief keeps one space free for the item they are carrying home.
	local count = Economy.itemCount(data.items)
	local reserve = if player:GetAttribute("CarryingItemId") ~= nil then 1 else 0
	if count + reserve >= EconomyConfig.itemCap then
		return { ok = false, error = FULL_MESSAGE }
	end
	if data.coins < crate.price then
		return { ok = false, error = "Not enough coins" }
	end

	local itemId = WeightedPick.rollCrate(crate, rng)
	if itemId == nil then
		warn("[CrateService] roll failed for " .. crate.id)
		return { ok = false, error = "Something went wrong. Try again." }
	end
	if not DataService.trySpend(player, crate.price, "crate", crate.id) then
		return { ok = false, error = "Not enough coins" }
	end

	local uid = HttpService:GenerateGUID(false)
	InventoryService.addToBackpack(data, uid, { id = itemId, obtainedAt = os.time(), source = "crate" })
	data.stats.cratesOpened += 1
	InventoryService.changed(player, { "stats" })

	local def = Items.byId[itemId]
	local rarity = Rarities.byId[def.rarity]
	Analytics.custom(player, "CrateOpened_" .. crate.id, 1)
	if def.rarity == "Legendary" then
		local payload: Types.MomentPayload = { kind = "legendaryPull", userId = player.UserId, itemId = itemId }
		Net.re("Moment"):FireAllClients(payload)
	end
	if rarity.announce then
		NotifyService.announce(
			`{player.DisplayName} pulled {NotifyService.article(rarity.name)} {def.name}!`,
			rarity.id
		)
	end
	return { ok = true, uid = uid, itemId = itemId }
end

function CrateService.init()
	local problems = WeightedPick.validateCrates()
	if #problems > 0 then
		error("[CrateService] invalid crate config:\n" .. table.concat(problems, "\n"))
	end
	Remotes.onInvoke("BuyCrate", 1, buyCrate)
end

function CrateService.start() end

return CrateService
