--!strict
-- 1 Hz income tick into each stall's register, register collect prompt,
-- new-player shield countdown, and offline income on join.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local DataService = require(script.Parent.DataService)
local StallService = require(script.Parent.StallService)
local NotifyService = require(script.Parent.NotifyService)
local Analytics = require(script.Parent.AnalyticsService)

type PlayerData = Types.PlayerData

local IncomeService = {}

local fullNotified: { [Player]: boolean } = {}

-- Offline income from `lastOnline` until now, straight into coins.
function IncomeService.applyOffline(player: Player, data: PlayerData, lastOnline: number)
	local income = Economy.income(data.display, data.items)
	local amount, seconds = Economy.offlineIncome(os.time() - lastOnline, income)
	data.lastOnline = os.time()
	if amount > 0 then
		DataService.addCoins(player, amount, "offline")
		local payload: Types.OfflinePayload = { amount = amount, seconds = seconds }
		Net.re("OfflineEarnings"):FireClient(player, payload)
	end
end

local function tick()
	for _, player in DataService.loadedPlayers() do
		local data = DataService.get(player)
		if not data then
			continue
		end
		-- Lantern Festival (EventService) multiplies income for everyone
		local festival = workspace:GetAttribute("IncomeMultiplier")
		local income = Economy.income(data.display, data.items) * (if type(festival) == "number" then festival else 1)
		local before = data.register
		data.register = Economy.tickRegister(data.register, income, EconomyConfig.tickSeconds)
		local cap = Economy.registerCap(income)
		local fields = { "register" }
		if data.register >= cap and before < cap then
			if not fullNotified[player] then
				fullNotified[player] = true
				NotifyService.notify(player, "warning", "Register full! Collect your coins")
			end
		end
		if data.shieldSecondsLeft > 0 then
			data.shieldSecondsLeft = math.max(0, data.shieldSecondsLeft - EconomyConfig.tickSeconds)
			table.insert(fields, "shieldSecondsLeft")
			if data.shieldSecondsLeft == 0 then
				NotifyService.notify(player, "info", "Your new-player shield is over. Guard your stall!")
			end
		end
		data.lastOnline = os.time()
		if data.register ~= before or #fields > 1 then
			DataService.push(player, fields)
		end
	end
	for _, stall in StallService.all() do
		StallService.updateWorldUi(stall.index)
	end
end

local function collect(player: Player, stall: StallService.Stall)
	if stall.owner ~= player then
		return
	end
	local data = DataService.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not root or not root:IsA("BasePart") then
		return
	end
	local promptPos = stall.parts.collectPoint.WorldPosition
	if (root.Position - promptPos).Magnitude > StealConfig.collectDistance + StealConfig.distanceSlack then
		Analytics.suspicious(player, "FarCollect", "collect from too far")
		return
	end
	local amount = math.floor(data.register)
	if amount <= 0 then
		NotifyService.notify(player, "info", "Your register is empty")
		return
	end
	data.register -= amount
	fullNotified[player] = nil
	DataService.addCoins(player, amount, "income")
	DataService.push(player, { "register" })
	stall.parts.coinBurst:Emit(math.clamp(amount // 50, 8, 30))
	stall.parts.model:SetAttribute("CollectedAt", workspace:GetServerTimeNow()) -- drawer pop on every client
	NotifyService.notify(player, "success", `Collected {Format.coins(amount)} coins`)
	StallService.updateWorldUi(stall.index)
end

function IncomeService.init()
	DataService.onLoaded(function(player, data)
		IncomeService.applyOffline(player, data, data.lastOnline)
	end)
	DataService.onReleasing(function(player)
		fullNotified[player] = nil
	end)
	for _, stall in StallService.all() do
		stall.collectPrompt.Triggered:Connect(function(player)
			collect(player, stall)
		end)
	end
end

function IncomeService.start()
	task.spawn(function()
		while true do
			task.wait(EconomyConfig.tickSeconds)
			local ok, err = pcall(tick :: any)
			if not ok then
				warn("[IncomeService] tick failed: " .. tostring(err))
			end
		end
	end)
end

return IncomeService
