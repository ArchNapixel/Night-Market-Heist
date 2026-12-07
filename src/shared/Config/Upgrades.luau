--!strict
-- Upgrade tables (GUESS). Level 0 means "not owned". Slots: the level IS the
-- number of unlocked display slots (starts at 4, max 10).
local Types = require("../Types")

type UpgradeDef = Types.UpgradeDef
type UpgradeId = Types.UpgradeId

local lock: UpgradeDef = {
	id = "lock",
	name = "Lock",
	icon = "lock", -- Config/Ui icons
	startLevel = 1,
	maxLevel = 4,
	levels = {
		[1] = { cost = 0, duration = 20, cooldown = 90, text = "Lock for 20s, 90s cooldown" },
		[2] = { cost = 2000, duration = 35, cooldown = 75, text = "Lock for 35s, 75s cooldown" },
		[3] = { cost = 25000, duration = 50, cooldown = 60, text = "Lock for 50s, 60s cooldown" },
		[4] = { cost = 250000, duration = 60, cooldown = 45, text = "Lock for 60s, 45s cooldown" },
	},
}

local camera: UpgradeDef = {
	id = "camera",
	name = "Camera",
	icon = "camera",
	startLevel = 0,
	maxLevel = 2,
	levels = {
		[1] = { cost = 1500, text = "Alert + sound when someone enters your stall" },
		[2] = { cost = 15000, text = "Also highlights intruders for 15s with a beam to them" },
	},
}

local guard: UpgradeDef = {
	id = "guard",
	name = "Guard Pet",
	icon = "guard",
	startLevel = 0,
	maxLevel = 2,
	levels = {
		[1] = { cost = 5000, grabMultiplier = 1.5, text = "Grabs in your stall take 1.5x as long" },
		[2] = {
			cost = 50000,
			grabMultiplier = 2.0,
			carrySpeed = 10,
			text = "Grabs take 2x as long; thieves carrying your items move at 10",
		},
	},
}

local slots: UpgradeDef = {
	id = "slots",
	name = "Display Slots",
	icon = "slots",
	startLevel = 4,
	maxLevel = 10,
	levels = {
		[5] = { cost = 500, text = "Unlock display slot 5" },
		[6] = { cost = 2500, text = "Unlock display slot 6" },
		[7] = { cost = 10000, text = "Unlock display slot 7" },
		[8] = { cost = 40000, text = "Unlock display slot 8" },
		[9] = { cost = 150000, text = "Unlock display slot 9" },
		[10] = { cost = 500000, text = "Unlock display slot 10" },
	},
}

local byId: { [UpgradeId]: UpgradeDef } = { lock = lock, camera = camera, guard = guard, slots = slots }

return {
	order = { "lock", "camera", "guard", "slots" } :: { UpgradeId },
	byId = byId,
	maxSlots = 10,
	cameraAlertCooldown = 20, -- seconds before the same intruder alerts again
	cameraHighlightSeconds = 15,
	guardLevel2Scale = 1.35, -- level 2 lion-dog is bigger (and wears golden armour)
}
