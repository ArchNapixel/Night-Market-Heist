--!strict
-- Server bootstrap: require every service, call every init(), then every start().
-- Order matters: lower layers first. Services never require higher layers;
-- higher layers plug in through `hooks` tables and DataService callbacks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
Net.init()

local Services = script.Services

type Service = { init: () -> (), start: () -> () }

local order: { Service } = {
	require(Services.RateLimiter),
	require(Services.AnalyticsService),
	require(Services.NotifyService),
	require(Services.DataService),
	require(Services.MapService),
	require(Services.StallService),
	require(Services.NpcStallService),
	require(Services.InventoryService),
	require(Services.IncomeService),
	require(Services.CrateService),
	require(Services.UpgradeService),
	require(Services.SecurityService),
	require(Services.MovementService),
	require(Services.LockService),
	require(Services.StealService),
	require(Services.ChaseService),
	require(Services.ToolService),
	require(Services.EventService),
	require(Services.NpcThiefService),
	require(Services.SummaryService),
	require(Services.DebugService),
}

for _, service in order do
	service.init()
end
for _, service in order do
	service.start()
end

print("Server ready")
