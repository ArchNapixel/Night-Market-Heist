--!strict
-- Number and time formatting. Pure (no Roblox APIs).
-- Coins round DOWN to one decimal so the display never shows more than you have:
-- 999 -> "999", 1000 -> "1K", 1250 -> "1.2K", 999999 -> "999.9K", 1000000 -> "1M".
local Format = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa" }
local EPSILON = 1e-9

local function oneDecimal(value: number): string
	local tenths = math.floor(value * 10 + EPSILON)
	if tenths % 10 == 0 then
		return tostring(tenths // 10)
	end
	return string.format("%.1f", tenths / 10)
end

function Format.coins(n: number): string
	if n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end
	if n < 0 then
		return "-" .. Format.coins(-n)
	end
	if n < 1000 then
		return tostring(math.floor(n + EPSILON))
	end
	local index = 0
	local value = n
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	return oneDecimal(value) .. SUFFIXES[index]
end

-- Income rates keep one decimal below 1000 ("1.2"), then use coin suffixes.
function Format.rate(n: number): string
	if n < 1000 then
		return oneDecimal(math.max(n, 0))
	end
	return Format.coins(n)
end

function Format.perSecond(n: number): string
	return "+" .. Format.rate(n) .. "/s"
end

-- "0:45", "12:03", "1:02:03"
function Format.timer(seconds: number): string
	local s = math.max(0, math.ceil(seconds - EPSILON))
	local h = s // 3600
	local m = (s % 3600) // 60
	local sec = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

-- "5h 12m", "12m", "45s"
function Format.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	if h > 0 then
		return string.format("%dh %dm", h, m)
	elseif m > 0 then
		return string.format("%dm", m)
	end
	return string.format("%ds", s)
end

-- "75%", "4.5%", "0.5%" from basis points
function Format.percent(basisPoints: number): string
	local whole = basisPoints // 100
	local rest = basisPoints % 100
	if rest == 0 then
		return tostring(whole) .. "%"
	end
	local text = string.format("%.2f", basisPoints / 100):gsub("0+$", "")
	return text .. "%"
end

return Format
