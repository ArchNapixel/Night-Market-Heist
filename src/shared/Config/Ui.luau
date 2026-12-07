--!strict
-- UI theme and layout numbers. Colours are hex; Theme.luau converts them.
return {
	referenceWidth = 1280,
	referenceHeight = 720,
	minScale = 0.55, -- keeps 26px reference text >= 14px on small phones
	maxScale = 1.5,
	compactShortSide = 500, -- viewport short side (px) below which we use the phone layout

	colors = {
		panel = "#2B1416", -- dark lacquered wood (bottom of Theme.panel's sheen)
		panelSheen = "#4A2226", -- top of the lacquer sheen
		panelTransparency = 0.04,
		border = "#E0B24A", -- gold trim
		surface = "#5A2A2E", -- rows, cards and secondary buttons on a panel
		header = "#B3202A", -- paper-lantern header
		headerGlow = "#FF8A3D",
		accent = "#FF8A3D",
		text = "#FFFFFF",
		subtext = "#EAD3C0",
		danger = "#E5484D",
		success = "#4CD964",
		warning = "#FFC83D",
		info = "#3FA9F5",
		disabled = "#4A4D6B",
		dim = "#000000",
		lockReady = "#FF8A3D",
		lockActive = "#E5484D",
		lockCooldown = "#6B6E8F",
		shield = "#5BC0FF",
		notifyDot = "#E5484D",
	},

	fonts = {
		title = "LuckiestGuy", -- bold display font for numbers and titles
		body = "BuilderSans", -- clean body text
	},

	-- Image icons. Paste an uploaded image id ("rbxassetid://123"); "" shows the emoji fallback.
	icons = {
		coin = { image = "", emoji = "💰" },
		crate = { image = "", emoji = "📦" },
		lock = { image = "", emoji = "🔒" },
		unlock = { image = "", emoji = "🔓" },
		shield = { image = "", emoji = "🛡" },
		camera = { image = "", emoji = "📷" },
		guard = { image = "", emoji = "🐶" },
		slots = { image = "", emoji = "🧺" },
		stall = { image = "", emoji = "🏮" },
		upgrade = { image = "", emoji = "⬆️" },
	} :: { [string]: { image: string, emoji: string } },

	headerHeight = 52, -- paper-lantern panel header

	-- Kill-feed style ticker (top-left)
	feedMaxLines = 5,
	feedLineSeconds = 7,
	-- End-of-night summary
	summaryEverySeconds = 900, -- server: every 15 minutes
	summaryShowSeconds = 9,
	podiumHeights = { 180, 130, 100 }, -- px: best thief, best defender, biggest steal
	coinFlyCount = 10,
	coinFlySeconds = 0.6,
	coinFlyStagger = 0.04,
	crateRattleEvery = 1.6, -- seconds between rattles on affordable crate cards
	crateRattleSeconds = 0.35,
	crateRattleDegrees = 6,

	textSizes = {
		huge = 48,
		title = 28,
		big = 24,
		body = 18,
		small = 15,
	},

	cornerRadius = 10,
	borderThickness = 2,
	minTouchTarget = 48,
	pressScale = 0.95,
	tweenTime = 0.15,
	countUpTime = 0.4,

	zIndex = {
		hud = 1,
		panel = 10,
		modal = 20,
		overlay = 30,
		toast = 40,
		debug = 50,
	},

	toastSeconds = 3,
	maxToasts = 3,
	announceSeconds = 4,
	caughtSeconds = 2,
	crateShakeSeconds = 1.2,
	-- Crate opening cinematic (cosmetic: the result is decided before it starts)
	crateCinematic = {
		swoopSeconds = 0.5,
		teaseSteps = 7, -- colour flickers during the shake
		finalPause = 0.6, -- the glow lingers on the real rarity
		nearMissChance = 0.25, -- below Epic: sometimes flicker purple/gold before settling
		darkSeconds = 0.5, -- Legendary: the screen goes dark first
		lidSeconds = 0.4,
		riseSeconds = 0.6,
		orbitSpeed = 35, -- degrees per second around a Legendary
		stampSeconds = 0.25,
	},
	panelWidthCompact = 0.92, -- of screen width on phones
	lockButtonJumpGap = 24, -- px gap above the mobile jump button
	worldBeamWidth = 0.4,
	promptRingSize = 64,
}
