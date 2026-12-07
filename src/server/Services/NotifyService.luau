--!strict
-- Toasts to one player and server-wide announcements.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)

type NotifyKind = Types.NotifyKind

local NotifyService = {}

function NotifyService.notify(player: Player, kind: NotifyKind, text: string)
	local payload: Types.NotifyPayload = { kind = kind, text = text }
	Net.re("Notify"):FireClient(player, payload)
end

function NotifyService.announce(text: string, rarity: string)
	local payload: Types.AnnouncePayload = { text = text, rarity = rarity }
	Net.re("Announce"):FireAllClients(payload)
end

-- "a Rare", "an Epic"
function NotifyService.article(word: string): string
	local first = string.lower(string.sub(word, 1, 1))
	if first == "a" or first == "e" or first == "i" or first == "o" or first == "u" then
		return "an " .. word
	end
	return "a " .. word
end

function NotifyService.init() end
function NotifyService.start() end

return NotifyService
