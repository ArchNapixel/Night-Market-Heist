--!strict
-- Market events (GUESS). EventService runs one at a time.
return {
	minGapSeconds = 360, -- 6 to 10 minutes between event starts
	maxGapSeconds = 600,
	firstEventSeconds = 120, -- the first one comes sooner
	warningSeconds = 15, -- gong + banner this long before an event starts
	-- Relative weights for picking the next event (never the same one twice in a row)
	weights = { blackout = 3, patrol = 3, goldenCrate = 3, festival = 2, smugglers = 3 } :: { [string]: number },
	names = {
		blackout = "Blackout",
		patrol = "Night Patrol",
		goldenCrate = "Golden Crate Drop",
		festival = "Lantern Festival",
		smugglers = "Smuggler's Run",
	} :: { [string]: string },
	blurbs = {
		blackout = "The lights are going out. Steals are faster in the dark!",
		patrol = "A market guard walks the lanes. Don't get caught in the lantern beam with loot!",
		goldenCrate = "A golden crate is falling from the sky. Race to it!",
		festival = "Lantern Festival! Double income for everyone.",
		smugglers = "A smuggler's cart is rolling down the lane. Grab what you can!",
	} :: { [string]: string },

	-- Blackout
	blackoutSeconds = 45,
	blackoutGrabScale = 0.7, -- steals take 70% of the time
	blackoutAmbient = "#0A0814", -- Lighting.Ambient while dark (client)

	-- Night Patrol
	patrolSeconds = 90,
	patrolSpeed = 7, -- studs/s
	patrolBeamLength = 24,
	patrolBeamAngle = 30, -- degrees either side
	patrolCheckSeconds = 0.2,
	-- Waypoints {x, z}: down the walkway, along the south end, up the west alley,
	-- across in front of the first stalls, down the east alley and back
	patrolRoute = {
		{ 0, 30 },
		{ 0, 179 },
		{ -37, 179 },
		{ -37, 43 },
		{ 37, 43 },
		{ 37, 179 },
		{ 0, 179 },
		{ 0, 30 },
	},

	-- Golden Crate
	goldenCrateSeconds = 90, -- vanishes if nobody opens it
	goldenCrateHold = 5,
	goldenCrateFallSeconds = 4,
	goldenCrateHeight = 80,
	goldenCrateOdds = { Epic = 9000, Legendary = 1000 } :: { [string]: number }, -- basis points
	tackleDistance = 10,
	tackleStunSeconds = 1,
	-- Where it can land {x, z}
	goldenCrateSpots = { { -20, -15 }, { 22, 10 }, { 0, 70 }, { 0, 120 }, { 0, 160 }, { -37, 100 }, { 37, 130 } },

	-- Lantern Festival
	festivalSeconds = 60,
	festivalIncomeMultiplier = 2,
	festivalFireworkEvery = 1.5,

	-- Smuggler's Run
	smugglersSeconds = 60, -- the cart's trip down the lane
	smugglersItems = 6,
	smugglersCrateId = "lacquer", -- items roll from these odds
	smugglersGuardMultiplier = 1.5, -- its guard pet slows grabs
	cartStart = { 0, 35 },
	cartEnd = { 0, 178 },
}
