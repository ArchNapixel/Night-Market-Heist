--!strict
-- Greybox map layout (GUESS). North is -Z. The 80x80 plaza is centred on the
-- origin; the market walkway runs south (+Z) from the plaza's south edge with
-- 4 stalls on the west side and 4 on the east side, all facing the walkway.
--
-- Stall-local coordinates: x across the stall front, z from the entrance
-- (negative, walkway side) to the back wall (positive), y up from the ground.

local stallWidth = 28 -- along the lane
local stallDepth = 22 -- away from the walkway

return {
	groundTop = 0,
	plazaSize = 80,
	plazaColor = "#2A2B3D",
	groundColor = "#1E1F2E",
	walkwayColor = "#34364D",

	walkwayWidth = 24, -- between west and east stall fronts
	laneMargin = 6, -- walkway space before the first and after the last stall
	stallsPerSide = 4,
	stallCount = 8,
	stallWidth = stallWidth,
	stallDepth = stallDepth,
	stallGap = 6,
	wallHeight = 8, -- R15 jump is ~7.2 studs; raise this if players get over
	wallThickness = 1,
	entranceWidth = 8,
	wallColor = "#4A3B5C",

	pedestalSize = { 2.5, 1.5, 2.5 },
	pedestalColor = "#5C5470",
	lockedPadColor = "#2C2F45",
	-- Slots 1..10: two rows of 5 (front row nearer the entrance). {x, z}
	slotPositions = {
		{ -9, 0 },
		{ -4.5, 0 },
		{ 0, 0 },
		{ 4.5, 0 },
		{ 9, 0 },
		{ -9, 4.5 },
		{ -4.5, 4.5 },
		{ 0, 4.5 },
		{ 4.5, 4.5 },
		{ 9, 4.5 },
	},
	registerPosition = { 0, 8.6 },
	registerSize = { 4, 3, 2 },
	dropZoneCenter = { 0, -6 },
	dropZoneSize = 8,
	dropZoneHeight = 10, -- height of the server-side delivery check box
	ownerSpawn = { -9, -6 },
	guardPetSpot = { 6, -8 },
	cameraMount = { 12, -11 }, -- on the canopy corner, y = wallHeight + 4

	-- Owner floor colours (one picked at random per claim) and the NPC grey.
	ownerPalette = {
		"#C8553D",
		"#F28F3B",
		"#FFD5C2",
		"#E9C46A",
		"#D1495B",
		"#EDAE49",
		"#F4A261",
		"#B5651D",
	},
	npcFloorColor = "#6B6B75",
	npcName = "Wandering Merchant",

	vendorPosition = { 0, -34 },
	vendorColor = "#7A3B2E",
	vendorSignColor = "#FF8A3D",

	-- Plaza lanterns (warm PointLights). Stall lanterns add one per stall.
	plazaLanterns = { { -30, -30 }, { 30, -30 }, { -30, 30 }, { 30, 30 } },
	lanternColor = "#FFB347",
	lanternRange = 18,
	lanternBrightness = 1.5,

	boundaryHeight = 60,

	lighting = {
		clockTime = 0,
		brightness = 1,
		ambient = "#2A2345",
		outdoorAmbient = "#3B3266",
		fogColor = "#1A1530",
		atmosphereDensity = 0.35,
		atmosphereHaze = 1.5,
		atmosphereColor = "#6B5BA8",
		atmosphereDecay = "#2A1F4F",
	},

	-- Post-processing (Lighting.Technology = Future is set in default.project.json)
	post = {
		bloomIntensity = 0.9,
		bloomSize = 28,
		bloomThreshold = 1.6,
		tint = "#FFE9D6", -- slight warm tint
		contrast = 0.15,
		saturation = 0.1,
		brightness = 0,
		starCount = 3000,
		moonAngularSize = 14,
		cinematicFocusDistance = 12, -- DepthOfField, only enabled during cinematics
		cinematicInFocusRadius = 8,
		cinematicFarIntensity = 0.6,
	},

	-- Quality levels (QualityController): particles, light range and shadows.
	-- Starts from the player's Roblox graphics level, then steps down if FPS drops.
	quality = {
		high = { particleScale = 1, lightCullDistance = 70, shadows = true },
		medium = { particleScale = 0.5, lightCullDistance = 50, shadows = true },
		low = { particleScale = 0.2, lightCullDistance = 30, shadows = false },
	} :: { [string]: { particleScale: number, lightCullDistance: number, shadows: boolean } },
	qualityOrder = { "low", "medium", "high" },
	qualityDownFps = 45, -- average below this for a sample: one level down
	qualityUpFps = 58, -- average above this for qualityUpSamples samples in a row: one level up
	qualityUpSamples = 6,
	qualitySampleSeconds = 5,

	-- Light budget: hero lanterns + item lights <= maxLightsNearPlayer near any one player.
	-- Item lights further away than itemLightCullDistance are turned off on the client.
	maxLightsNearPlayer = 60,
	itemLightCullDistance = 70,
	itemLightCullInterval = 0.5,
	itemLightRange = 8,
	itemAnimDistance = 80, -- items further from the camera stop animating (client)
	itemLightBrightness = 1,

	-- World UI
	itemBillboardDistance = 40,
	signTextColor = "#FFFFFF",

	-- Modular stall kit: every claim rolls one piece of each kind.
	kit = {
		canopies = { "cloth", "tin", "umbrella" },
		counters = { "plank", "stone", "lacquer" },
		shelves = { 0, 1, 2 }, -- shelf boards on the back wall
		backWalls = {
			{ material = "Brick", color = "#5A2E2E" },
			{ material = "WoodPlanks", color = "#4A3020" },
			{ material = "Wood", color = "#3B4A2E" },
			{ material = "Slate", color = "#3A3550" },
		},
		tinColor = "#7D838A",
		umbrellaColors = { "#D7263D", "#F4F1EA", "#FFB347", "#2EC5FF" },
		counterColors = { plank = "#8B5A2B", stone = "#6B6B75", lacquer = "#8B1E3F" },
		shelfColor = "#5C3A21",
		swayDegrees = 3, -- cloth canopies (client-side)
		swaySpeed = 1.3,
		steamChance = 0.5, -- chance a stall gets a steaming food pot
	},

	-- Neon sign above each stall
	signNeonColors = { "#FF3CAC", "#2EC5FF", "#39FF14", "#FFB347" },
	signFlickerSeconds = 1.2,

	-- Zig-zag lantern strings over the walkway
	lanternString = {
		height = 12, -- above the ground
		zigZagStep = 17, -- studs along the lane per zig
		lanternsPerSegment = 4,
		lanternSize = 1.1,
		colors = { "#D7263D", "#FFB347", "#FF3CAC", "#FFD93D" },
		heroRange = 22, -- the brightest lantern of each segment casts real light
		heroBrightness = 1.8,
		bobStuds = 0.25,
		bobSpeed = 1.6,
	},

	-- Plaza centrepiece: a paper dragon coiled around the spawn (also the catch landing spot)
	dragon = {
		radius = 13,
		segments = 11,
		segmentSize = 3,
		height = 5,
		wave = 1.5,
		bodyColor = "#D7263D",
		bellyColor = "#FFD93D",
		eyeColor = "#39FF14",
		lightRange = 30,
	},

	-- Crate Vendor booth
	vendorWallColor = "#3A1E2A",
	vendorRoofColor = "#8B1E3F",
	merchantRobeColor = "#2A1B5C",
	merchantEyeColor = "#FFD93D",
	vendorSignSwingDegrees = 8,
	vendorSignSwingSpeed = 0.9,

	-- Chase routes
	rooftop = {
		height = 9, -- catwalk top surface, over the back alleys
		width = 4,
		color = "#5C3A21",
		postSpacing = 16,
	},
	climbStepHeight = 3, -- crate stack steps up to the rooftop catwalk
	-- Vaultable crates and barrels {x, z}: walkway and alleys. Always leave a way around.
	vaultables = {
		{ x = -6, z = 70, kind = "barrel" },
		{ x = 5, z = 100, kind = "crate" },
		{ x = -4, z = 136, kind = "crate" },
		{ x = 7, z = 158, kind = "barrel" },
		{ x = -38.6, z = 84, kind = "crate" },
		{ x = -38.6, z = 145, kind = "barrel" },
		{ x = 38.6, z = 111, kind = "crate" },
		{ x = 38.6, z = 166, kind = "barrel" },
	},
	vaultableHeight = 2.4,
	steamVents = { { -37, 62 }, { -37, 128 }, { 37, 94 }, { 37, 160 } },
	-- Hanging cloth banners across some stall gaps: only a sliding player gets under (3.1)
	slideBannerGaps = { 2 }, -- gap numbers between stalls (1 = between stall 1 and 2), both sides
	slideBannerBottom = 2.4,
	slideBannerTop = 6,
	slideBannerColor = "#D7263D",

	-- Ground puddles that reflect neon
	puddles = 16,
	puddleColor = "#141A33",
	puddleReflectance = 0.5,
	puddleMinSize = 3,
	puddleMaxSize = 7,

	-- Ambient life (client-side)
	ambient = {
		fireworksMinSeconds = 120,
		fireworksMaxSeconds = 240,
		fireworksDistance = 260, -- studs beyond the market's south end
		fireworksHeight = 140,
		rocketHeight = 45, -- the Legendary delivery firework rises this far from the stall
		fireworkColors = { "#FF3CAC", "#2EC5FF", "#FFD93D", "#39FF14", "#FFB347" },
		paperScrapRate = 1.5,
		mothRate = 2,
	},
}
