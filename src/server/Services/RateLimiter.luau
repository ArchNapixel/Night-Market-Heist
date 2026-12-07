--!strict
-- Token bucket per player per remote. Over the limit = the request is dropped.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)

type Bucket = { tokens: number, last: number }

local RateLimiter = {}

local buckets: { [Player]: { [string]: Bucket } } = {}

function RateLimiter.allow(player: Player, key: string, perSecond: number?, burst: number?): boolean
	local rate = perSecond or EconomyConfig.rateLimitPerSecond
	local capacity = burst or EconomyConfig.rateLimitBurst
	local now = os.clock()
	local byKey = buckets[player]
	if byKey == nil then
		byKey = {}
		buckets[player] = byKey
	end
	local bucket = byKey[key]
	if bucket == nil then
		bucket = { tokens = capacity, last = now }
		byKey[key] = bucket
	end
	bucket.tokens = math.min(capacity, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter.init()
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

function RateLimiter.start() end

return RateLimiter
