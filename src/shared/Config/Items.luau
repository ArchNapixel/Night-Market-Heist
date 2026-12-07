--!strict
-- The 30 items. Pure data (no Roblox APIs) so Lune tests can read it.
-- `model` describes the greybox placeholder: parts are relative to the pedestal
-- top centre, sizes/offsets in studs, colours hex, materials Enum.Material names.
-- Keep every model under 12 parts.
local Types = require("../Types")

type ItemDef = Types.ItemDef
type PartDesc = Types.PartDesc
type ModelDesc = Types.ModelDesc
type IdleDesc = Types.IdleDesc

local function P(
	shape: "Block" | "Ball" | "Cylinder" | "Wedge",
	size: { number },
	offset: { number },
	color: string,
	material: string?,
	rotation: { number }?,
	transparency: number?
): PartDesc
	return {
		shape = shape,
		size = size,
		offset = offset,
		color = color,
		material = material,
		rotation = rotation,
		transparency = transparency,
	}
end

-- Cylinders in Roblox run along X, so rotate 90° on Z to stand them upright.
local UP = { 0, 0, 90 }

local list: { ItemDef } = {
	-- Common
	{
		id = "paper_lantern",
		name = "Paper Lantern",
		rarity = "Common",
		incomePerSecond = 1.0,
		model = {
			parts = {
				P("Ball", { 1.8, 1.8, 1.8 }, { 0, 1.1, 0 }, "#D7263D", "SmoothPlastic"),
				P("Cylinder", { 0.3, 0.8, 0.8 }, { 0, 2.1, 0 }, "#FFB347", "Neon", UP),
			},
		},
	},
	{
		id = "steamed_bun",
		name = "Steamed Bun",
		rarity = "Common",
		incomePerSecond = 1.2,
		model = { parts = {
			P("Ball", { 1.8, 1.1, 1.8 }, { 0, 0.55, 0 }, "#F4F1EA", "SmoothPlastic"),
		} },
	},
	{
		id = "fortune_cookie",
		name = "Fortune Cookie",
		rarity = "Common",
		incomePerSecond = 1.4,
		model = { parts = {
			P("Wedge", { 1.6, 0.9, 1.4 }, { 0, 0.45, 0 }, "#D9A55B", "SmoothPlastic"),
		} },
	},
	{
		id = "glow_stick_bundle",
		name = "Glow Stick Bundle",
		rarity = "Common",
		incomePerSecond = 1.6,
		model = {
			parts = {
				P("Cylinder", { 2, 0.25, 0.25 }, { -0.3, 1, 0 }, "#39FF14", "Neon", UP),
				P("Cylinder", { 2, 0.25, 0.25 }, { 0, 1, 0.3 }, "#FF3CAC", "Neon", UP),
				P("Cylinder", { 2, 0.25, 0.25 }, { 0.3, 1, 0 }, "#2EC5FF", "Neon", UP),
			},
		},
	},
	{
		id = "rubber_duck_float",
		name = "Rubber Duck Float",
		rarity = "Common",
		incomePerSecond = 1.8,
		model = {
			parts = {
				P("Cylinder", { 0.4, 2, 2 }, { 0, 0.2, 0 }, "#FF6B6B", "SmoothPlastic", UP),
				P("Ball", { 1.2, 1.2, 1.2 }, { 0, 0.9, 0 }, "#FFD93D", "SmoothPlastic"),
				P("Ball", { 0.7, 0.7, 0.7 }, { 0, 1.6, -0.3 }, "#FFD93D", "SmoothPlastic"),
				P("Block", { 0.3, 0.15, 0.3 }, { 0, 1.55, -0.7 }, "#FF8A3D", "SmoothPlastic"),
			},
		},
	},
	{
		id = "tin_robot",
		name = "Tin Robot",
		rarity = "Common",
		incomePerSecond = 2.0,
		model = {
			parts = {
				P("Block", { 1.2, 1.2, 0.8 }, { 0, 0.9, 0 }, "#9AA0A6", "Metal"),
				P("Block", { 0.8, 0.7, 0.7 }, { 0, 1.85, 0 }, "#B5BBC1", "Metal"),
				P("Block", { 0.35, 0.6, 0.35 }, { -0.3, 0.3, 0 }, "#7D838A", "Metal"),
				P("Block", { 0.35, 0.6, 0.35 }, { 0.3, 0.3, 0 }, "#7D838A", "Metal"),
				P("Block", { 0.5, 0.1, 0.05 }, { 0, 1.9, -0.36 }, "#2EC5FF", "Neon"),
			},
		},
	},
	{
		id = "spice_jar",
		name = "Spice Jar",
		rarity = "Common",
		incomePerSecond = 2.2,
		model = {
			parts = {
				P("Cylinder", { 1.4, 1, 1 }, { 0, 0.7, 0 }, "#E8772E", "SmoothPlastic", UP),
				P("Cylinder", { 0.3, 1.05, 1.05 }, { 0, 1.55, 0 }, "#3B2A20", "SmoothPlastic", UP),
			},
		},
	},
	{
		id = "candy_skewer",
		name = "Candy Skewer",
		rarity = "Common",
		incomePerSecond = 2.4,
		model = {
			parts = {
				P("Cylinder", { 2.6, 0.12, 0.12 }, { 0, 1.3, 0 }, "#C8A27A", "Wood", UP),
				P("Ball", { 0.6, 0.6, 0.6 }, { 0, 0.9, 0 }, "#FF3CAC", "SmoothPlastic"),
				P("Ball", { 0.6, 0.6, 0.6 }, { 0, 1.5, 0 }, "#FFD93D", "SmoothPlastic"),
				P("Ball", { 0.6, 0.6, 0.6 }, { 0, 2.1, 0 }, "#2EC5FF", "SmoothPlastic"),
			},
		},
	},
	{
		id = "paper_fan",
		name = "Paper Fan",
		rarity = "Common",
		incomePerSecond = 2.7,
		model = { parts = {
			P("Wedge", { 0.1, 1.6, 2 }, { 0, 0.8, 0 }, "#FF9ECD", "SmoothPlastic"),
		} },
	},
	{
		id = "sticker_sheet",
		name = "Sticker Sheet",
		rarity = "Common",
		incomePerSecond = 3.0,
		model = {
			parts = {
				P("Block", { 1.4, 1.8, 0.1 }, { 0, 0.9, 0 }, "#F4F1EA", "SmoothPlastic"),
				P("Cylinder", { 0.06, 0.4, 0.4 }, { -0.35, 1.3, -0.07 }, "#FF3CAC", "SmoothPlastic", { 0, 90, 0 }),
				P("Cylinder", { 0.06, 0.4, 0.4 }, { 0.35, 1.3, -0.07 }, "#2EC5FF", "SmoothPlastic", { 0, 90, 0 }),
				P("Cylinder", { 0.06, 0.4, 0.4 }, { -0.35, 0.6, -0.07 }, "#FFD93D", "SmoothPlastic", { 0, 90, 0 }),
				P("Cylinder", { 0.06, 0.4, 0.4 }, { 0.35, 0.6, -0.07 }, "#4CD964", "SmoothPlastic", { 0, 90, 0 }),
			},
		},
	},
	-- Uncommon
	{
		id = "jade_frog",
		name = "Jade Frog",
		rarity = "Uncommon",
		incomePerSecond = 5.0,
		model = {
			parts = {
				P("Block", { 1.6, 0.9, 1.4 }, { 0, 0.45, 0 }, "#3BB273", "Glass"),
				P("Ball", { 0.4, 0.4, 0.4 }, { -0.4, 1, -0.45 }, "#E8F5E9", "SmoothPlastic"),
				P("Ball", { 0.4, 0.4, 0.4 }, { 0.4, 1, -0.45 }, "#E8F5E9", "SmoothPlastic"),
			},
		},
	},
	{
		id = "neon_koi_bag",
		name = "Neon Koi Bag",
		rarity = "Uncommon",
		incomePerSecond = 5.5,
		model = {
			parts = {
				P("Ball", { 1.8, 1.8, 1.8 }, { 0, 1, 0 }, "#BDE0FE", "Glass", nil, 0.6),
				P("Block", { 0.8, 0.35, 0.25 }, { 0, 1, 0 }, "#FF8A3D", "Neon"),
				P("Wedge", { 0.1, 0.35, 0.35 }, { 0.55, 1, 0 }, "#FF8A3D", "Neon", { 0, 90, 0 }),
			},
		},
	},
	{
		id = "lucky_cat_bank",
		name = "Lucky Cat Bank",
		rarity = "Uncommon",
		incomePerSecond = 6.0,
		model = {
			parts = {
				P("Block", { 1.3, 1.4, 1 }, { 0, 0.7, 0 }, "#FAFAFA", "SmoothPlastic"),
				P("Block", { 1.1, 0.9, 0.9 }, { 0, 1.85, 0 }, "#FAFAFA", "SmoothPlastic"),
				P("Block", { 0.3, 0.8, 0.3 }, { 0.75, 1.8, -0.2 }, "#FAFAFA", "SmoothPlastic"),
				P("Block", { 0.9, 0.15, 0.05 }, { 0, 1.1, -0.52 }, "#D7263D", "SmoothPlastic"),
			},
		},
	},
	{
		id = "bubble_tea_tower",
		name = "Bubble Tea Tower",
		rarity = "Uncommon",
		incomePerSecond = 6.5,
		model = {
			parts = {
				P("Cylinder", { 0.9, 1, 1 }, { 0, 0.45, 0 }, "#C69C72", "Glass", UP, 0.2),
				P("Cylinder", { 0.9, 0.9, 0.9 }, { 0, 1.35, 0 }, "#E7C6FF", "Glass", UP, 0.2),
				P("Cylinder", { 0.9, 0.8, 0.8 }, { 0, 2.25, 0 }, "#B9FBC0", "Glass", UP, 0.2),
				P("Cylinder", { 0.9, 0.1, 0.1 }, { 0.15, 3, 0 }, "#FF3CAC", "SmoothPlastic", UP),
			},
		},
	},
	{
		id = "firecracker_crate",
		name = "Firecracker Crate",
		rarity = "Uncommon",
		incomePerSecond = 7.0,
		model = {
			parts = {
				P("Block", { 1.6, 1.1, 1.2 }, { 0, 0.55, 0 }, "#C1121F", "SmoothPlastic"),
				P("Cylinder", { 0.6, 0.08, 0.08 }, { -0.4, 1.4, 0 }, "#FFD93D", "Neon", UP),
				P("Cylinder", { 0.6, 0.08, 0.08 }, { 0, 1.4, 0 }, "#FFD93D", "Neon", UP),
				P("Cylinder", { 0.6, 0.08, 0.08 }, { 0.4, 1.4, 0 }, "#FFD93D", "Neon", UP),
			},
		},
	},
	{
		id = "moon_cake_box",
		name = "Moon Cake Box",
		rarity = "Uncommon",
		incomePerSecond = 8.0,
		model = {
			parts = {
				P("Block", { 1.8, 0.5, 1.8 }, { 0, 0.25, 0 }, "#D4AF37", "Metal"),
				P("Cylinder", { 0.06, 0.9, 0.9 }, { 0, 0.53, 0 }, "#8B1E3F", "SmoothPlastic", UP),
			},
		},
	},
	{
		id = "hand_drum",
		name = "Hand Drum",
		rarity = "Uncommon",
		incomePerSecond = 9.0,
		model = {
			parts = {
				P("Cylinder", { 0.9, 1.9, 1.9 }, { 0, 0.45, 0 }, "#8B4513", "Wood", UP),
				P("Cylinder", { 0.05, 1.8, 1.8 }, { 0, 0.92, 0 }, "#F5E6C8", "Fabric", UP),
			},
		},
	},
	{
		id = "silk_kite",
		name = "Silk Kite",
		rarity = "Uncommon",
		incomePerSecond = 10.0,
		model = {
			parts = {
				P("Cylinder", { 2.4, 0.12, 0.12 }, { 0, 1.2, 0 }, "#8B5A2B", "Wood", UP),
				P("Block", { 1.3, 1.3, 0.08 }, { 0, 2.6, 0 }, "#E63946", "Fabric", { 0, 0, 45 }),
				P("Block", { 0.05, 1.8, 0.1 }, { 0, 2.6, -0.05 }, "#FFD93D", "Fabric"),
			},
		},
	},
	-- Rare
	{
		id = "spirit_mask",
		name = "Spirit Mask",
		rarity = "Rare",
		incomePerSecond = 20,
		model = {
			parts = {
				P("Cylinder", { 0.3, 2, 1.5 }, { 0, 1.3, 0 }, "#F8F8F8", "SmoothPlastic", { 0, 90, 0 }),
				P("Block", { 0.35, 0.15, 0.1 }, { -0.35, 1.5, -0.17 }, "#FF2E2E", "Neon"),
				P("Block", { 0.35, 0.15, 0.1 }, { 0.35, 1.5, -0.17 }, "#FF2E2E", "Neon"),
				P("Block", { 0.3, 0.3, 0.3 }, { 0, 0.15, 0 }, "#3B2A20", "Wood"),
			},
		},
	},
	{
		id = "clockwork_bird",
		name = "Clockwork Bird",
		rarity = "Rare",
		incomePerSecond = 24,
		model = {
			parts = {
				P("Block", { 1.4, 0.8, 0.8 }, { 0, 0.9, 0 }, "#B08D57", "Metal"),
				P("Block", { 0.6, 0.6, 0.6 }, { -0.8, 1.4, 0 }, "#B08D57", "Metal"),
				P("Wedge", { 0.2, 0.25, 0.4 }, { -1.2, 1.4, 0 }, "#FF8A3D", "Metal", { 0, 90, 0 }),
				P("Wedge", { 0.1, 0.5, 0.9 }, { 0.2, 1.4, 0 }, "#8C6D3F", "Metal", { 0, 90, 0 }),
				P("Block", { 0.1, 0.5, 0.5 }, { 0.75, 1.2, 0 }, "#D4AF37", "Metal"),
				P("Block", { 0.15, 0.4, 0.15 }, { 0, 0.3, 0 }, "#6B5B3E", "Metal"),
			},
			spin = 20,
		},
	},
	{
		id = "lava_lamp_dragon",
		name = "Lava Lamp Dragon",
		rarity = "Rare",
		incomePerSecond = 28,
		model = {
			parts = {
				P("Cylinder", { 0.4, 1.2, 1.2 }, { 0, 0.2, 0 }, "#2B2B2B", "Metal", UP),
				P("Cylinder", { 2.2, 0.9, 0.9 }, { 0, 1.5, 0 }, "#FF6B35", "Glass", UP, 0.3),
				P("Cylinder", { 0.3, 0.9, 0.9 }, { 0, 2.75, 0 }, "#2B2B2B", "Metal", UP),
			},
			particle = { color = "#FF8A3D", rate = 4, speed = 0.6, lifetime = 1.5, size = 0.3 },
		},
	},
	{
		id = "star_map_scroll",
		name = "Star Map Scroll",
		rarity = "Rare",
		incomePerSecond = 32,
		model = {
			parts = {
				P("Cylinder", { 2, 0.7, 0.7 }, { 0, 0.4, 0 }, "#1B2A6B", "Fabric"),
				P("Cylinder", { 0.2, 0.75, 0.75 }, { -1.05, 0.4, 0 }, "#D4AF37", "Metal"),
				P("Cylinder", { 0.2, 0.75, 0.75 }, { 1.05, 0.4, 0 }, "#D4AF37", "Metal"),
			},
			particle = { color = "#FFFFFF", rate = 5, speed = 0.4, lifetime = 1.2, size = 0.15 },
		},
	},
	{
		id = "crystal_teapot",
		name = "Crystal Teapot",
		rarity = "Rare",
		incomePerSecond = 36,
		model = {
			parts = {
				P("Ball", { 1.6, 1.4, 1.6 }, { 0, 0.75, 0 }, "#BDE0FE", "Glass", nil, 0.3),
				P("Cylinder", { 0.9, 0.25, 0.25 }, { -1, 0.9, 0 }, "#BDE0FE", "Glass", { 0, 0, 30 }, 0.3),
				P("Ball", { 0.4, 0.4, 0.4 }, { 0, 1.55, 0 }, "#BDE0FE", "Glass", nil, 0.3),
			},
		},
	},
	{
		id = "thunder_gong",
		name = "Thunder Gong",
		rarity = "Rare",
		incomePerSecond = 40,
		model = {
			parts = {
				P("Cylinder", { 0.15, 1.8, 1.8 }, { 0, 1.5, 0 }, "#CD7F32", "Metal", { 0, 90, 0 }),
				P("Block", { 0.2, 2.8, 0.2 }, { -1.1, 1.4, 0 }, "#3B2A20", "Wood"),
				P("Block", { 0.2, 2.8, 0.2 }, { 1.1, 1.4, 0 }, "#3B2A20", "Wood"),
				P("Block", { 2.4, 0.2, 0.2 }, { 0, 2.8, 0 }, "#3B2A20", "Wood"),
			},
		},
	},
	-- Epic (Epic+ get sparkles unless they already have their own particle)
	{
		id = "phoenix_feather_lamp",
		name = "Phoenix Feather Lamp",
		rarity = "Epic",
		incomePerSecond = 100,
		model = {
			parts = {
				P("Cylinder", { 0.3, 1.2, 1.2 }, { 0, 0.15, 0 }, "#3B2A20", "Wood", UP),
				P("Cylinder", { 1.8, 0.2, 0.2 }, { 0, 1.1, 0 }, "#D4AF37", "Metal", UP),
				P("Ball", { 0.7, 0.7, 0.7 }, { 0, 2.1, 0 }, "#FF4500", "Neon"),
			},
			particle = { color = "#FF6B00", rate = 12, speed = 1.5, lifetime = 0.8, size = 0.45 },
		},
	},
	{
		id = "golden_abacus",
		name = "Golden Abacus",
		rarity = "Epic",
		incomePerSecond = 115,
		model = {
			parts = {
				P("Block", { 2.2, 0.15, 0.3 }, { 0, 0.1, 0 }, "#D4AF37", "Metal"),
				P("Block", { 2.2, 0.15, 0.3 }, { 0, 1.8, 0 }, "#D4AF37", "Metal"),
				P("Block", { 0.15, 1.85, 0.3 }, { -1.05, 0.95, 0 }, "#D4AF37", "Metal"),
				P("Block", { 0.15, 1.85, 0.3 }, { 1.05, 0.95, 0 }, "#D4AF37", "Metal"),
				P("Block", { 1.9, 0.2, 0.2 }, { 0, 0.55, 0 }, "#8B1E3F", "SmoothPlastic"),
				P("Block", { 1.9, 0.2, 0.2 }, { 0, 0.95, 0 }, "#8B1E3F", "SmoothPlastic"),
				P("Block", { 1.9, 0.2, 0.2 }, { 0, 1.35, 0 }, "#8B1E3F", "SmoothPlastic"),
			},
		},
	},
	{
		id = "midnight_carousel",
		name = "Midnight Carousel",
		rarity = "Epic",
		incomePerSecond = 130,
		model = {
			parts = {
				P("Cylinder", { 0.2, 2.2, 2.2 }, { 0, 0.1, 0 }, "#2A1B5C", "SmoothPlastic", UP),
				P("Cylinder", { 1.6, 0.12, 0.12 }, { 0.8, 1, 0 }, "#D4AF37", "Metal", UP),
				P("Cylinder", { 1.6, 0.12, 0.12 }, { -0.8, 1, 0 }, "#D4AF37", "Metal", UP),
				P("Cylinder", { 1.6, 0.12, 0.12 }, { 0, 1, 0.8 }, "#D4AF37", "Metal", UP),
				P("Cylinder", { 1.6, 0.12, 0.12 }, { 0, 1, -0.8 }, "#D4AF37", "Metal", UP),
				P("Cylinder", { 0.2, 2.2, 2.2 }, { 0, 1.9, 0 }, "#B36BFF", "Neon", UP),
			},
			spin = 30,
		},
	},
	{
		id = "comet_in_a_jar",
		name = "Comet in a Jar",
		rarity = "Epic",
		incomePerSecond = 150,
		model = {
			parts = {
				P("Cylinder", { 1.8, 1.2, 1.2 }, { 0, 0.9, 0 }, "#BDE0FE", "Glass", UP, 0.5),
				P("Cylinder", { 0.25, 1, 1 }, { 0, 1.9, 0 }, "#8B5A2B", "Wood", UP),
				P("Ball", { 0.4, 0.4, 0.4 }, { 0, 1, 0 }, "#FFFFFF", "Neon"),
			},
			particle = { color = "#FFFFFF", rate = 10, speed = 0.8, lifetime = 1, size = 0.2 },
		},
	},
	-- Legendary
	{
		id = "night_market_crown",
		name = "Night Market Crown",
		rarity = "Legendary",
		incomePerSecond = 500,
		model = {
			parts = {
				P("Cylinder", { 0.6, 1.8, 1.8 }, { 0, 1, 0 }, "#FFC83D", "Metal", UP),
				P("Wedge", { 0.2, 0.6, 0.4 }, { 0, 1.6, -0.8 }, "#FFC83D", "Metal"),
				P("Wedge", { 0.2, 0.6, 0.4 }, { 0, 1.6, 0.8 }, "#FFC83D", "Metal", { 0, 180, 0 }),
				P("Wedge", { 0.2, 0.6, 0.4 }, { 0.8, 1.6, 0 }, "#FFC83D", "Metal", { 0, 90, 0 }),
				P("Wedge", { 0.2, 0.6, 0.4 }, { -0.8, 1.6, 0 }, "#FFC83D", "Metal", { 0, -90, 0 }),
				P("Ball", { 0.3, 0.3, 0.3 }, { 0, 1, -0.9 }, "#FF2E63", "Neon"),
				P("Ball", { 0.3, 0.3, 0.3 }, { 0.9, 1, 0 }, "#08D9D6", "Neon"),
				P("Ball", { 0.3, 0.3, 0.3 }, { 0, 1, 0.9 }, "#B36BFF", "Neon"),
				P("Ball", { 0.3, 0.3, 0.3 }, { -0.9, 1, 0 }, "#4CD964", "Neon"),
			},
			spin = 15,
		},
	},
	{
		id = "moon_rabbit_statue",
		name = "Moon Rabbit Statue",
		rarity = "Legendary",
		incomePerSecond = 800,
		model = {
			parts = {
				P("Cylinder", { 0.3, 2.4, 2.4 }, { 0, 0.15, 0 }, "#E8E8F0", "Neon", UP),
				P("Ball", { 1.2, 1.3, 1.1 }, { 0, 1, 0 }, "#F5F5F5", "Marble"),
				P("Ball", { 0.8, 0.8, 0.8 }, { 0, 1.9, -0.1 }, "#F5F5F5", "Marble"),
				P("Block", { 0.2, 0.9, 0.15 }, { -0.2, 2.6, 0 }, "#F5F5F5", "Marble"),
				P("Block", { 0.2, 0.9, 0.15 }, { 0.2, 2.6, 0 }, "#F5F5F5", "Marble"),
				P("Ball", { 0.12, 0.12, 0.12 }, { -0.18, 2, -0.48 }, "#FF2E63", "Neon"),
				P("Ball", { 0.12, 0.12, 0.12 }, { 0.18, 2, -0.48 }, "#FF2E63", "Neon"),
			},
		},
	},
}

