--!strict
-- Economy tuning. All values are first guesses (GUESS) meant to be tuned.
return {
	-- Saving
	storeName = "PlayerData_v1",
	keyPrefix = "Player_",
	schemaVersion = 1,

	-- New player defaults
	startCoins = 250,
	startShieldSeconds = 600, -- new-player shield, counts down only while online

	-- Inventory
	itemCap = 40, -- display + backpack
	sellSeconds = 15, -- sell value = floor(incomePerSecond * sellSeconds)

	-- Income
	tickSeconds = 1,
	registerCapSeconds = 900, -- register holds 15 minutes of current income
	registerCapMin = 100,

	-- Offline income
	offlineRate = 0.25,
	offlineCapSeconds = 8 * 3600,

	-- NPC merchant stalls
	npcSlots = 3,
	npcRestockSeconds = 180, -- each empty NPC slot refills this long after it emptied
	npcLacquerChance = 0.1, -- chance a restock rolls from Lacquer odds instead of Paper
	npcCrateId = "paper",
	npcRareCrateId = "lacquer",
	npcReturnDelay = 5, -- seconds after a player leaves before an NPC takes the stall

	-- Remote rate limit (token bucket per player per remote)
	rateLimitPerSecond = 5,
	rateLimitBurst = 10,
	maxStringLength = 64,
}
