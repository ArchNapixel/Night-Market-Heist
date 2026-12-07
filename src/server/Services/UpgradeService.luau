--!strict
-- Buying upgrades (lock, camera, guard pet, display slots) and applying them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local DataService = require(script.Parent.DataService)
local StallService = require(script.Parent.StallService)
local NotifyService = require(script.Parent.NotifyService)
local Remotes = require(script.Parent.Parent.Remotes)

local UpgradeService = {}

-- Next level of an upgrade, or nil at max.
function UpgradeService.nextLevel(id: Types.UpgradeId, current: number): (number?, Types.UpgradeLevel?)
	local def = Upgrades.byId[id]
	local nextLevel = current + 1
	local level = def.levels[nextLevel]
	if nextLevel > def.maxLevel or level == nil then
		return nil, nil
	end
	return nextLevel, level
end

local function buy(player: Player, upgradeId: any): Types.Result
	if not Remotes.isId(upgradeId) or Upgrades.byId[upgradeId] == nil then
		return Remotes.bad(player, "BuyUpgrade", "bad upgrade id") :: any
	end
	local id = upgradeId :: Types.UpgradeId
	local data = DataService.get(player)
	if not data then
		return { ok = false, error = "Still loading, try again" }
	end
	local nextLevel, level = UpgradeService.nextLevel(id, data.upgrades[id])
	if not nextLevel or not level then
		return { ok = false, error = "Max level" }
	end
	if not DataService.trySpend(player, level.cost, "upgrade", `{id}_{nextLevel}`) then
		return { ok = false, error = "Not enough coins" }
	end
	data.upgrades[id] = nextLevel

	local stall = StallService.ofPlayer(player)
	if stall then
		-- force: guard changes hold durations on every steal prompt
		StallService.render(stall.index, id == "guard")
	end
	DataService.push(player, { "upgrades" })
	NotifyService.notify(player, "success", `{Upgrades.byId[id].name} upgraded to level {nextLevel}!`)
	return { ok = true }
end

function UpgradeService.init()
	Remotes.onInvoke("BuyUpgrade", 1, buy)
end

function UpgradeService.start() end

return UpgradeService
