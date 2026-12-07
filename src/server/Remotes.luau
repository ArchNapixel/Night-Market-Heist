--!strict
-- Server-side remote wrapper. Every client request goes through here:
-- exact argument count, rate limit, and pcall so bad input never errors.
-- Bad input is rejected silently (logged in Studio) with { ok = false }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local RateLimiter = require(script.Parent.Services.RateLimiter)
local Analytics = require(script.Parent.Services.AnalyticsService)

local Remotes = {}

local REJECTED = table.freeze({ ok = false })

function Remotes.bad(player: Player, remote: string, detail: string): { ok: boolean }
	Analytics.suspicious(player, "BadArgs", `{remote}: {detail}`)
	return REJECTED
end

function Remotes.isId(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= EconomyConfig.maxStringLength
end

function Remotes.isInt(value: unknown, min: number, max: number): boolean
	return type(value) == "number"
		and value == value -- not NaN
		and value ~= math.huge
		and value ~= -math.huge
		and value % 1 == 0
		and value >= min
		and value <= max
end

function Remotes.onInvoke(name: string, argCount: number, handler: (Player, ...any) -> { [string]: any })
	Net.rf(name).OnServerInvoke = function(player: Player, ...: any): { [string]: any }
		if select("#", ...) ~= argCount then
			return Remotes.bad(player, name, "argument count " .. select("#", ...))
		end
		if not RateLimiter.allow(player, name) then
			return REJECTED
		end
		local ok, result = pcall(handler :: any, player, ...)
		if not ok then
			warn(`[Remotes] {name} handler error: {result}`)
			return { ok = false, error = "Something went wrong. Try again." }
		end
		return result
	end
end

function Remotes.onEvent(name: string, argCount: number, handler: (Player, ...any) -> ())
	Net.re(name).OnServerEvent:Connect(function(player: Player, ...: any)
		if select("#", ...) ~= argCount then
			Remotes.bad(player, name, "argument count " .. select("#", ...))
			return
		end
		if not RateLimiter.allow(player, name) then
			return
		end
		local ok, err = pcall(handler :: any, player, ...)
		if not ok then
			warn(`[Remotes] {name} handler error: {err}`)
		end
	end)
end

return Remotes
