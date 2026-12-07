--!strict
-- UI theme and layout numbers. Colours are hex; Theme.luau converts them.
return {
	referenceWidth = 1280,
	referenceHeight = 720,
	minScale = 0.55, -- keeps 26px reference text >= 14px on small phones
	maxScale = 1.5,
	compactShortSide = 500, -- viewport short side (px) below which we use the phone layout

	colors = {
		panel = "#14162B",
		panelTransparency = 0.08, -- 92% opaque
		border = "#2C2F55",
		accent = "#FF8A3D",
		text = "#FFFFFF",
		subtext = "#C9CCE8",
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
		title = "GothamBold",
		body = "Gotham",
	},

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
	panelWidthCompact = 0.92, -- of screen width on phones
	lockButtonJumpGap = 24, -- px gap above the mobile jump button
	worldBeamWidth = 0.4,
	promptRingSize = 64,
}
