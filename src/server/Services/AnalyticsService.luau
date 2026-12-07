--!strict
-- Thin wrapper around Roblox AnalyticsService. In Studio every event is only
-- printed. In live servers calls are wrapped in pcall so analytics can never
-- break gameplay. VERIFY the method signatures against the current docs if
-- Roblox changes them (LogEconomyEvent, LogOnboardingFunnelStepEvent, LogCustomEvent).
local RunService = game:GetService("RunService")
local RobloxAnalytics = game:GetService("AnalyticsService")

local IS_STUDIO = RunService:IsStudio()
local CURRENCY = "Coins"

local Analytics = {}

-- Coin sources: "income", "offline", "sell", "steal". Sinks: "crate", "upgrade".
function Analytics.economy(
	player: Player,
	flow: "source" | "sink",
	amount: number,
	endingBalance: number,
	transactionType: string,
	sku: string
)
	if amount <= 0 then
		return
	end
	if IS_STUDIO then
		print(`[Analytics] economy {flow} {player.Name} {amount} ({transactionType}/{sku}) -> {endingBalance}`)
		return
	end
	local flowType = if flow == "source"
		then Enum.AnalyticsEconomyFlowType.Source
		else Enum.AnalyticsEconomyFlowType.Sink
	local ok, err = pcall(function()
		RobloxAnalytics:LogEconomyEvent(
			player,
			flowType,
			CURRENCY,
			math.floor(amount),
			math.floor(endingBalance),
			transactionType,
			sku
		)
	end)
	if not ok then
		warn("[Analytics] economy event failed: " .. tostring(err))
	end
end

-- Transaction type names for economy events.
Analytics.Gameplay = Enum.AnalyticsEconomyTransactionType.Gameplay.Name
Analytics.Shop = Enum.AnalyticsEconomyTransactionType.Shop.Name

function Analytics.funnel(player: Player, step: number, stepName: string)
	if IS_STUDIO then
		print(`[Analytics] tutorial step {step} ({stepName}) {player.Name}`)
		return
	end
	local ok, err = pcall(function()
		RobloxAnalytics:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
	if not ok then
		warn("[Analytics] funnel event failed: " .. tostring(err))
	end
end

function Analytics.custom(player: Player, eventName: string, value: number?)
	if IS_STUDIO then
		print(`[Analytics] {eventName} {player.Name} {value or 1}`)
		return
	end
	local ok, err = pcall(function()
		RobloxAnalytics:LogCustomEvent(player, eventName, value or 1)
	end)
	if not ok then
		warn("[Analytics] custom event failed: " .. tostring(err))
	end
end

-- Suspicious behaviour: printed in Studio, a custom event in live games. Never bans.
function Analytics.suspicious(player: Player, kind: string, detail: string)
	if IS_STUDIO then
		warn(`[Suspicious] {kind} {player.Name}: {detail}`)
		return
	end
	Analytics.custom(player, "Suspicious_" .. kind, 1)
end

function Analytics.init() end
function Analytics.start() end

return Analytics
