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
	stringLightColors = { "#FFB347", "#FF6B6B", "#FFD93D", "#B36BFF" },
	stringLightBulbs = 6, -- bulbs per string across the walkway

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

	-- Total light budget for the map itself (items are budgeted separately, see README).
	maxMapLights = 60,
	itemLightRange = 8,
	itemLightBrightness = 1,

	-- World UI
	itemBillboardDistance = 40,
	signTextColor = "#FFFFFF",
}
