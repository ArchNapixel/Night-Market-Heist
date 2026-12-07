--!strict
-- Profiles (ProfileStore with session locking), schema, migrations, clamping,
-- leaderstats, coin spending, and state sync to the owning client.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local ChaseConfig = require(ReplicatedStorage.Shared.Config.Chase)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local Analytics = require(script.Parent.AnalyticsService)
local Remotes = require(script.Parent.Parent.Remotes)

type PlayerData = Types.PlayerData
type ItemInstance = Types.ItemInstance

local LOAD_FAIL_MESSAGE = "Your data couldn't load. Please rejoin."
local TUTORIAL_LAST_STEP = 5
local TUTORIAL_STEP_NAMES = { "Opened crate", "Placed item", "Collected coins", "Lock tip", "Done" }

local DataService = {}

-- Template for brand-new profiles. version 0 = never migrated; migration 0 -> 1
-- gives the starter item (with a unique uid) and stamps lastOnline.
local function template(): PlayerData
	return {
		version = 0,
		coins = EconomyConfig.startCoins,
		register = 0,
		items = {},
		display = {},
		upgrades = {
			lock = Upgrades.byId.lock.startLevel,
			camera = Upgrades.byId.camera.startLevel,
			guard = Upgrades.byId.guard.startLevel,
			slots = Upgrades.byId.slots.startLevel,
		},
		shieldSecondsLeft = EconomyConfig.startShieldSeconds,
		tutorialDone = false,
		lastOnline = 0,
		stats = { cratesOpened = 0, steals = 0, timesRobbed = 0, catches = 0, coinsEarned = 0 },
		tools = {},
	}
end
DataService.template = template

local store = ProfileStore.New(EconomyConfig.storeName, template())

-- Migrations keyed by the version they upgrade FROM. Each returns the new version.
local migrations: { [number]: (PlayerData) -> number } = {
	[0] = function(data)
		local uid = HttpService:GenerateGUID(false)
		data.items[uid] = { id = Items.starterItemId, obtainedAt = os.time(), source = "starter" }
		data.display["1"] = uid
		data.lastOnline = os.time() -- new players get no offline income
		return 1
	end,
}

local function migrate(data: PlayerData)
	while migrations[data.version] do
		data.version = migrations[data.version](data)
	end
end