-- Idle personalities (client-side, see WorldController). Part numbers index model.parts.
local function I(style: string, parts: { number }, amount: number, speed: number, pivot: { number }?): IdleDesc
	return { style = style, parts = parts, amount = amount, speed = speed, pivot = pivot }
end

local idle: { [string]: { IdleDesc } } = {
	paper_lantern = { I("sway", { 1, 2 }, 6, 1.5, { 0, 1, 0 }) },
	steamed_bun = { I("bounce", { 1 }, 0.08, 2) },
	fortune_cookie = { I("tilt", { 1 }, 8, 3) },
	glow_stick_bundle = { I("sway", { 1, 2, 3 }, 5, 2, { 0, -1, 0 }) },
	rubber_duck_float = { I("tilt", { 1, 2, 3, 4 }, 6, 1.2) },
	tin_robot = { I("turn", { 2, 5 }, 25, 1.5) },
	spice_jar = { I("vibrate", { 2 }, 0.03, 1) },
	candy_skewer = { I("sway", { 1, 2, 3, 4 }, 4, 1.4, { 0, -1.3, 0 }) },
	paper_fan = { I("turn", { 1 }, 30, 4) },
	sticker_sheet = { I("sway", { 1, 2, 3, 4, 5 }, 3, 1.2, { 0, -0.9, 0 }) },
	jade_frog = { I("hop", { 1, 2, 3 }, 0.4, 0.4) },
	neon_koi_bag = { I("spin", { 2 }, 60, 1), I("spin", { 3 }, 60, 1, { -0.55, 0, 0 }) },
	lucky_cat_bank = { I("wave", { 3 }, 35, 4, { 0, -0.4, 0 }) },
	bubble_tea_tower = { I("sway", { 4 }, 6, 2, { 0, -0.45, 0 }) },
	firecracker_crate = { I("vibrate", { 2, 3, 4 }, 0.04, 1) },
	moon_cake_box = { I("spin", { 2 }, 20, 1) },
	hand_drum = { I("bounce", { 2 }, 0.05, 6) },
	silk_kite = { I("sway", { 2, 3 }, 10, 1.2, { 0, -1.4, 0 }) },
	spirit_mask = { I("sway", { 1, 2, 3 }, 5, 0.8) },
	clockwork_bird = { I("flap", { 4 }, 30, 8, { 0, -0.25, 0 }), I("crank", { 5 }, 180, 1) },
	lava_lamp_dragon = { I("sway", { 2 }, 2, 1.5, { 0, -1.1, 0 }) },
	star_map_scroll = { I("crank", { 1, 2, 3 }, 40, 1) },
	crystal_teapot = { I("tilt", { 1, 2, 3 }, 10, 1) },
	thunder_gong = { I("vibrate", { 1 }, 0.05, 1) },
	phoenix_feather_lamp = { I("bounce", { 3 }, 0.15, 5) },
	golden_abacus = { I("slide", { 5, 6, 7 }, 0.3, 2) },
	midnight_carousel = { I("bounce", { 2, 3, 4, 5 }, 0.25, 2) },
	comet_in_a_jar = { I("spin", { 3 }, 180, 1, { -0.35, 0, 0 }) },
	night_market_crown = { I("bounce", { 6, 7, 8, 9 }, 0.1, 3) },
	moon_rabbit_statue = { I("twitch", { 4, 5 }, 20, 1, { 0, -0.45, 0 }) },
}

local IDLE_STYLES = {
	sway = true,
	tilt = true,
	turn = true,
	flap = true,
	wave = true,
	spin = true,
	crank = true,
	bounce = true,
	hop = true,
	slide = true,
	vibrate = true,
	twitch = true,
}

local byId: { [string]: ItemDef } = {}
for _, item in list do
	item.model.idle = idle[item.id]
	assert(item.model.idle, "item has no idle personality: " .. item.id)
	for _, motion in item.model.idle do
		assert(IDLE_STYLES[motion.style], `unknown idle style {motion.style} on {item.id}`)
		for _, i in motion.parts do
			assert(item.model.parts[i], `idle part {i} out of range on {item.id}`)
		end
	end
	assert(byId[item.id] == nil, "duplicate item id " .. item.id)
	-- ItemModels adds one invisible root part, so 10 described parts keeps models under 12.
	assert(#item.model.parts <= 10, "item model over 10 described parts: " .. item.id)
	byId[item.id] = item
end

return {
	list = list,
	byId = byId,
	starterItemId = "paper_lantern",
}
