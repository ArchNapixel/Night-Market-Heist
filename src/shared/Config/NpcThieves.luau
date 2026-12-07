--!strict
-- NPC thieves (Phase 6, GUESS): the staged tutorial heist and raids in quiet servers.
return {
	name = "Sneaky Thief",
	hoodColor = "#2A1B5C",
	bodyColor = "#1B1730",

	-- The staged heist at the end of the tutorial: slow, easy, never a real loss
	tutorialDelay = 3, -- seconds after the tutorial ends
	tutorialWalkSpeed = 9,
	tutorialCarrySpeed = 7,
	tutorialGiveUpSeconds = 60, -- uncaught: the thief drops it and runs off

	-- Raids in quiet servers (a real steal if it escapes)
	quietMaxPlayers = 2,
	raidCheckSeconds = 120,
	raidChance = 0.5,
	raidWalkSpeed = 13,
	raidCarrySpeed = 11,
	raidBounty = 150, -- coins for catching a raider (to whoever tags it)

	spawnPoints = { { -37, 179 }, { 37, 179 }, { -37, 43 }, { 37, 43 } }, -- alley ends {x, z}
	escapePoints = { { -37, 179 }, { 37, 179 } },
	pathTimeout = 6, -- seconds per waypoint before giving up on it
	positionUpdateSeconds = 0.25, -- how often the owner's arrow to the thief updates
}