local function finiteNumber(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return value
end

local function clampLevel(value: any, id: Types.UpgradeId): number
	local def = Upgrades.byId[id]
	local n = math.floor(finiteNumber(value, def.startLevel))
	return math.clamp(n, def.startLevel, def.maxLevel)
end

-- Clamp everything on load. Logs whatever it fixes.
local function sanitize(data: PlayerData, who: string)
	local function fix(message: string)
		warn(`[DataService] {who}: {message}`)
	end

	local coins = finiteNumber(data.coins, 0)
	if coins < 0 or coins % 1 ~= 0 then
		fix("coins clamped from " .. tostring(data.coins))
		coins = math.max(0, math.floor(coins))
	end
	data.coins = coins
	data.register = math.max(0, finiteNumber(data.register, 0))

	local items: { [string]: ItemInstance } = {}
	if type(data.items) == "table" then
		for uid, item in data.items do
			if type(uid) ~= "string" or type(item) ~= "table" or Items.byId[item.id] == nil then
				fix("dropped unknown item " .. tostring(type(item) == "table" and item.id or item))
				continue
			end
			local source = item.source
			if source ~= "crate" and source ~= "steal" and source ~= "starter" and source ~= "npc" then
				source = "crate"
			end
			items[uid] =
				{ id = item.id, obtainedAt = finiteNumber(item.obtainedAt, 0), source = source :: Types.ItemSource }
		end
	end
	data.items = items

	local upgrades = if type(data.upgrades) == "table" then data.upgrades else template().upgrades
	data.upgrades = {
		lock = clampLevel(upgrades.lock, "lock"),
		camera = clampLevel(upgrades.camera, "camera"),
		guard = clampLevel(upgrades.guard, "guard"),
		slots = clampLevel(upgrades.slots, "slots"),
	}

	local display: { [string]: string } = {}
	local used: { [string]: boolean } = {}
	if type(data.display) == "table" then
		for key, uid in data.display do
			local slot = tonumber(key)
			if
				slot == nil
				or slot % 1 ~= 0
				or slot < 1
				or slot > data.upgrades.slots
				or type(uid) ~= "string"
				or items[uid] == nil
				or used[uid]
			then
				fix(`display slot {key} cleared`)
				continue
			end
			used[uid] = true
			display[tostring(slot)] = uid
		end
	end
	data.display = display

	data.shieldSecondsLeft = math.clamp(finiteNumber(data.shieldSecondsLeft, 0), 0, EconomyConfig.startShieldSeconds)
	data.tutorialDone = data.tutorialDone == true
	data.lastOnline = finiteNumber(data.lastOnline, os.time())
	local stats = if type(data.stats) == "table" then data.stats else template().stats
	data.stats = {
		cratesOpened = math.max(0, finiteNumber(stats.cratesOpened, 0)),
		steals = math.max(0, finiteNumber(stats.steals, 0)),
		timesRobbed = math.max(0, finiteNumber(stats.timesRobbed, 0)),
		catches = math.max(0, finiteNumber(stats.catches, 0)),
		coinsEarned = math.max(0, finiteNumber(stats.coinsEarned, 0)),
	}
	local tools: { [string]: number } = {}
	if type(data.tools) == "table" then
		for id, count in data.tools do
			local n = math.floor(finiteNumber(count, 0))
			if type(id) == "string" and ChaseConfig.tools[id] and n > 0 then
				tools[id] = math.min(n, ChaseConfig.toolMax)
			end
		end
	end
	data.tools = tools
end
DataService.sanitize = sanitize

local profiles: { [Player]: any } = {}
local loadedCallbacks: { (Player, PlayerData) -> () } = {}
local releasingCallbacks: { (Player) -> () } = {}

-- Called (in registration order) once a player's data is loaded and synced.
function DataService.onLoaded(callback: (Player, PlayerData) -> ())
	table.insert(loadedCallbacks, callback)
end

-- Called (in REVERSE registration order, so higher layers tear down first)
-- when a player leaves, before their profile is saved and released.
local tutorialDoneCallbacks: { (Player) -> () } = {}

-- The tutorial just ended (NpcThiefService stages the first heist).
function DataService.onTutorialDone(callback: (Player) -> ())
	table.insert(tutorialDoneCallbacks, callback)
end

function DataService.onReleasing(callback: (Player) -> ())
	table.insert(releasingCallbacks, callback)
end

function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function DataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function DataService.loadedPlayers(): { Player }
	local list = {}
	for player in profiles do
		table.insert(list, player)
	end
	return list
end

function DataService.requestSave(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		task.spawn(function()
			profile:Save()
		end)
	end
end

local function publicState(data: PlayerData): Types.PublicState
	local income = Economy.income(data.display, data.items)
	return {
		coins = data.coins,
		register = data.register,
		items = data.items,
		display = data.display,
		upgrades = data.upgrades,
		shieldSecondsLeft = data.shieldSecondsLeft,
		incomePerSecond = income,
		registerCap = Economy.registerCap(income),
		tutorialDone = data.tutorialDone,
		stats = data.stats,
		tools = data.tools,
	}
end

local function updateLeaderstats(player: Player, data: PlayerData)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	local coins = leaderstats:FindFirstChild("Coins")
	if coins and coins:IsA("NumberValue") then
		coins.Value = data.coins
	end
	local steals = leaderstats:FindFirstChild("Steals")
	if steals and steals:IsA("IntValue") then
		steals.Value = data.stats.steals
	end
end

function DataService.sync(player: Player)
	local data = DataService.get(player)
	if data then
		Net.re("StateSync"):FireClient(player, publicState(data))
	end
end

-- Send the listed fields as a StateDelta. Each field replaces the client's copy whole.
-- "income" sends incomePerSecond and registerCap together.
function DataService.push(player: Player, fields: { string })
	local data = DataService.get(player)
	if not data then
		return
	end
	local delta: { [string]: any } = {}
	for _, field in fields do
		if field == "income" then
			local income = Economy.income(data.display, data.items)
			delta.incomePerSecond = income
			delta.registerCap = Economy.registerCap(income)
		else
			delta[field] = (data :: any)[field]
		end
	end
	Net.re("StateDelta"):FireClient(player, delta)
	updateLeaderstats(player, data)
end

-- The only way coins are spent. Never lets coins go negative.
function DataService.trySpend(player: Player, amount: number, reason: string, sku: string?): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	if type(amount) ~= "number" or amount ~= amount or amount < 0 or amount % 1 ~= 0 then
		return false
	end
	if data.coins < amount then
		return false
	end
	data.coins -= amount
	Analytics.economy(player, "sink", amount, data.coins, Analytics.Shop, sku or reason)
	DataService.push(player, { "coins" })
	return true
end

-- Adds earned coins (income collect, offline, sell, debug). source is for analytics.
function DataService.addCoins(player: Player, amount: number, source: string, sku: string?)
	local data = DataService.get(player)
	if not data or amount <= 0 then
		return
	end
	local whole = math.floor(amount)
	data.coins += whole
	data.stats.coinsEarned += whole
	if source ~= "debug" then
		Analytics.economy(player, "source", whole, data.coins, Analytics.Gameplay, sku or source)
	end
	DataService.push(player, { "coins", "stats" })
end

local function makeLeaderstats(player: Player, data: PlayerData)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "Coins"
	coins.Value = data.coins
	coins.Parent = folder
	local steals = Instance.new("IntValue")
	steals.Name = "Steals"
	steals.Value = data.stats.steals
	steals.Parent = folder
	folder.Parent = player
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(
		EconomyConfig.keyPrefix .. player.UserId,
		{
			Cancel = function()
				return player.Parent ~= Players
			end,
		} :: any
	)

	if profile == nil then
		if player.Parent == Players then
			player:Kick(LOAD_FAIL_MESSAGE)
		end
		return
	end

	if player.UserId > 0 then
		profile:AddUserId(player.UserId) -- GDPR
	end
	profile:Reconcile()

	profile.OnSessionEnd:Connect(function()
		-- Ended by us (leave/shutdown) clears `profiles` first; anything else means
		-- another server took the session lock, so this player must not keep playing.
		if profiles[player] ~= profile then
			return
		end
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick(LOAD_FAIL_MESSAGE)
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	local data = profile.Data :: PlayerData
	migrate(data)
	sanitize(data, player.Name)

	profiles[player] = profile
	makeLeaderstats(player, data)
	DataService.sync(player)

	for _, callback in loadedCallbacks do
		local ok, err = pcall(callback :: any, player, data)
		if not ok then
			warn("[DataService] onLoaded callback failed: " .. tostring(err))
		end
	end
end

local function onPlayerRemoving(player: Player)
	for i = #releasingCallbacks, 1, -1 do
		local ok, err = pcall(releasingCallbacks[i] :: any, player)
		if not ok then
			warn("[DataService] onReleasing callback failed: " .. tostring(err))
		end
	end
	local profile = profiles[player]
	profiles[player] = nil
	if profile then
		profile.Data.lastOnline = os.time()
		profile:EndSession()
	end
end

-- Debug: wipe to defaults (kicks the player so the next join is a clean first session).
function DataService.resetForDebug(player: Player)
	assert(RunService:IsStudio(), "debug only")
	local profile = profiles[player]
	if not profile then
		return
	end
	local fresh = template()
	local data = profile.Data :: any
	for key in data do
		data[key] = nil
	end
	for key, value in fresh :: any do
		data[key] = value
	end
	migrate(data)
	player:Kick("Your data was reset (Studio debug). Rejoin to start fresh.")
end

function DataService.init()
	Remotes.onEvent("TutorialStep", 1, function(player: Player, step: any)
		local data = DataService.get(player)
		if not data or data.tutorialDone then
			return
		end
		if not Remotes.isInt(step, 1, TUTORIAL_LAST_STEP) then
			Remotes.bad(player, "TutorialStep", "bad step")
			return
		end
		Analytics.funnel(player, step, TUTORIAL_STEP_NAMES[step])
		if step == TUTORIAL_LAST_STEP then
			data.tutorialDone = true
			DataService.push(player, { "tutorialDone" })
			for _, callback in tutorialDoneCallbacks do
				task.spawn(callback, player)
			end
		end
	end)
end

function DataService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		-- ProfileStore also saves on shutdown; this stamps lastOnline first.
		for player, profile in profiles do
			profiles[player] = nil
			profile.Data.lastOnline = os.time()
			profile:EndSession()
		end
	end)
end

return DataService
