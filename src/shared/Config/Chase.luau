--!strict
-- Chase tuning (GUESS): movement, pursuit, heat and bounties, tools, streaks, replays.
-- Enforced on the server (MovementService, ChaseService, ToolService); the client only asks.
return {
	-- 3.1 Movement
	sprintBonus = 7, -- walk speed added while sprinting
	carrySprintBonus = 4, -- thieves carrying loot get a smaller boost
	staminaMax = 100,
	staminaDrain = 22, -- per second while sprinting
	staminaRegen = 16, -- per second after regenDelay
	staminaRegenDelay = 1,
	-- Carrying drains faster; heavier items drain more (Animations.carrySize: small/medium/large)
	carryDrainMultiplier = { small = 1.2, medium = 1.5, large = 2 } :: { [string]: number },
	minStaminaToSprint = 10,
	tickSeconds = 0.1,

	dashSpeed = 60, -- studs/s for dashSeconds
	dashSeconds = 0.25,
	dashCooldown = 2,
	dashStamina = 15,

	vaultRange = 5, -- studs from a Vaultable part (server check)
	vaultUp = 34, -- launch velocity
	vaultForward = 22,
	vaultCooldown = 0.6,

	slideSpeed = 34,
	slideSeconds = 0.7,
	slideCooldown = 1.2,
	slideStamina = 10,

	climbRange = 4.5, -- studs from a Climbable part (server check)
	climbUp = 36,
	climbForward = 10,
	climbCooldown = 0.5,

	-- Extra studs the carry sanity check allows per move, for allowanceSeconds after it
	allowance = { dash = 18, vault = 10, slide = 18, climb = 8 } :: { [string]: number },
	allowanceSeconds = 1.5,

	-- 3.2 Hot pursuit (the robbed owner, for the carry time)
	pursuitBonus = 2, -- walk speed
	pursuitGrowth = 0.08, -- extra walk speed per second of chase
	pursuitMaxBonus = 6,

	-- Anyone but the thief can tag; a friend of the victim earns a bounty
	friendBountyPercent = 0.25, -- of the item's sell value
	friendBountyMin = 25,

	-- 3.3 Heat (0 to 5 flames, in-session only)
	heatMax = 5,
	heatDecaySeconds = 90, -- one flame cools off this often
	heatBountyFrom = 3, -- name glows orange and a bounty appears
	mostWantedAt = 5,
	heatBounty = { [3] = 500, [4] = 1500, [5] = 5000 } :: { [number]: number }, -- paid to whoever catches you
	mostWantedDeliveryBonus = 1.0, -- delivering while Most Wanted pays this x the item's sell value

	-- 3.4 / 3.5 Tools: bought with coins, single use, limited carry (saved)
	toolMax = 3, -- per tool
	tools = {
		smoke = { name = "Smoke Bomb", side = "thief", price = 400, icon = "💨", text = "Hide in smoke for 3s" },
		firecracker = {
			name = "Firecracker",
			side = "thief",
			price = 600,
			icon = "🧨",
			text = "Distract a stall's pet and camera for 5s",
		},
		grapple = {
			name = "Grappling Hook",
			side = "thief",
			price = 900,
			icon = "🪝",
			text = "Pull yourself up to a rooftop, once per carry",
		},
		decoySack = {
			name = "Decoy Sack",
			side = "thief",
			price = 700,
			icon = "💰",
			text = "Arrows point to a fake loot bag for 4s",
		},
		paint = {
			name = "Paint Bomb",
			side = "owner",
			price = 400,
			icon = "🎨",
			text = "Splat a thief: bright footprints for 10s",
		},
		net = {
			name = "Net Launcher",
			side = "owner",
			price = 800,
			icon = "🥅",
			text = "Slow net: hit a thief to slow them to a crawl",
		},
		bell = {
			name = "Alarm Bell",
			side = "owner",
			price = 500,
			icon = "🔔",
			text = "Reveal every thief inside your stall",
		},
		decoyItem = {
			name = "Decoy Item",
			side = "owner",
			price = 1200,
			icon = "🎁",
			text = "A fake item: stealing it stuns the thief for 2s",
		},
	} :: { [string]: { name: string, side: string, price: number, icon: string, text: string } },
	toolOrder = { "smoke", "firecracker", "grapple", "decoySack", "paint", "net", "bell", "decoyItem" },
	toolCooldown = 1,

	smokeSeconds = 3,
	firecrackerRange = 40, -- throw into the nearest stall within this distance
	distractSeconds = 5,
	grappleRange = 25, -- horizontal studs to a rooftop catwalk
	decoySackSeconds = 4,
	paintSeconds = 10,
	paintRange = 30,
	netSpeed = 40, -- studs/s, slow on purpose
	netRange = 60,
	netHitRadius = 3.5,
	netSlowSeconds = 2.5,
	netSlowMultiplier = 0.3,
	bellRevealSeconds = 8,
	decoyStunSeconds = 2,

	-- 3.6 Streaks, revenge, comeback (titles are in-session only)
	stealStreak = 3,
	stealStreakBonus = 1000,
	stealStreakTitle = "Master Thief",
	defenceStreak = 3,
	defenceStreakTitle = "Night Watchman",
	revengeSeconds = 300,
	revengeGrabMultiplier = 0.6,
	comebackGrabMultiplier = 0.85, -- the lowest-income player in a server of 2+
	comebackCheckSeconds = 10,

	-- 3.7 Heist replay
	replaySeconds = 3,
	replaySampleSeconds = 0.1,
}
